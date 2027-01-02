import Foundation

enum TimerMode: String, Codable, CaseIterable, Identifiable {
    case pomodoro, countdown, stopwatch
    var id: Self { self }
    var title: String {
        switch self { case .pomodoro: "番茄钟"; case .countdown: "倒计时"; case .stopwatch: "正计时" }
    }
}
enum FocusPhase: String, Codable {
    case focus, rest, longRest
    var title: String {
        switch self { case .focus: "专注"; case .rest: "短休息"; case .longRest: "长休息" }
    }
}

struct PomodoroRules: Codable, Equatable {
    var longBreakMinutes = 15
    var roundsPerLongBreak = 4
    var autoAdvance = false
}

/// Turn only a real paused free-study interval into an explicitly approved
/// ready countdown. The displayed whole seconds determine the next whole
/// minutes. The original stored history is evidence, never rewritten.
struct FocusStopwatchNextJourneyIntent:Equatable {
    private let original:FocusSession
    let seconds:Int
    let minutes:Int
    init?(session:FocusSession,at now:Date = .now) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .stopwatch,
              !session.isRunning,session.startedAt==nil,!session.finishedCountdown,
              session.activeRoute==nil,session.isStudyPhase,session.elapsed.isFinite,
              session.elapsed>=1,session.elapsed<=14400 else {return nil}
        let records=session.history ?? []
        guard let last=records.last,last.taskID==session.selectedTaskID else {return nil}
        var total:TimeInterval=0
        var later=now
        // Pausing and changing selected tasks already commit their actual
        // records. The latest record must still belong to the currently
        // selected task. Older coverage may be unrelated, but it must end
        // before this exact tail; an imported duplicate cannot pass merely
        // because its duration matches the paused counter.
        for (index,record) in records.reversed().enumerated() {
            guard record.mode == .stopwatch,record.start.timeIntervalSinceReferenceDate.isFinite,
                  record.end.timeIntervalSinceReferenceDate.isFinite,record.end<=later,
                  record.start<record.end else {return nil}
            total += record.end.timeIntervalSince(record.start)
            guard total.isFinite,total<=session.elapsed+0.025 else {return nil}
            later=record.start
            if abs(total-session.elapsed)<0.025 {
                guard records.dropLast(index+1).allSatisfy({
                    $0.end.timeIntervalSinceReferenceDate.isFinite && $0.end<=later
                }) else {return nil}
                break
            }
        }
        guard abs(total-session.elapsed)<0.025 else {return nil}
        original=session;seconds=Int(session.elapsed.rounded(.down));minutes=(seconds+59)/60
        guard (1...240).contains(minutes) else {return nil}
    }
    var confirmationText:String {
        let elapsed=JourneyClockLabel.format(seconds:seconds)
        return "本段已暂停，实际计时\(elapsed)。按显示的整秒向上取整，下一程\(minutes)分钟。确认结束本段正计时，已保存专注记录和关联任务不变；临时目标与续程便笺清除。只准备，不开始新的计时或声音。"
    }
    func permits(current:FocusSession,at now:Date)->Bool {
        current==original && Self(session:current,at:now)==self
    }
}

/// A deliberate reset request is tied to the exact real session. It does not
/// pause the clock, make a second deadline or change tracked history.
struct FocusResetIntent:Equatable {
    enum Protection:Equatable {case none,interval,route}
    private let original:FocusSession
    let protection:Protection
    // Read-only evidence for the dialog at the instant it opens. It is not
    // the amount later saved on confirmation and never becomes history.
    let observedFocusSeconds:Int?
    private let deadlineReachedAtOpen:Bool

    init(session:FocusSession,at now:Date = .now) {
        original=session
        deadlineReachedAtOpen=session.deadline.map { now >= $0 } ?? false
        let elapsed=session.elapsedAt(now)
        let observed=session.mode == .stopwatch ? elapsed:min(session.duration,elapsed)
        // Only the current study segment can be described exactly. Never
        // reconstruct a route total from planned stations or rest duration.
        if session.isStudyPhase,!session.finishedCountdown,(session.isRunning || session.elapsed>0),
           !deadlineReachedAtOpen,observed.isFinite,(0...Double(366*86400)).contains(observed) {
            observedFocusSeconds=Int(observed.rounded(.down))
        } else {observedFocusSeconds=nil}
        if let route=session.activeRoute,route.isValid,
           !session.finishedCountdown || !route.isLast {
            protection = .route
        } else if session.isRunning || (!session.finishedCountdown && session.elapsed>0) {
            protection = .interval
        } else {
            protection = .none
        }
    }
    var requiresConfirmation:Bool {protection != .none}
    var title:String {protection == .route ? "结束当前旅途？":"重置本段计时？"}
    var actionTitle:String {protection == .route ? "结束旅途":"重置本段"}
    private var observedFocusDescription:String {
        guard let seconds=observedFocusSeconds else {return ""}
        let hours=seconds/3600,minutes=(seconds%3600)/60,remainder=seconds%60
        let duration=hours>0 ? "\(hours) 小时 \(minutes) 分 \(remainder) 秒":
            (minutes>0 ? "\(minutes) 分 \(remainder) 秒":(seconds>0 ? "\(seconds) 秒":"不足 1 秒"))
        return "打开确认时，本段已专注\(duration)。"
    }
    var message:String {
        if deadlineReachedAtOpen {
            return "本段已到预定截止时刻。会先处理实际到期，不会用旧确认覆盖已变化的进度。"
        }
        let retained="确认时保留截至当时的实际专注记录"
        if protection == .route {
            if original.finishedCountdown {
                return "本站已完成，已记录的实际专注时间会保留。结束旅途不会将余下站点视为完成。"
            }
            if !original.isStudyPhase {
                return "当前正在停靠，停靠时间不计入专注。此前实际专注记录保留，余下站点不会视为完成。"
            }
            return observedFocusDescription + retained + "，未完成的站点不会视为抵达。"
        }
        if !original.isStudyPhase {
            return "本段休息计时将清零，休息时间不计入专注；此前实际专注记录不变。"
        }
        if original.mode == .stopwatch {
            return observedFocusDescription + retained + "，正计时没有预设抵达时刻。"
        }
        return observedFocusDescription + retained + "，提前结束不会视为自然完成。"
    }
    func permitsReset(current:FocusSession,confirmed:Bool)->Bool {
        current == original && (!requiresConfirmation || confirmed)
    }
}

/// Only an explicit confirmation of the same real current stop may advance
/// early. A natural expiry or another action invalidates the old dialog.
struct FocusStopoverAdvanceIntent: Equatable {
    private let original: FocusSession
    init?(session:FocusSession,at now:Date = .now) {
        guard session.canEndStopoverEarly(at:now) else {return nil}
        original=session
    }
    func permits(current:FocusSession,confirmed:Bool,at now:Date)->Bool {
        confirmed && current == original && current.canEndStopoverEarly(at:now)
    }
}

/// Only the one planned stop in an actual two-study route, after the first
/// real study completed and before the user explicitly starts the stop.
struct FocusNextStopAdjustmentIntent:Equatable {
    private let original:FocusSession
    let minutes:Int
    let totalMinutes:Int
    let choices:[Int]
    init?(session:FocusSession,at now:Date = .now) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .countdown,
              session.finishedCountdown,!session.isRunning,session.elapsed==session.duration,
              let route=session.activeRoute,route.isValid,route.segmentIndex==0,
              route.plan.studyMinutes.count==2,route.current?.isStop==false,
              let next=route.next,next.isStop,(1...30).contains(next.minutes) else {return nil}
        original=session;minutes=next.minutes;totalMinutes=route.plan.totalMinutes
        let alternatives=[max(1,next.minutes-2),max(1,next.minutes-1),min(30,next.minutes+1),min(30,next.minutes+2)]
        choices=Array(Set(alternatives.filter{$0 != next.minutes})).sorted()
    }
    func permits(current:FocusSession,minutes:Int,at now:Date)->Bool {
        current==original && choices.contains(minutes) && Self(session:current,at:now)==self
    }
}

/// The next unstarted study, never the running/paused study or current stop.
/// A rendered explicit minute choice owns exactly this session snapshot.
struct FocusNextStudyAdjustmentIntent:Equatable {
    private let original:FocusSession
    let station:Int
    let minutes:Int
    let choices:[Int]
    init?(session:FocusSession,at now:Date = .now) {
        guard let next=session.upcomingStudyForAdjustment(at:now) else {return nil}
        original=session;station=next.station;minutes=next.minutes
        let candidates=[max(1,next.minutes-10),max(1,next.minutes-5),
                        min(180,next.minutes+5),min(180,next.minutes+10)]
        choices=Array(Set(candidates.filter{$0 != next.minutes})).sorted()
    }
    func permits(current:FocusSession,minutes:Int,at now:Date)->Bool {
        guard current==original,choices.contains(minutes),
              let next=current.upcomingStudyForAdjustment(at:now) else {return false}
        return next.station==station && next.minutes==self.minutes
    }
}

/// Explicit reorder of exactly the two named, untouched studies during
/// the genuine running first stop of an existing three-study route.
struct FocusUpcomingStationSwapIntent:Equatable {
    private let original:FocusSession
    let nextName:String
    let nextMinutes:Int
    let laterName:String
    let laterMinutes:Int
    init?(session:FocusSession,at now:Date = .now) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .countdown,
              session.isRunning,!session.finishedCountdown,!session.isStudyPhase,
              let deadline=session.deadline,deadline>now,
              let started=session.startedAt,started<=now,
              session.elapsedAt(now).isFinite,session.elapsedAt(now)>=0,session.elapsedAt(now)<session.duration,
              let route=session.activeRoute,route.isValid,route.segmentIndex==1,
              route.current?.isStop==true,route.current?.station==1,
              route.plan.studyMinutes.count==3,
              let second=route.plan.stationName(at:2),let third=route.plan.stationName(at:3),second != third else {return nil}
        original=session;nextName=second;laterName=third
        nextMinutes=route.plan.studyMinutes[1];laterMinutes=route.plan.studyMinutes[2]
    }
    func permits(current:FocusSession,at now:Date)->Bool {
        current==original && Self(session:current,at:now)==self
    }
}

/// Only a live interval or a genuine paused interval is controllable
/// from the quiet fullscreen toolbar. A ready/waiting/finished station
/// never acquires a hidden departure or repeat action.
/// One rendered primary action, not an instruction to toggle whatever
/// happens to be current after reconciliation. None of this is persisted.
struct FocusPrimaryControlIntent: Equatable {
    enum Action: Equatable {
        case pause, resume, depart, startRest, repeatCountdown, nextStop, nextStudy, restartRoute

        var title:String {
            switch self {
            case .pause:return "暂停"
            case .resume:return "继续"
            case .depart:return "出发"
            case .startRest:return "开始休息"
            case .repeatCountdown,.restartRoute:return "再次出发"
            case .nextStop:return "开始停靠"
            case .nextStudy:return "驶向下一站"
            }
        }
        var symbol:String {
            switch self {
            case .pause:return "pause.fill"
            case .nextStop,.nextStudy,.restartRoute:return "tram.fill"
            default:return "play.fill"
            }
        }
    }
    private let original:FocusSession
    let action:Action

    init(session:FocusSession) {
        original=session
        if session.isRunning {action = .pause}
        else if session.finishedCountdown,let route=session.activeRoute,route.isValid {
            if let next=route.next {action=next.isStop ? .nextStop:.nextStudy}
            else {action = .restartRoute}
        } else if session.finishedCountdown {action = .repeatCountdown}
        else if session.elapsed>0 {action = .resume}
        else if session.mode == .pomodoro && session.phase != .focus {action = .startRest}
        else {action = .depart}
    }

    func permits(current:FocusSession,at now:Date)->Bool {
        current==original && now.timeIntervalSinceReferenceDate.isFinite &&
            (current.deadline.map {now<$0} ?? true)
    }
}

/// Read-only alternate perspective on the existing single countdown.
struct FocusElapsedPerspective:Equatable {
    let session:FocusSession
    init?(session:FocusSession,at now:Date) {
        guard session.mode == .countdown,session.activeRoute==nil,session.isRunning,
              session.isStudyPhase,!session.finishedCountdown,
              now.timeIntervalSinceReferenceDate.isFinite,
              let start=session.startedAt,start.timeIntervalSinceReferenceDate.isFinite,start<=now,
              let cutoff=session.deadline,cutoff.timeIntervalSinceReferenceDate.isFinite,now<cutoff,
              session.duration.isFinite,session.duration>0,session.duration<=240*60,
              session.elapsed.isFinite,session.elapsed>=0,
              session.elapsedAt(now).isFinite,session.elapsedAt(now)<session.duration else {return nil}
        self.session=session
    }
    func seconds(current:FocusSession,at now:Date)->Int? {
        guard current==session,FocusElapsedPerspective(session:current,at:now)==self else {return nil}
        return Int(current.elapsedAt(now).rounded(.down))
    }
}

/// An explicit lengthening of the same running, single countdown. No
/// new clock, default field, rest or route; the existing countdownMinutes
/// is the actual current total and is reused by the existing Repeat action.
struct FocusCountdownExtensionIntent:Equatable {
    let session:FocusSession
    let deadline:Date
    let choices:[Int]
    var originalMinutes:Int {session.countdownMinutes}
    init?(session:FocusSession,at now:Date) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .countdown,
              session.activeRoute==nil,session.isRunning,!session.finishedCountdown,
              (1...240).contains(session.countdownMinutes),session.elapsed.isFinite,session.elapsed>=0,
              session.elapsedAt(now).isFinite,session.elapsedAt(now)<session.duration,
              let startedAt=session.startedAt,startedAt<=now,
              let deadline=session.deadline,deadline.timeIntervalSinceReferenceDate.isFinite,deadline>now else {return nil}
        let allowed=[5,10].filter{session.countdownMinutes+$0<=240}
        guard !allowed.isEmpty else {return nil}
        self.session=session;self.deadline=deadline;choices=allowed
    }
    func permits(current:FocusSession,minutes:Int,at now:Date)->Bool {
        choices.contains(minutes) && current==session &&
            FocusCountdownExtensionIntent(session:current,at:now)==self
    }
}

/// Adjust the same explicitly paused single countdown, never an active
/// clock or an already arrived study. The elapsed study is retained and
/// the next actual Resume alone establishes the new absolute deadline.
struct FocusPausedCountdownAdjustmentIntent:Equatable {
    let session:FocusSession
    let choices:[Int]
    let elapsedSeconds:Int
    var originalMinutes:Int {session.countdownMinutes}
    init?(session:FocusSession,at now:Date) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .countdown,
              session.phase == .focus,session.activeRoute==nil,!session.isRunning,
              session.startedAt==nil,session.deadline==nil,!session.finishedCountdown,
              (1...240).contains(session.countdownMinutes),
              session.elapsed.isFinite,session.elapsed>0,session.elapsed<session.duration else {return nil}
        let allowed=[-10,-5,5,10].filter { delta in
            let total=session.countdownMinutes+delta
            return (1...240).contains(total) && Double(total*60)-session.elapsed>=60
        }
        guard !allowed.isEmpty else {return nil}
        self.session=session;choices=allowed
        elapsedSeconds=Int(session.elapsed.rounded(.down))
    }
    func remainingSeconds(delta:Int)->Int? {
        guard choices.contains(delta) else {return nil}
        return Int((Double((originalMinutes+delta)*60)-session.elapsed).rounded(.up))
    }
    func permits(current:FocusSession,delta:Int,at now:Date)->Bool {
        choices.contains(delta) && current==session &&
            FocusPausedCountdownAdjustmentIntent(session:current,at:now)==self
    }
}

/// Only the already displayed short/long Pomodoro rest can be skipped.
/// The natural cutoff may advance it before a delayed button is handled.
struct FocusRestSkipIntent: Equatable {
    private let original:FocusSession
    init?(session:FocusSession) {
        guard session.mode == .pomodoro,session.phase != .focus else {return nil}
        original=session
    }
    func permits(current:FocusSession,at now:Date)->Bool {
        current==original && now.timeIntervalSinceReferenceDate.isFinite &&
            (current.deadline.map {now<$0} ?? true)
    }
}

struct FocusPureControlIntent: Equatable {
    enum Action: Equatable {case pause,resume}
    let primary:FocusPrimaryControlIntent
    let action:Action

    init?(session:FocusSession) {
        guard !session.finishedCountdown else {return nil}
        if session.isRunning {
            action = .pause
        } else if session.elapsed.isFinite,session.elapsed>0,
                  session.mode == .stopwatch || session.elapsed<session.duration {
            action = .resume
        } else {return nil}
        primary=FocusPrimaryControlIntent(session:session)
    }

    func permits(current:FocusSession,at now:Date)->Bool {
        primary.permits(current:current,at:now)
    }
}

/// Settings are a draft until Save; changing unrelated settings cannot reset a timer.
struct TimerSettingsDraft: Equatable {
    var focus: Int
    var rest: Int
    var countdown: Int
    var longRest: Int
    var rounds: Int
    var autoAdvance: Bool

    init(session: FocusSession) {
        focus = session.focusMinutes; rest = session.breakMinutes
        countdown = session.countdownMinutes; longRest = session.rules.longBreakMinutes
        rounds = session.rules.roundsPerLongBreak; autoAdvance = session.rules.autoAdvance
    }

    func requiresTimerReset(comparedTo session: FocusSession) -> Bool {
        focus != session.focusMinutes || rest != session.breakMinutes ||
        countdown != session.countdownMinutes || longRest != session.rules.longBreakMinutes ||
        rounds != session.rules.roundsPerLongBreak
    }

    private var valid:Bool {
        (1...180).contains(focus) && (1...60).contains(rest) &&
        (1...240).contains(countdown) && (1...120).contains(longRest) && (2...12).contains(rounds)
    }

    /// Apply only deliberate differences from the original editor. A
    /// concurrent unrelated change stays; a conflicting edited field fails.
    func mergingChanges(from original:Self,into current:Self)->Self? {
        guard valid,original.valid,current.valid else {return nil}
        func pick<T:Equatable>(_ baseline:T,_ edited:T,_ live:T)->T? {
            if edited==baseline {return live}
            guard live==baseline || live==edited else {return nil}
            return edited
        }
        guard let newFocus=pick(original.focus,focus,current.focus),
              let newRest=pick(original.rest,rest,current.rest),
              let newCountdown=pick(original.countdown,countdown,current.countdown),
              let newLongRest=pick(original.longRest,longRest,current.longRest),
              let newRounds=pick(original.rounds,rounds,current.rounds),
              let newAutoAdvance=pick(original.autoAdvance,autoAdvance,current.autoAdvance) else {return nil}
        var result=current
        result.focus=newFocus;result.rest=newRest;result.countdown=newCountdown
        result.longRest=newLongRest;result.rounds=newRounds;result.autoAdvance=newAutoAdvance
        return result
    }
}

/// A settings editor owns a draft, not authority to reset a later journey.
/// The active session and its transient actual receipt are captured at open;
/// only a real timing reset requires their exact continued identity.
struct TimerSettingsSaveIntent:Equatable {
    enum Resolution:Equatable {
        case unchanged,stale
        case apply(TimerSettingsDraft,reset:Bool,requiresConfirmation:Bool)
    }

    let opened:FocusSession
    let openedArrival:FocusArrivalSnapshot?
    let edited:TimerSettingsDraft
    var hasEdits:Bool {edited != TimerSettingsDraft(session:opened)}

    func resolution(current:FocusSession,arrival:FocusArrivalSnapshot?,at now:Date)->Resolution {
        if !hasEdits {return .unchanged}
        guard now.timeIntervalSinceReferenceDate.isFinite else {return .stale}
        let currentDraft=TimerSettingsDraft(session:current)
        guard let merged=edited.mergingChanges(from:TimerSettingsDraft(session:opened),into:currentDraft) else {
            return .stale
        }
        if merged==currentDraft {return .unchanged}
        let reset=merged.requiresTimerReset(comparedTo:current)
        if reset {
            // A due deadline, a new session or a new actual arrival must
            // not be cleared by an editor or dialog from an earlier state.
            guard current==opened,arrival==openedArrival,
                  current.deadline.map({now<$0}) ?? true else {return .stale}
        }
        let originalProtection=FocusResetIntent(session:current,at:now)
        let needsConfirmation=reset &&
            (originalProtection.requiresConfirmation || current.finishedCountdown || arrival != nil)
        return .apply(merged,reset:reset,requiresConfirmation:needsConfirmation)
    }
}

/// The actual mode, duration range and receipt seen by the quick controls
/// or custom editor. This value never owns a timer or a persistent setting.
struct TimerQuickConfigurationContext:Equatable {
    let session:FocusSession
    let arrival:FocusArrivalSnapshot?

    var durationRange:ClosedRange<Int>? {
        guard !session.isRunning,session.activeRoute==nil else {return nil}
        return session.allowedPresetMinutes
    }
    var displayedMinutes:Int {
        let minutes=session.duration/60
        return minutes.isFinite && minutes>=0 && minutes<=240 ? Int(minutes):0
    }
    func matches(current:FocusSession,arrival currentArrival:FocusArrivalSnapshot?)->Bool {
        session==current && arrival==currentArrival
    }
}

struct TimerQuickConfigurationIntent:Equatable {
    enum Change:Equatable {case mode(TimerMode),duration(Int)}
    let context:TimerQuickConfigurationContext
    let change:Change

    init?(context:TimerQuickConfigurationContext,change:Change) {
        let session=context.session
        guard !session.isRunning,session.activeRoute==nil else {return nil}
        switch change {
        case .mode(let mode):guard mode != session.mode else {return nil}
        case .duration(let minutes):guard session.acceptsPreset(minutes) else {return nil}
        }
        self.context=context;self.change=change
    }

    var requiresConfirmation:Bool {
        FocusResetIntent(session:context.session).requiresConfirmation ||
            context.session.finishedCountdown || context.arrival != nil
    }

    func permits(current:FocusSession,arrival:FocusArrivalSnapshot?,confirmed:Bool,at now:Date)->Bool {
        now.timeIntervalSinceReferenceDate.isFinite &&
            context.matches(current:current,arrival:arrival) &&
            (!requiresConfirmation || confirmed) &&
            TimerQuickConfigurationIntent(context:context,change:change) != nil
    }
}

struct FocusRecord: Codable, Equatable {
    let start: Date
    let end: Date
    let mode: TimerMode
    var taskID: UUID?

    func overlap(with interval: DateInterval) -> TimeInterval {
        max(0, min(end, interval.end).timeIntervalSince(max(start, interval.start)))
    }
}

struct DailyFocus: Identifiable, Equatable {
    let date: Date
    let seconds: TimeInterval
    var id: Date { date }
}

/// One local-day coverage snapshot. Intervals describe recorded coverage,
/// not trips, inferred breaks or a replacement for existing statistics.
struct FocusDayTrace:Equatable {
    enum Kind:Equatable {case recorded,current}
    struct Segment:Identifiable,Equatable {
        let start:Date
        let end:Date
        let kind:Kind
        var id:Date {start}
        var seconds:TimeInterval {end.timeIntervalSince(start)}
    }
    let reference:Date
    let day:DateInterval
    let calendar:Calendar
    let segments:[Segment]
    let overlappingRecords:Bool
    var recordedSeconds:TimeInterval {segments.filter{$0.kind == .recorded}.reduce(0){$0+$1.seconds}}
    var currentSeconds:TimeInterval {segments.filter{$0.kind == .current}.reduce(0){$0+$1.seconds}}
    var coverageSeconds:TimeInterval {recordedSeconds+currentSeconds}
    func fraction(_ date:Date)->Double {
        min(1,max(0,date.timeIntervalSince(day.start)/day.duration))
    }
    var dayLabel:String {
        let value=calendar.dateComponents([.year,.month,.day],from:reference)
        return "\(value.year ?? 0)年\(value.month ?? 0)月\(value.day ?? 0)日"
    }
    func timeLabel(_ date:Date)->String {
        let value=calendar.dateComponents([.hour,.minute,.second],from:date)
        let clock=String(format:"%02d:%02d:%02d",value.hour ?? 0,value.minute ?? 0,value.second ?? 0)
        let local=date==day.end ? "次日 "+clock:clock
        // A repeated or skipped local hour is not a 24-hour uniform wall
        // clock. Keep the actual absolute placement and disambiguate labels.
        guard abs(day.duration-86400)>1 else {return local}
        let offset=calendar.timeZone.secondsFromGMT(for:date)
        let sign=offset<0 ? "-":"+"
        let zone=String(format:"%02d:%02d",abs(offset)/3600,(abs(offset)%3600)/60)
        return local+" GMT"+sign+zone
    }
    static func duration(_ seconds:TimeInterval)->String {
        guard seconds.isFinite,seconds>=0,seconds<=172800 else {return "未知"}
        if seconds>0,seconds<1 {return "不足1秒"}
        return TimerAccessibilityText.duration(seconds:Int(seconds.rounded(.down)))
    }
}

/// Pure value-type state machine. Uses absolute dates, not accumulated UI ticks.
struct FocusSession: Codable, Equatable {
    var mode: TimerMode = .pomodoro
    var phase: FocusPhase = .focus
    var focusMinutes: Int = 25
    var breakMinutes: Int = 5
    var countdownMinutes: Int = 45
    private(set) var elapsed: TimeInterval = 0
    private(set) var startedAt: Date?
    private(set) var completedFocusSessions = 0
    private(set) var finishedCountdown = false
    // Optional for backward-compatible decoding of v0.1 sessions.
    private(set) var history: [FocusRecord]?
    private(set) var completedDates: [Date]?
    private(set) var selectedTaskID: UUID?
    private(set) var pomodoroRules: PomodoroRules?
    private(set) var cycleCompletions: Int?
    // Optional persisted state preserves older JSON sessions and keeps the
    // route and current deadline in the same atomic encoded snapshot.
    private(set) var activeRoute: FocusRouteState?
    // One optional local cue, owned atomically by this exact paused/waiting
    // session. Older session.v1 JSON simply decodes nil. Never a journal.
    private(set) var continuationCue:String?

    static let continuationCueLimit=60
    static func cleanedContinuationCue(_ raw:String)->String? {
        let words=raw.split(whereSeparator:{ character in
            character.isWhitespace || character.unicodeScalars.allSatisfy {CharacterSet.controlCharacters.contains($0)}
        })
        let text=words.joined(separator:" ")
        return text.isEmpty ? nil:String(text.prefix(continuationCueLimit))
    }

    var canEditContinuationCue:Bool {
        guard !isRunning,elapsed.isFinite,elapsed>0 else {return false}
        if let route=activeRoute {
            guard route.isValid else {return false}
            if finishedCountdown {
                return mode == .countdown && !route.isLast && elapsed == duration && route.next != nil
            }
        }
        return !finishedCountdown && isStudyPhase && (mode == .stopwatch || elapsed < duration)
    }

    /// Requires the exact visible paused/waiting snapshot. An old editor may
    /// not attach a note to another task, new segment or resumed journey.
    @discardableResult mutating func updateContinuationCue(_ text:String?,ifUnchanged expected:FocusSession)->Bool {
        guard self == expected,canEditContinuationCue else {return false}
        if let text {
            guard let clean=Self.cleanedContinuationCue(text) else {return false}
            continuationCue=clean
        } else {continuationCue=nil}
        return true
    }
    mutating func clearContinuationCue() {continuationCue=nil}
    mutating func normalizeContinuationCue() {
        continuationCue=canEditContinuationCue ? continuationCue.flatMap(Self.cleanedContinuationCue):nil
    }
    func hasSameTimerState(as other:FocusSession)->Bool {
        var a=self,b=other
        a.clearContinuationCue();b.clearContinuationCue()
        return a == b
    }

    var rules: PomodoroRules { pomodoroRules ?? PomodoroRules() }
    var cycleProgress: Int { phase == .longRest ? rules.roundsPerLongBreak : min(cycleCompletions ?? 0, rules.roundsPerLongBreak) }
    var deadline: Date? {
        guard mode != .stopwatch, let startedAt else { return nil }
        return startedAt.addingTimeInterval(max(0, duration - elapsed))
    }

    var isStudyPhase: Bool {
        if let current = activeRoute?.current { return !current.isStop }
        return mode != .pomodoro || phase == .focus
    }
    var routeActionTitle: String? {
        guard let route = activeRoute, route.isValid, finishedCountdown else { return nil }
        return route.nextLabel
    }

    var isValidForBackup: Bool {
        if let route = activeRoute {
            guard route.isValid, mode == .countdown, let current = route.current,
                  phase == .focus, countdownMinutes == current.minutes,
                  elapsed <= Double(current.minutes * 60),
                  !finishedCountdown || (startedAt == nil && elapsed == Double(current.minutes * 60)) else { return false }
        }
        guard (1...180).contains(focusMinutes), (1...60).contains(breakMinutes), (1...240).contains(countdownMinutes),
              (1...120).contains(rules.longBreakMinutes), (2...12).contains(rules.roundsPerLongBreak),
              elapsed.isFinite, elapsed >= 0, elapsed <= 366 * 86400,
              completedFocusSessions >= 0, completedFocusSessions < 1000000,
              (cycleCompletions ?? 0) >= 0,
              (cycleCompletions ?? 0) <= rules.roundsPerLongBreak,
              (startedAt?.timeIntervalSinceReferenceDate.isFinite ?? true),
              (history?.count ?? 0) <= 100000,
              (completedDates?.count ?? 0) <= 100000 else { return false }
        return (history ?? []).allSatisfy {
            $0.start.timeIntervalSinceReferenceDate.isFinite && $0.end.timeIntervalSinceReferenceDate.isFinite &&
            $0.end > $0.start && $0.end.timeIntervalSince($0.start) <= 366 * 86400
        } && (completedDates ?? []).allSatisfy { $0.timeIntervalSinceReferenceDate.isFinite }
    }

    /// Corrupted route metadata may not fabricate new study history or resume.
    mutating func discardInvalidRoute() {
        guard let route = activeRoute else { return }
        guard route.isValid, mode == .countdown, phase == .focus,
              let current = route.current, countdownMinutes == current.minutes,
              elapsed.isFinite, elapsed >= 0, elapsed <= Double(current.minutes * 60),
              (startedAt?.timeIntervalSinceReferenceDate.isFinite ?? true),
              !finishedCountdown || (startedAt == nil && elapsed == Double(current.minutes * 60)) else {
            activeRoute = nil
            clearContinuationCue()
            mode = .countdown
            phase = .focus
            countdownMinutes = min(240,max(1,countdownMinutes))
            elapsed = 0
            startedAt = nil
            finishedCountdown = false
            return
        }
    }

    private func activeRecord(at now: Date) -> FocusRecord? {
        guard isStudyPhase, let start = startedAt else { return nil }
        let end = mode == .stopwatch ? now : min(now, start.addingTimeInterval(max(0, duration - elapsed)))
        guard end > start else { return nil }
        return FocusRecord(start: start, end: end, mode: mode, taskID: selectedTaskID)
    }
    private mutating func saveActiveRecord(at now: Date) {
        guard let record = activeRecord(at: now) else { return }
        var records = history ?? []
        records.append(record)
        // Keep a full year of active intervals without retaining an unbounded history.
        let cutoff = now.addingTimeInterval(-366 * 86400)
        history = records.filter { $0.end >= cutoff }
    }
    /// Do not change existing historical/subject totals. This optional
    /// read-only visualization depicts the union of actually covered time.
    /// Saved coverage wins when an old imported record overlaps the actual
    /// active prefix; only its otherwise-uncovered time is shown as current.
    func dayTrace(at reference:Date,calendar:Calendar = .current)->FocusDayTrace? {
        guard reference.timeIntervalSinceReferenceDate.isFinite,
              let day=calendar.dateInterval(of:.day,for:reference),
              day.duration.isFinite,day.duration>0,day.duration<=172800,
              reference>=day.start,reference<day.end else {return nil}
        func clipped(_ record:FocusRecord,kind:FocusDayTrace.Kind)->FocusDayTrace.Segment? {
            guard record.start.timeIntervalSinceReferenceDate.isFinite,
                  record.end.timeIntervalSinceReferenceDate.isFinite,record.end>record.start else {return nil}
            let start=max(day.start,record.start)
            let end=min(day.end,min(reference,record.end))
            guard end>start else {return nil}
            return .init(start:start,end:end,kind:kind)
        }
        let raw=(history ?? []).compactMap{clipped($0,kind:.recorded)}.sorted{
            $0.start==$1.start ? $0.end<$1.end:$0.start<$1.start
        }
        var saved:[FocusDayTrace.Segment]=[]
        var overlap=false
        for item in raw {
            if let last=saved.last,item.start<=last.end {
                if item.start<last.end {overlap=true}
                saved[saved.count-1] = .init(start:last.start,end:max(last.end,item.end),kind:.recorded)
            } else {saved.append(item)}
        }
        var segments=saved
        if let current=activeRecord(at:reference).flatMap({clipped($0,kind:.current)}) {
            var cursor=current.start
            for record in saved {
                if record.end<=cursor {continue}
                if record.start>=current.end {break}
                if record.start>cursor {
                    segments.append(.init(start:cursor,end:min(record.start,current.end),kind:.current))
                }
                overlap=true
                cursor=max(cursor,record.end)
                if cursor>=current.end {break}
            }
            if cursor<current.end {segments.append(.init(start:cursor,end:current.end,kind:.current))}
        }
        return FocusDayTrace(reference:reference,day:day,calendar:calendar,
                             segments:segments.sorted{$0.start<$1.start},overlappingRecords:overlap)
    }

    func focusSeconds(on day: Date, asOf now: Date, calendar: Calendar = .current) -> TimeInterval {
        guard let interval = calendar.dateInterval(of: .day, for: day) else { return 0 }
        let recorded = (history ?? []).reduce(0) { $0 + $1.overlap(with: interval) }
        return recorded + (activeRecord(at: now)?.overlap(with: interval) ?? 0)
    }
    func taskSeconds(for id: UUID, asOf now: Date = .now) -> TimeInterval {
        let recorded = (history ?? []).filter { $0.taskID == id }.reduce(0) { $0 + max(0, $1.end.timeIntervalSince($1.start)) }
        let active = activeRecord(at: now)
        if let active, active.taskID == id { return recorded + max(0, active.end.timeIntervalSince(active.start)) }
        return recorded
    }
    func taskTotals(asOf now: Date = .now) -> [UUID: TimeInterval] {
        var totals: [UUID: TimeInterval] = [:]
        for record in history ?? [] {
            if let id = record.taskID { totals[id, default: 0] += max(0, record.end.timeIntervalSince(record.start)) }
        }
        if let active = activeRecord(at: now), let id = active.taskID {
            totals[id, default: 0] += max(0, active.end.timeIntervalSince(active.start))
        }
        return totals
    }
    /// Group actual completed and active focus intervals by the task's current subject.
    /// Deleted, unclassified, and unlinked tasks remain distinct; no time is discarded.
    func subjectBreakdown(tasks: [StudyTask], days: Int = 1, asOf now: Date = .now,
                          calendar: Calendar = .current) -> [SubjectFocus] {
        let today = calendar.startOfDay(for: now)
        guard let start = calendar.date(byAdding: .day, value: 1 - min(max(days, 1), 31), to: today),
              now > start else { return [] }
        let interval = DateInterval(start: start, end: now)
        var current: [UUID: StudyTask] = [:]
        for task in tasks { current[task.id] = task }
        var groups: [StudyFocusBucket: TimeInterval] = [:]
        func accumulate(_ record: FocusRecord) {
            let duration = record.overlap(with: interval)
            guard duration > 0 else { return }
            let bucket: StudyFocusBucket
            if let id = record.taskID {
                if let task = current[id] {
                    bucket = task.subject.map { StudyFocusBucket.subject($0) } ?? .unclassified
                } else { bucket = .deletedTask }
            } else { bucket = .noTask }
            groups[bucket, default: 0] += duration
        }
        for record in history ?? [] { accumulate(record) }
        if let active = activeRecord(at: now) { accumulate(active) }
        return groups.map { SubjectFocus(bucket: $0.key, seconds: $0.value) }.sorted {
            $0.seconds == $1.seconds ? $0.bucket.label < $1.bucket.label : $0.seconds > $1.seconds
        }
    }
    mutating func selectTask(_ id: UUID?, at now: Date = .now) {
        guard id != selectedTaskID else { return }
        clearContinuationCue()
        if isRunning, !reconcile(at: now) {
            // Split the running interval at the exact selection time, without changing
            // the timer's elapsed time or original countdown deadline.
            let accumulated = elapsedAt(now)
            saveActiveRecord(at: now)
            elapsed = accumulated
            startedAt = now
        }
        selectedTaskID = id
    }
    func focusDays(ending now: Date, count: Int = 7, calendar: Calendar = .current) -> [DailyFocus] {
        let today = calendar.startOfDay(for: now)
        return (0..<max(1, min(count, 31))).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DailyFocus(date: date, seconds: focusSeconds(on: date, asOf: now, calendar: calendar))
        }
    }
    func completedRounds(on day: Date, calendar: Calendar = .current) -> Int {
        (completedDates ?? []).filter { calendar.isDate($0, inSameDayAs: day) }.count
    }

    var isRunning: Bool { startedAt != nil }
    /// Quick duration controls use the current timer mode and Pomodoro phase.
    var allowedPresetMinutes: ClosedRange<Int>? {
        switch mode {
        case .stopwatch: return nil
        case .countdown: return 1...240
        case .pomodoro:
            switch phase {
            case .focus: return 1...180
            case .rest: return 1...60
            case .longRest: return 1...120
            }
        }
    }
    var quickPresetMinutes: [Int] {
        switch mode {
        case .stopwatch: return []
        case .countdown: return [30,45,60,90]
        case .pomodoro:
            switch phase {
            case .focus: return [15,25,45,60]
            case .rest: return [3,5,10,15]
            case .longRest: return [10,15,20,30]
            }
        }
    }
    var additionalPresetMinutes: [Int] {
        switch mode {
        case .stopwatch: return []
        case .countdown: return [5,10,15,25,75,120,150,180,240]
        case .pomodoro:
            switch phase {
            case .focus: return [5,10,30,75,90,120,180]
            case .rest: return [1,2,20,30,45,60]
            case .longRest: return [5,45,60,90,120]
            }
        }
    }
    func acceptsPreset(_ minutes: Int) -> Bool {
        activeRoute == nil && !isRunning && (allowedPresetMinutes?.contains(minutes) ?? false) &&
            Int(duration / 60) != minutes
    }
    var duration: TimeInterval {
        switch mode {
        case .pomodoro:
            switch phase {
            case .focus: return Double(focusMinutes) * 60
            case .rest: return Double(breakMinutes) * 60
            case .longRest: return Double(rules.longBreakMinutes) * 60
            }
        case .countdown: return Double(countdownMinutes) * 60
        case .stopwatch: return 0
        }
    }
    func elapsedAt(_ now: Date) -> TimeInterval {
        max(0, elapsed + (startedAt.map { max(0, now.timeIntervalSince($0)) } ?? 0))
    }
    func displaySeconds(at now: Date) -> Int {
        if mode == .stopwatch { return Int(elapsedAt(now).rounded(.down)) }
        return Int(max(0, duration - elapsedAt(now)).rounded(.up))
    }
    func progress(at now: Date) -> Double {
        guard duration > 0 else { return 0 }
        return min(1, elapsedAt(now) / duration)
    }
    /// Start a route only from an explicit departure. A stopped, unfinished
    /// segment resumes as usual; a completed segment waits for another tap.
    @discardableResult mutating func startRoute(_ plan: FocusRoutePlan, at now: Date) -> Bool {
        guard !isRunning, plan.isValid, let first = plan.segments.first else { return false }
        reset(at: now)
        mode = .countdown
        phase = .focus
        countdownMinutes = first.minutes
        activeRoute = FocusRouteState(plan: plan)
        start(at: now)
        return true
    }
    mutating func start(at now: Date) {
        guard !isRunning else { return }
        // Continuing, departing or beginning a real stop consumes this cue.
        // A future pause/wait starts with no old note.
        clearContinuationCue()
        if mode == .countdown && finishedCountdown {
            if var route = activeRoute, route.isValid {
                route.advanceOrRestart()
                if let segment = route.current {
                    activeRoute = route
                    countdownMinutes = segment.minutes
                    elapsed = 0
                    finishedCountdown = false
                } else { reset(at: now) }
            } else { reset(at: now) }
        }
        startedAt = now
    }
    @discardableResult mutating func adjustNextStop(ifUnchanged request:FocusNextStopAdjustmentIntent,
                                                    minutes:Int,at now:Date)->Bool {
        guard request.permits(current:self,minutes:minutes,at:now),
              var route=activeRoute,route.replaceOnlyUpcomingStop(minutes:minutes) else {return false}
        activeRoute=route
        return true
    }
    func upcomingStudyForAdjustment(at now:Date)->FocusRoutePlan.Segment? {
        guard now.timeIntervalSinceReferenceDate.isFinite,mode == .countdown,
              let route=activeRoute,route.isValid,let current=route.current,
              let next=route.next,!next.isStop else {return nil}
        if finishedCountdown {
            guard !isRunning,elapsed==duration else {return nil}
        } else {
            guard current.isStop,(isRunning || elapsed>0),
                  elapsedAt(now).isFinite,elapsedAt(now)>=0,elapsedAt(now)<duration else {return nil}
        }
        return next
    }
    @discardableResult mutating func adjustNextStudy(ifUnchanged request:FocusNextStudyAdjustmentIntent,
                                                     minutes:Int,at now:Date)->Bool {
        guard request.permits(current:self,minutes:minutes,at:now),
              var route=activeRoute,route.replaceUpcomingStudy(station:request.station,minutes:minutes) else {return false}
        activeRoute=route
        return true
    }
    @discardableResult mutating func swapUpcomingStations(ifUnchanged request:FocusUpcomingStationSwapIntent,
                                                          at now:Date)->Bool {
        guard request.permits(current:self,at:now),var route=activeRoute,
              route.swapUpcomingNamedStudies() else {return false}
        activeRoute=route
        return true
    }
    func canEndStopoverEarly(at now:Date)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,mode == .countdown,
              let route=activeRoute,route.isValid,route.current?.isStop == true,
              let next=route.next,!next.isStop,!finishedCountdown,
              isRunning || elapsed>0 else {return false}
        let actual=elapsedAt(now)
        return actual.isFinite && actual>=0 && actual<duration
    }
    /// The actual next study deadline starts now, without constructing an
    /// intermediate finished state or attributing any stop time to learning.
    @discardableResult mutating func endStopoverEarly(ifUnchanged request:FocusStopoverAdvanceIntent,
                                                       confirmed:Bool,at now:Date)->Bool {
        guard request.permits(current:self,confirmed:confirmed,at:now),
              var route=activeRoute,route.advanceAfterShortenedStop(elapsed:elapsedAt(now)),
              let next=route.current,!next.isStop else {return false}
        clearContinuationCue()
        activeRoute=route
        countdownMinutes=next.minutes
        elapsed=0
        startedAt=now
        finishedCountdown=false
        return true
    }
    /// Preserve the actual start, elapsed prefix, task, history and all
    /// other fields. The same absolute deadline alone moves by the amount.
    @discardableResult mutating func extendCountdown(_ request:FocusCountdownExtensionIntent,minutes:Int,at now:Date)->Bool {
        guard request.permits(current:self,minutes:minutes,at:now) else {return false}
        var next=self
        next.countdownMinutes += minutes
        guard let actual=next.deadline,
              abs(actual.timeIntervalSince(request.deadline.addingTimeInterval(Double(minutes*60))))<0.000001 else {return false}
        self=next
        return true
    }

    /// Replace only the displayed paused total. No reset, no new history,
    /// no task change, no implicit resume or completion.
    @discardableResult mutating func adjustPausedCountdown(_ request:FocusPausedCountdownAdjustmentIntent,
                                                              delta:Int,at now:Date)->Bool {
        guard request.permits(current:self,delta:delta,at:now),
              let remaining=request.remainingSeconds(delta:delta) else {return false}
        var next=self
        next.countdownMinutes += delta
        guard !next.isRunning,next.startedAt==nil,next.deadline==nil,!next.finishedCountdown,
              next.elapsed==elapsed,next.displaySeconds(at:now)==remaining else {return false}
        self=next
        return true
    }

    mutating func pause(at now: Date) {
        guard isRunning else { return }
        if reconcile(at: now) { return }
        saveActiveRecord(at: now)
        elapsed = elapsedAt(now)
        startedAt = nil
    }
    mutating func reset(at now: Date = .now) {
        saveActiveRecord(at: now)
        clearContinuationCue()
        elapsed = 0
        startedAt = nil
        finishedCountdown = false
        activeRoute = nil
    }
    @discardableResult mutating func prepareNextJourneyFromStopwatch(_ request:FocusStopwatchNextJourneyIntent,
                                                    confirmed:Bool,at now:Date)->Bool {
        guard confirmed,request.permits(current:self,at:now) else {return false}
        var next=self
        next.changeMode(.countdown,at:now)
        next.configure(focus:focusMinutes,rest:breakMinutes,countdown:request.minutes,at:now)
        guard next.mode == .countdown,next.phase == .focus,!next.isRunning,
              next.elapsed==0,next.deadline==nil,!next.finishedCountdown,next.activeRoute==nil,
              next.history==history,next.completedDates==completedDates,
              next.completedFocusSessions==completedFocusSessions,next.selectedTaskID==selectedTaskID,
              next.cycleCompletions==cycleCompletions,next.pomodoroRules==pomodoroRules,
              next.focusMinutes==focusMinutes,next.breakMinutes==breakMinutes,
              next.countdownMinutes==request.minutes,next.continuationCue==nil else {return false}
        self=next;return true
    }
    mutating func changeMode(_ newMode: TimerMode, at now: Date = .now) {
        guard newMode != mode else { return }
        reset(at: now)
        mode = newMode
        phase = .focus
    }
    mutating func configure(focus: Int, rest: Int, countdown: Int, at now: Date = .now) {
        reset(at: now)
        focusMinutes = min(max(focus, 1), 180)
        breakMinutes = min(max(rest, 1), 60)
        countdownMinutes = min(max(countdown, 1), 240)
    }
    mutating func configurePomodoro(longBreak: Int, rounds: Int, autoAdvance: Bool) {
        pomodoroRules = PomodoroRules(longBreakMinutes: min(max(longBreak, 1), 120), roundsPerLongBreak: min(max(rounds, 2), 12), autoAdvance: autoAdvance)
        if let progress = cycleCompletions { cycleCompletions = min(progress, rules.roundsPerLongBreak - 1) }
    }
    mutating func skipRest(at now: Date = .now) {
        guard mode == .pomodoro, phase != .focus else { return }
        reset(at: now)
        phase = .focus
    }
    /// Never fabricate a chain of unattended focus sessions after a long suspension.
    @discardableResult mutating func advanceIfDue(at now: Date, inForeground: Bool) -> Bool {
        let scheduledEnd = deadline
        guard reconcile(at: now) else { return false }
        if mode == .pomodoro, rules.autoAdvance, inForeground, let scheduledEnd,
           now.timeIntervalSince(scheduledEnd) <= 3 {
            start(at: now)
        }
        return true
    }
    /// End a phase only once, even after a suspended app resumes.
    @discardableResult mutating func reconcile(at now: Date) -> Bool {
        guard isRunning, mode != .stopwatch, elapsedAt(now) >= duration else { return false }
        let finishedAt = startedAt?.addingTimeInterval(max(0, duration - elapsed)) ?? now
        saveActiveRecord(at: finishedAt)
        clearContinuationCue()
        startedAt = nil
        if mode == .pomodoro {
            if phase == .focus {
                completedFocusSessions += 1
                var dates = completedDates ?? []
                dates.append(finishedAt)
                completedDates = dates.filter { $0 >= now.addingTimeInterval(-366 * 86400) }
                let count = (cycleCompletions ?? 0) + 1
                if count >= rules.roundsPerLongBreak {
                    phase = .longRest
                    cycleCompletions = 0
                } else {
                    phase = .rest
                    cycleCompletions = count
                }
            } else { phase = .focus }
            elapsed = 0
        } else {
            elapsed = duration
            finishedCountdown = true
        }
        return true
    }
}

enum StudySubject: String, Codable, CaseIterable, Identifiable {
    case chinese = "语文", math = "数学", english = "英语", physics = "物理", chemistry = "化学"
    case biology = "生物", history = "历史", politics = "政治", geography = "地理", other = "其他"
    var id: Self { self }
}

enum TaskFilter: String, CaseIterable, Identifiable {
    case today = "今日", upcoming = "未来", all = "全部"
    var id: Self { self }
    func includes(_ task: StudyTask, on now: Date, calendar: Calendar = .current) -> Bool {
        let start = calendar.startOfDay(for: now)
        switch self {
        case .all: return true
        case .upcoming:
            guard let due = task.dueDate else { return false }
            return calendar.startOfDay(for: due) > start
        case .today:
            // Completed older dated tasks belong in All, not today's progress.
            if task.isDone, let completed = task.completedAt {
                return calendar.isDate(completed, inSameDayAs: now)
            }
            guard let due = task.dueDate else { return true }
            return calendar.startOfDay(for: due) <= start
        }
    }
}

struct StudyTask: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var isDone = false
    var createdAt = Date()
    // Optional values support migrating earlier versions without losing tasks.
    var dueDate: Date?
    var subject: StudySubject?
    var important: Bool?
    var notes: String?
    var completedAt: Date?
    /// Optional per-assignment workload budget. Older task backups decode nil.
    var estimatedMinutes: Int?

    /// The existing task title normalization, shared by every explicit
    /// quick-add path. No goal/selection or schedule is represented here.
    static let titleLimit=160
    static func cleanedTitle(_ value:String)->String? {
        let cleaned=value.trimmingCharacters(in:.whitespacesAndNewlines)
        return cleaned.isEmpty ? nil:String(cleaned.prefix(titleLimit))
    }

    var validEstimatedMinutes: Int? {
        guard let estimatedMinutes, (5...480).contains(estimatedMinutes) else { return nil }
        return estimatedMinutes
    }
    func remainingEstimatedSeconds(focusedSeconds: TimeInterval) -> TimeInterval? {
        guard let minutes = validEstimatedMinutes else { return nil }
        return isDone ? 0 : max(0, Double(minutes * 60) - max(0, focusedSeconds))
    }
    func isOverdue(on now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard !isDone, let dueDate else { return false }
        return calendar.startOfDay(for: dueDate) < calendar.startOfDay(for: now)
    }
    mutating func toggleCompletion(at now: Date = .now) {
        isDone.toggle()
        completedAt = isDone ? now : nil
    }
}

/// One ephemeral draft in the actual fullscreen cover. Use its ID as the
/// new task ID so a repeated/stale submission cannot create another task.
struct ImmersiveQuickTaskDraft:Identifiable,Equatable {
    let id=UUID()
    var title=""
    var validTitle:String? {
        let trimmed=title.trimmingCharacters(in:.whitespacesAndNewlines)
        guard trimmed.count<=StudyTask.titleLimit else {return nil}
        return StudyTask.cleanedTitle(title)
    }
    func newTask()->StudyTask? {
        guard let validTitle else {return nil}
        var task=StudyTask(title:validTitle)
        task.id=id
        return task
    }
}

/// Sort without mutating the user's manual order; ties retain that order.
enum StudyTaskSort: String, CaseIterable, Identifiable {
    case manual = "手动", deadline = "截止日期", priority = "重要优先"
    var id: Self { self }
    func ordered(_ tasks: [StudyTask]) -> [StudyTask] {
        guard self != .manual else { return tasks }
        return tasks.enumerated().sorted { a, b in
            let lhs = a.element, rhs = b.element
            if lhs.isDone != rhs.isDone { return !lhs.isDone }
            if self == .priority, (lhs.important == true) != (rhs.important == true) {
                return lhs.important == true
            }
            let left = lhs.dueDate ?? .distantFuture, right = rhs.dueDate ?? .distantFuture
            if left != right { return left < right }
            return a.offset < b.offset
        }.map { $0.element }
    }
}

struct StudyWorkload: Equatable {
    var remainingSeconds: TimeInterval = 0
    var estimatedTasks = 0
    var unestimatedTasks = 0
    var remainingMinutes: Int { Int(ceil(remainingSeconds / 60)) }
    init(tasks: [StudyTask], session: FocusSession, at now: Date = .now) {
        let totals = session.taskTotals(asOf: now)
        for task in tasks where !task.isDone {
            if let seconds = task.remainingEstimatedSeconds(focusedSeconds: totals[task.id] ?? 0) {
                remainingSeconds += seconds
                estimatedTasks += 1
            } else { unestimatedTasks += 1 }
        }
    }
}

enum StudyFocusBucket: Hashable {
    case subject(StudySubject), unclassified, noTask, deletedTask
    var label: String {
        switch self {
        case .subject(let subject): subject.rawValue
        case .unclassified: "未分类作业"
        case .noTask: "未关联作业"
        case .deletedTask: "已删除作业"
        }
    }
}
struct SubjectFocus: Identifiable, Equatable {
    let bucket: StudyFocusBucket
    let seconds: TimeInterval
    var id: StudyFocusBucket { bucket }
}

/// A completion delight belongs to an actual fresh focus/countdown completion,
/// never to a skipped break or an old deadline reconciled after suspension.
enum CompletionFeedbackPolicy {
    static func shouldCelebrate(mode:TimerMode, previousPhase:FocusPhase,
                                deadline:Date?, now:Date, foreground:Bool) -> Bool {
        guard foreground, let deadline, (0...3).contains(now.timeIntervalSince(deadline)) else { return false }
        return mode == .countdown || (mode == .pomodoro && previousPhase == .focus)
    }
}


/// Short wide windows keep their primary stage and auxiliary controls
/// beside each other; a wide tall iPad continues the original layout.
enum WindowlineLayoutPolicy {
    static func usesSideDock(width:Double,height:Double)->Bool {
        width.isFinite && height.isFinite && width>=520 && height>0 && height<540 && width>height*1.15
    }
}

/// The toolbar spends width on real 44-point controls before it asks a
/// scene title or restore action to share their row. No second view owner.
enum ImmersiveToolbarPacking:Equatable {
    case inline,stacked,splitControls
    static func choose(width:Double,leading:Double,center:Double,trailing:Double,gap:Double)->Self {
        guard [width,leading,center,trailing,gap].allSatisfy({$0.isFinite && $0>=0}) else {return .splitControls}
        if leading+center+trailing+gap*2<=width {return .inline}
        if leading+trailing+gap<=width {return .stacked}
        return .splitControls
    }
}

/// Pure expected media geometry, independent of an SDK rectangle overlay.
/// The UI probe converts only measured comparisons to native CGFloat.
struct LocalMovieFrame: Equatable {
    let x: Double
    let y: Double
    let width: Double
    let height: Double
    var midX: Double { x + width / 2.0 }
}

/// User-imported visual-only footage preserves its entire source by default.
enum LocalMoviePresentation:String,CaseIterable,Identifiable {
    case complete,fill,cabinComplete,cabinFill
    var id:Self {self}
    init(stored:String) {self=Self(rawValue:stored) ?? .complete}
    var fitsOriginal:Bool {self == .complete || self == .cabinComplete}
    var wantsCabin:Bool {self == .cabinComplete || self == .cabinFill}
    var ordinary:Self {fitsOriginal ? .complete:.fill}
    var inCabin:Self {fitsOriginal ? .cabinComplete:.cabinFill}
    var title:String {
        if wantsCabin {return fitsOriginal ? "车窗内 · 完整显示":"车窗内 · 填满（可能裁切）"}
        return fitsOriginal ? "完整显示":"填满（可能裁切）"
    }
    func title(cabinAvailable:Bool)->String {cabinAvailable ? title:ordinary.title}
    var explanation:String {
        fitsOriginal ? "等比完整画面，留边及透明区域使用暗底。":"等比填满，纵横比例不同可能裁掉部分画面。"
    }
    /// Expected centered native media rect. Fit retains the full source;
    /// fill may extend beyond the viewport. Never stretch either axis.
    func frame(width:Double,height:Double,sourceWidth:Double,sourceHeight:Double)->LocalMovieFrame? {
        guard width.isFinite,height.isFinite,sourceWidth.isFinite,sourceHeight.isFinite,
              width>0,height>0,sourceWidth>0,sourceHeight>0 else {return nil}
        let horizontalScale: Double = width / sourceWidth
        let verticalScale: Double = height / sourceHeight
        let scale: Double = fitsOriginal ? min(horizontalScale, verticalScale) : max(horizontalScale, verticalScale)
        let w: Double = sourceWidth * scale
        let h: Double = sourceHeight * scale
        guard w.isFinite, h.isFinite, w > 0, h > 0 else { return nil }
        let originX: Double = (width - w) / 2.0
        let originY: Double = (height - h) / 2.0
        return LocalMovieFrame(x: originX, y: originY, width: w, height: h)
    }
}

/// The still decoder is one bounded, oriented image, never another
/// playing surface. The existing photo budget is reused at actual viewport
/// scale; a low-resolution source is never enlarged during extraction.
enum LocalMovieStillBudget {
    static func pixelBand(width:Double,height:Double,scale:Double,efficient:Bool)->Int? {
        guard width.isFinite,height.isFinite,scale.isFinite,width>0,height>0,scale>0 else {return nil}
        return PhotoDecodePolicy.cacheMaxPixel(width:width,height:height,scale:scale,efficient:efficient)
    }

    static func sourceLimit(pixelBand:Int,nativeWidth:Double,nativeHeight:Double)->Int? {
        guard (1...4096).contains(pixelBand),nativeWidth.isFinite,nativeHeight.isFinite,
              nativeWidth>0,nativeHeight>0 else {return nil}
        let longest=min(Double(pixelBand),max(nativeWidth,nativeHeight))
        guard longest>=1 else {return nil}
        return Int(longest.rounded(.down))
    }
}

/// Select media using actual viewport geometry, not a device name or orientation flag.
/// Never magnify a horizontal movie to fill a portrait viewport.
enum RainViewportMediaPolicy {
    enum Selection: Equatable {
        case portraitVideo, landscapeVideo, portraitPhoto, landscapePhoto
    }
    static func isPortrait(width:Double,height:Double)->Bool {
        !width.isFinite || !height.isFinite || width <= 0 || height <= 0 || width <= height
    }
    /// Fraction of the source retained along its cropped axis by aspect fill.
    static func retainedFraction(width:Double,height:Double,sourceAspect:Double)->Double {
        guard width.isFinite,height.isFinite,sourceAspect.isFinite,
              width>0,height>0,sourceAspect>0 else {return 0}
        let aspect=width/height
        return min(aspect/sourceAspect,sourceAspect/aspect)
    }
    static func fillsWithoutHeavyCrop(width:Double,height:Double,sourceAspect:Double)->Bool {
        retainedFraction(width:width,height:height,sourceAspect:sourceAspect) >= 0.70
    }
    /// A complete known 9:16 original photograph within the existing
    /// physical cabin aperture. Keep its outer geometry, but never stretch
    /// or aspect-fill this safe optical insert. Very different apertures
    /// retain the existing presentation rather than force wide dead bands.
    struct OpticalPortrait:Equatable {
        let width:Double
        let height:Double
    }
    static func completePortraitPhoto(width:Double,height:Double,sourceAspect:Double)->OpticalPortrait? {
        guard width.isFinite,height.isFinite,sourceAspect.isFinite,width>0,height>width,
              abs(sourceAspect-9.0/16.0)<0.003 else {return nil}
        let h=min(height,width/sourceAspect),w=h*sourceAspect
        guard w>=width*0.90,h>=height*0.90 else {return nil}
        return OpticalPortrait(width:w,height:h)
    }
    // The bundled horizontal photo animation is exactly 1920×1080.
    static let landscapeSourceAspect=16.0/9.0
    static func select(width:Double,height:Double,portraitVideoAvailable:Bool,landscapeVideoAvailable:Bool)->Selection {
        if isPortrait(width:width,height:height) {
            return portraitVideoAvailable && fillsWithoutHeavyCrop(width:width,height:height,sourceAspect:9.0/16.0)
                ? .portraitVideo:.portraitPhoto
        }
        return landscapeVideoAvailable && fillsWithoutHeavyCrop(width:width,height:height,sourceAspect:landscapeSourceAspect)
            ? .landscapeVideo:.landscapePhoto
    }
}

/// Framing policy for the original railway cabin. The aperture itself, not
/// the device orientation or a stretched landscape movie, drives media choice.
/// Static interior pigments only. The existing selected exterior has its
/// own light/dim pipeline; never grade it again or tint an imported movie.
struct TrainCabinTone:Equatable {
    enum Mood:String {case overcast,daylight,night}
    enum Material {case interior,textile}
    struct RGB:Equatable {
        let red:Double
        let green:Double
        let blue:Double
    }
    let mood:Mood
    let dim:Double

    init(rainLightKey:String,sceneDim:Double,imported:Bool=false) {
        // User movies have no inferred time of day or rain color treatment.
        mood=imported ? .overcast:(Mood(rawValue:rainLightKey) ?? .overcast)
        dim=sceneDim.isFinite ? min(0.40,max(0,sceneDim)):0.05
    }
    func color(red:Double,green:Double,blue:Double,material:Material = .interior)->RGB {
        // Preserve the original familiar cabin palette at the ordinary
        // overcast/default 0.05 dim; follow the existing explicit dim alone.
        let level=(1.0-dim)/(1.0-0.05)
        let factors:RGB
        switch (mood,material) {
        case (.night,.interior):factors=RGB(red:0.79,green:0.73,blue:0.66)
        case (.night,.textile):factors=RGB(red:0.73,green:0.77,blue:0.80)
        case (.daylight,.interior):factors=RGB(red:0.98,green:1.0,blue:1.02)
        case (.daylight,.textile):factors=RGB(red:1.0,green:1.0,blue:1.01)
        case (.overcast,_):factors=RGB(red:1,green:1,blue:1)
        }
        func channel(_ value:Double,_ factor:Double)->Double {
            guard value.isFinite else {return 0}
            return min(1,max(0,value*factor*level))
        }
        return RGB(red:channel(red,factors.red),green:channel(green,factors.green),blue:channel(blue,factors.blue))
    }
}

/// A local visual preference for the original train interior only. Never
/// mirrors the exterior film, changes the actual window aperture or moves UI.
enum TrainSeatPerspective:String,CaseIterable {
    case rightSeat, leftSeat, windowFirst, studyDesk
    init(stored:String) {self=Self(rawValue:stored) ?? .rightSeat}
    var title:String {
        switch self {
        case .rightSeat:return "右侧座椅"
        case .leftSeat:return "左侧座椅"
        case .windowFirst:return "窗景优先"
        case .studyDesk:return "靠窗书桌"
        }
    }
    var foregroundScale:Double {self == .leftSeat ? -1 : 1}
    var showsSeat:Bool {self == .rightSeat || self == .leftSeat}
    /// The new stored view has no geometry in other source modes. The
    /// original right-seat composition remains their safe default.
    func forOfflineRain(_ available:Bool)->Self {
        self == .studyDesk && !available ? .rightSeat:self
    }
}

/// An original static study-side table, completely below the existing
/// aperture. A compact or wide viewport cannot crop the original scenery
/// to make a desk fit. Its selection may remain for the next safe portrait.
enum TrainStudyDeskPolicy {
    struct Region:Equatable {
        let x:Double
        let y:Double
        let width:Double
        let height:Double
    }
    static func region(width:Double,height:Double)->Region? {
        guard width.isFinite,height.isFinite,width>=414,height>=850,width/height<=0.60,
              let opening=TrainJourneyPolicy.aperture(width:width,height:height),opening.portrait else {return nil}
        let x=width*0.66
        // Leave the real molding and sill above the table. In the compact
        // view the existing clock ticket sits to its left, not on the desk.
        let y=max(height*0.785,opening.y+opening.height+18)
        let w=width*0.31
        let h=min(86,height*0.90-y)
        guard w>=126,h>=50,x+w<width,y+h<=height else {return nil}
        return Region(x:x,y:y,width:w,height:h)
    }
    /// The same selected desk inside a full-height ordinary immersion.
    /// The bundled 1908×3392 portrait photograph is exactly 9:16. Reserve
    /// the entire table, reading controls, MusicKit and system insets before
    /// creating the source-shaped pane; never force it onto smaller screens.
    struct CabinLayout:Equatable {
        let aperture:TrainJourneyPolicy.Aperture
        let desk:Region
        let controlsTop:Double
    }
    static func cabin(width:Double,height:Double,top:Double,bottom:Double,
                      leading:Double,trailing:Double,route:Bool=false)->CabinLayout? {
        guard [width,height,top,bottom,leading,trailing].allSatisfy({$0.isFinite}),
              width>=414,width<=500,height>=940,width/height<=0.54,
              top>=0,bottom>=0,leading>=0,trailing>=0,
              leading+trailing<=20,top<=75,bottom<=40 else {return nil}
        let y=top+86
        let additional=route ? 34.0:0
        let h=min(height*0.40,height-y-bottom-410-additional)
        let w=h*9/16
        guard h>=330,w>=185,w<=width-leading-trailing-64 else {return nil}
        let aperture=TrainJourneyPolicy.Aperture(x:(width-w)/2,y:y,width:w,height:h,
                                                  cornerRadius:16,portrait:true)
        let desk=Region(x:leading+24,y:y+h+18,width:width-leading-trailing-48,height:83)
        let controlsTop=desk.y+desk.height+10
        // 198pt for the compact real clock & two existing control rows,
        // 94pt for MusicKit and the ordinary bottom margins.
        guard controlsTop+292+additional<=height-bottom,desk.width>=350 else {return nil}
        return CabinLayout(aperture:aperture,desk:desk,controlsTop:controlsTop)
    }
    static func effective(_ selection:TrainSeatPerspective,width:Double,height:Double)->TrainSeatPerspective {
        selection == .studyDesk && region(width:width,height:height)==nil ? .windowFirst:selection
    }
}

/// A temporary full-screen composition of the already mounted built-in
/// train rain window. The user's real protected interval is still the only
/// clock; an actual waiting/terminal/idle or due interval must reveal its
/// original controls instead. No external media is opened by this policy.
/// The real running intermediate stop can make space for the window.
    /// Eligibility never mutates a route, introduces a clock, or promises
    /// that a compact layout fits; actual ViewThatFits owns that decision.
enum FocusStopoverLoungePolicy {
    static func reservesWindow(session:FocusSession,at now:Date,train:Bool,owner:Bool,
                               width:Double,height:Double)->Double? {
        guard train,owner,now.timeIntervalSinceReferenceDate.isFinite,
              width.isFinite,height.isFinite,width>=360,height>=590,width<height,
              session.mode == .countdown,session.isRunning,!session.isStudyPhase,!session.finishedCountdown,
              let deadline=session.deadline,deadline>now,
              let route=session.activeRoute,route.isValid,route.plan.studyMinutes.count==2,
              route.current?.isStop==true,route.next?.isStop==false else {return nil}
        return max(170,height*0.28)
    }
}

enum FocusWindowGlancePolicy {
    static func eligible(session:FocusSession,at now:Date,train:Bool,quiet:Bool,sceneKey:String,
                         localVideo:Bool,onlineVideo:Bool,accessibility:Bool)->Bool {
        guard !accessibility,TrainJourneyPolicy.framesOfflineRain(enabled:train,quiet:quiet,sceneKey:sceneKey,
                localVideo:localVideo,onlineVideo:onlineVideo),
              let safe=FocusPureControlIntent(session:session) else {return false}
        return safe.permits(current:session,at:now)
    }
}

/// The same existing small-clock presentation on a real coastal window.
extension FocusWindowGlancePolicy {
    static func coastalEligible(session:FocusSession,at now:Date,selected:Bool,train:Bool,quiet:Bool,still:Bool,
                                sceneKey:String,localVideo:Bool,onlineVideo:Bool,accessibility:Bool,
                                width:Double,height:Double)->Bool {
        guard selected,!accessibility,session.isRunning,session.isStudyPhase,session.mode != .stopwatch,
              TrainJourneyPolicy.allowsCoastalWindow(enabled:train,quiet:quiet,still:still,
                  sceneKey:sceneKey,localVideo:localVideo,onlineVideo:onlineVideo),
              width.isFinite,height.isFinite,width>=300,height>width,
              let aperture=TrainJourneyPolicy.coastalAperture(width:width,height:height),
              // Reserve the whole lower ticket, existing MusicKit bar,
              // margins and system insets before offering this portrait UI.
              height-(aperture.y+aperture.height)>=300,
              let safe=FocusPureControlIntent(session:session),safe.action == .pause else {return false}
        return safe.permits(current:session,at:now)
    }
}

/// A number-free presentation of an existing finite, running study leg.
enum FocusDestinationOnlyPolicy {
    static func eligible(session:FocusSession,at now:Date,glanceEligible:Bool,owner:Bool)->Bool {
        guard glanceEligible,owner,session.isRunning,session.isStudyPhase,session.mode != .stopwatch,
              let deadline=session.deadline,deadline>now else {return false}
        return now.timeIntervalSinceReferenceDate.isFinite
    }
}
/// A seat can be left only when one real single-stage study is already
/// paused. It does not create a break, pause, or resume the timer.
enum FocusSeatAwayPolicy {
    static func eligible(session:FocusSession,at now:Date,glanceEligible:Bool,owner:Bool)->Bool {
        guard glanceEligible,owner,session.activeRoute==nil,session.mode != .stopwatch,
              !session.isRunning,!session.finishedCountdown,session.isStudyPhase,
              session.elapsed.isFinite,session.elapsed>0,session.elapsed<session.duration,
              let safe=FocusPureControlIntent(session:session),safe.action == .resume else {return false}
        return safe.permits(current:session,at:now)
    }
}

/// Only one compact cabin presentation can belong to the cover.
enum FocusCabinReadoutChoice:Equatable {
    case clock
    case destination(FocusSession)
    case away(FocusSession)
}

/// An explicit temporary reading light on the built-in cabin surface only.
/// The ordinary rain mood, actual media aperture and audio policy are unchanged.
enum TrainReadingLampPolicy {
    static func eligible(train:Bool,quiet:Bool,sceneKey:String,localVideo:Bool,onlineVideo:Bool)->Bool {
        TrainJourneyPolicy.framesOfflineRain(enabled:train,quiet:quiet,sceneKey:sceneKey,
                                             localVideo:localVideo,onlineVideo:onlineVideo)
    }
    static func strength(dim:Double)->Double {
        let safe=dim.isFinite ? min(0.40,max(0,dim)):0.05
        return 0.34*(1-safe)
    }
}

/// An optional, window-local vector material. Coordinates are normalized to
/// the true aperture; no timer, randomness, image filter or external media.
enum TrainRainGlassPolicy {
    struct Mark:Equatable {
        let x:Double
        let y:Double
        let radius:Double
        let length:Double
        let drift:Double
        func drawingX(mirrored:Bool)->Double {mirrored ? 1-x:x}
        func drawingDrift(mirrored:Bool)->Double {mirrored ? -drift:drift}
    }
    static func eligible(train:Bool,quiet:Bool,sceneKey:String,localVideo:Bool,onlineVideo:Bool)->Bool {
        TrainJourneyPolicy.framesOfflineRain(enabled:train,quiet:quiet,sceneKey:sceneKey,
                                             localVideo:localVideo,onlineVideo:onlineVideo)
    }
    static let marks:[Mark] = {
        // Sparse irregular marks along BOTH sides, away from the clear
        // central window. Deterministic, not falling or filmed rain.
        let xs:[Double]=[0.121,0.186,0.145,0.204,0.111,0.178,0.132,0.195,0.155,0.108,0.188,0.137]
        let ys:[Double]=[0.155,0.174,0.202,0.229,0.251,0.277,0.296,0.318,0.343,0.365,0.389,0.414]
        return (0..<24).map {index in
            let i=index%12
            let right=index>=12
            let x=xs[i]
            let y=ys[right ? (i+5)%12:i]
            return Mark(x:right ? 1-x:x,y:y,radius:1.3+Double((index*7)%5)*0.22,
                        length:5+Double((index*3)%7),drift:Double(index%3-1)*0.65)
        }
    }()
}

enum TrainJourneyPolicy {
    struct Aperture:Equatable {
        let x:Double
        let y:Double
        let width:Double
        let height:Double
        let cornerRadius:Double
        let portrait:Bool
    }
    static func framesOfflineRain(enabled:Bool,quiet:Bool,sceneKey:String,localVideo:Bool,onlineVideo:Bool)->Bool {
        enabled && !quiet && sceneKey == "rain" && !localVideo && !onlineVideo
    }
    /// Explicit session-only framing of the existing night-ocean source.
    /// It cannot replace the original rain cabin or an external media choice.
    static func allowsCoastalWindow(enabled:Bool,quiet:Bool,still:Bool,sceneKey:String,
                                    localVideo:Bool,onlineVideo:Bool)->Bool {
        enabled && !quiet && !still && sceneKey=="ocean" && !localVideo && !onlineVideo
    }
    /// The existing standard and HD window-rain sources are both 16:9.
    /// Framing never changes the selected quality or enables video.
    static func allowsRainPane(enabled:Bool,quiet:Bool,still:Bool,sceneKey:String,
                               photos:Bool,videos:Bool,localVideo:Bool,onlineVideo:Bool)->Bool {
        enabled && !quiet && !still && sceneKey=="window" && photos && videos && !localVideo && !onlineVideo
    }
    /// The standard lawful photo/wave loop is 16:9. A panoramic opening
    /// remains 16:9 even on a tall device, rather than enlarging a landscape
    /// source into the tall rainforest opening.
    static func coastalAperture(width:Double,height:Double)->Aperture? {
        guard width.isFinite,height.isFinite,width>0,height>0 else {return nil}
        let portrait=width<=height
        let ratio=16.0/9.0
        let maxHeight=height*(portrait ? 0.40:0.76)
        let w=min(width*(portrait ? 0.86:0.84),maxHeight*ratio)
        let h=w/ratio
        guard w>0,h>0 else {return nil}
        return Aperture(x:(width-w)/2,y:(height-h)*(portrait ? 0.30:0.35),
                        width:w,height:h,cornerRadius:min(40,min(w,h)*0.10),portrait:portrait)
    }
    /// The existing bundled snow loop is genuinely portrait 1080x1920.
    /// This optional focus-only side pane never applies to imported/online
    /// media and never stretches a portrait source into a wide panorama.
    static func allowsSnowWindow(enabled:Bool,quiet:Bool,still:Bool,sceneKey:String,
                                 localVideo:Bool,onlineVideo:Bool)->Bool {
        enabled && !quiet && !still && sceneKey=="snow" && !localVideo && !onlineVideo
    }
    static func snowWindowAperture(width:Double,height:Double)->Aperture? {
        guard width.isFinite,height.isFinite,width>0,height>0 else {return nil}
        let portrait=width<=height,ratio=9.0/16.0
        let w=min(width*(portrait ? 0.78:0.58),height*(portrait ? 0.67:0.79)*ratio)
        let h=w/ratio
        guard w>0,h>0 else {return nil}
        return Aperture(x:(width-w)/2,y:(height-h)*(portrait ? 0.23:0.35),
                        width:w,height:h,cornerRadius:min(36,w*0.11),portrait:portrait)
    }
    /// The existing portrait-shaped snow aperture remains untouched.
    /// Reserve real safe-area side bands only when the normal landscape
    /// control/readout layout has room on both sides (never shrink the pane).
    struct SnowCabinSideBands:Equatable {
        let left:Double
        let right:Double
    }
    static func snowCabinSideBands(width:Double,height:Double,leading:Double,trailing:Double,
                                   top:Double,bottom:Double,horizontalPadding:Double)->SnowCabinSideBands? {
        guard [width,height,leading,trailing,top,bottom,horizontalPadding].allSatisfy({$0.isFinite && $0>=0}),
              width>height*1.15,width<=1200,height-top-bottom>=350,
              let opening=snowWindowAperture(width:width,height:height),!opening.portrait else {return nil}
        let gap=12.0
        let left=opening.x-leading-horizontalPadding-gap
        let right=width-trailing-horizontalPadding-opening.x-opening.width-gap
        guard left>=280,right>=280 else {return nil}
        return SnowCabinSideBands(left:left,right:right)
    }
    /// Only an explicitly selected, actually available user-owned local clip
    /// can enter this focus cabin. The official online player stays separate.
    static func framesLocalRain(enabled:Bool,quiet:Bool,sceneKey:String,localVideo:Bool,localFileExists:Bool,
                                onlineVideo:Bool,presentation:LocalMoviePresentation)->Bool {
        enabled && !quiet && sceneKey == "rain" && localVideo && localFileExists && !onlineVideo && presentation.wantsCabin
    }
    static func verticalRail(enabled:Bool,quiet:Bool,journeyStyle:Bool,hasProgress:Bool,largeAccessibility:Bool)->Bool {
        enabled && !quiet && journeyStyle && hasProgress && !largeAccessibility
    }
    static func aperture(width:Double,height:Double)->Aperture? {
        guard width.isFinite,height.isFinite,width>0,height>0 else {return nil}
        let portrait=width<=height
        // Retain native portrait photography and the real landscape movie
        // within their safe aspect-fill range. Extreme window widths get a
        // proportional cabin border rather than stretching rain pixels.
        let maxHeight=height*(portrait ? 0.74:0.78)
        let w=min(width*(portrait ? 0.86:0.84),maxHeight*(portrait ? 0.78:2.22))
        let h=min(maxHeight,w/(portrait ? 0.61:1.78))
        guard w>0,h>0 else {return nil}
        return Aperture(x:(width-w)/2,y:(height-h)*(portrait ? 0.32:0.35),
                        width:w,height:h,cornerRadius:min(46,min(w,h)*0.10),portrait:portrait)
    }
}

/// A quiet visual cue for an explicitly paused, actual single countdown.
/// No inference of real train motion or a newly scheduled stop.
enum TrainPauseReflectionPolicy {
    struct Region:Equatable {
        let x:Double
        let y:Double
        let width:Double
        let height:Double
    }
    static func canArm(session:FocusSession,at now:Date,owner:Bool)->Bool {
        guard owner,session.mode == .countdown,session.activeRoute==nil,session.isRunning,
              session.isStudyPhase,!session.finishedCountdown,
              let intent=FocusPureControlIntent(session:session),intent.action == .pause else {return false}
        return intent.permits(current:session,at:now)
    }
    static func visible(paused:FocusSession?,current:FocusSession,owner:Bool)->Bool {
        guard owner,let paused,paused==current,current.mode == .countdown,current.activeRoute==nil,
              !current.isRunning,current.isStudyPhase,!current.finishedCountdown,
              current.elapsed.isFinite,current.elapsed>0,current.elapsed<current.duration else {return false}
        return FocusPureControlIntent(session:current)?.action == .resume
    }
    /// Two symmetric static interior reflections entirely outside the
    /// actual aperture; mirroring the existing seat does not mirror media.
    static func regions(width:Double,height:Double)->[Region] {
        guard let opening=TrainJourneyPolicy.aperture(width:width,height:height) else {return []}
        let rim=max(5,min(22,min(width,height)*0.033))
        let x=opening.x-rim*0.70,y=opening.y+opening.height*0.16
        let w=rim*0.42,h=opening.height*0.18
        let right=width-x-w
        guard x>=0,right+w<=width,x+w<opening.x,right>opening.x+opening.width,
              y>=0,y+h<=height,w>0,h>0 else {return []}
        return [Region(x:x,y:y,width:w,height:h),Region(x:right,y:y,width:w,height:h)]
    }
}

/// The bedroom is an explicit sleep-only presentation of the existing snow
/// recording. The proportion is deliberately horizontal even in a tall room;
/// it preserves the original landscape footage instead of filling a tall crop.
enum SnowBedroomPolicy {
    enum Composition:Equatable {case original,windowAbove,windowBeside}
    /// Full-screen normal type only. Wide iPad/AX and expanded utilities
    /// retain the existing flexible readout rather than forcing small text.
    static func composition(width:Double,height:Double,accessibility:Bool,enabled:Bool)->Composition {
        guard enabled,!accessibility,width.isFinite,height.isFinite,width>0,height>0 else {return .original}
        if width/height<=0.60 {return .windowAbove}
        if width>height*1.15 && height<510 {return .windowBeside}
        return .original
    }
    /// A lower bedroom details area is only offered with room for
    /// the existing full-size clock, original controls and a usable
    /// scroll viewport. The actual SwiftUI candidate is also measured.
    // 160 is the existing smallest windowline clock diameter that
    // retains both the status and absolute cutoff lines. Only the
    // expanded, otherwise eligible composition may use this size.
    static let detailsClockDiameter=160.0
    static let detailsMinimumScrollHeight=96.0
    static func canKeepDetailsBelowWindow(width:Double,lower:Double,diameter:Double)->Bool {
        guard [width,lower,diameter].allSatisfy({$0.isFinite && $0>0}),
              width>=320,diameter==detailsClockDiameter else {return false}
        // Existing minimum 60pt primary + spacing + 44pt action row,
        // two 6pt gaps and one independently scrolling details viewport.
        return lower>=diameter+112+12+detailsMinimumScrollHeight
    }
    struct Aperture:Equatable {
        let x:Double
        let y:Double
        let width:Double
        let height:Double
        let cornerRadius:Double
    }
    /// Within the real perspective sill, entirely below the original
    /// rounded exterior aperture. The same viewport and composition drive
    /// both the bedroom Canvas and its existing dimmer's local reflection.
    struct SillRegion:Equatable {
        let x:Double
        let y:Double
        let width:Double
        let height:Double
    }
    static func sillRegion(width:Double,height:Double,composition:Composition)->SillRegion? {
        guard let opening=aperture(width:width,height:height,composition:composition) else {return nil}
        let depth=min(14,max(5,opening.width*0.023))
        let region=SillRegion(x:opening.x+opening.width*0.08,y:opening.y+opening.height+depth*1.02,
                              width:opening.width*0.84,height:depth*0.68)
        guard region.x>=0,region.y>opening.y+opening.height,region.width>0,region.height>0,
              region.x+region.width<=width,region.y+region.height<=height else {return nil}
        return region
    }
    static func enabled(sceneKey:String,sleep:Bool,selected:Bool,quiet:Bool)->Bool {
        sleep && sceneKey=="snow" && selected && !quiet
    }
    static func aperture(width:Double,height:Double,composition:Composition = .original)->Aperture? {
        guard width.isFinite,height.isFinite,width>0,height>0 else {return nil}
        if composition == .windowAbove {
            let w=min(width*0.84,height*0.33*1.28)
            let h=w/1.28
            return Aperture(x:(width-w)/2,y:height*0.14,width:w,height:h,cornerRadius:min(9,h*0.025))
        }
        if composition == .windowBeside {
            let w=min(width*0.46,height*0.70*1.62)
            let h=w/1.62
            return Aperture(x:width*0.25-w/2,y:(height-h)/2,width:w,height:h,cornerRadius:min(9,h*0.025))
        }
        let portrait=width<=height
        let w=min(width*(portrait ? 0.84:0.80),height*(portrait ? 0.58:0.76)*1.62)
        let h=w/1.62
        guard w>0,h>0 else {return nil}
        return Aperture(x:(width-w)/2,y:(height-h)*(portrait ? 0.29:0.39),
                        width:w,height:h,cornerRadius:min(9,h*0.025))
    }
}

/// Source-shaped night sleeper, using the two already licensed independent
/// portrait/landscape rain sources. No extra time, audio or scene state.
enum SleepNightSleeperPolicy {
    struct Layout:Equatable {
        let composition:SnowBedroomPolicy.Composition
        let opening:SnowBedroomPolicy.Aperture
    }
    static func layout(width:Double,height:Double,top:Double,bottom:Double,
                       leading:Double,trailing:Double)->Layout? {
        guard [width,height,top,bottom,leading,trailing].allSatisfy({$0.isFinite}),
              width>0,height>0,top>=0,bottom>=0,leading>=0,trailing>=0,
              top+bottom<height,leading+trailing<width else {return nil}
        if width/height<=0.60,width>=390,width<=500,height>=820 {
            let y=max(height*0.14,top+72)
            let h=min(height*0.32,height-y-bottom-370)
            let w=h*9/16
            guard h>=290,w>=160,w<=width-leading-trailing-40 else {return nil}
            return Layout(composition:.windowAbove,opening:.init(x:(width-w)/2,y:y,width:w,height:h,cornerRadius:12))
        }
        if width>height*1.15,width>=800,height>=390,height<510 {
            let x=max(width*0.045,leading+12)
            let w=min(width*0.43,height*0.64*16/9,width-x-trailing-365)
            let h=w*9/16
            let y=(height-h)/2
            guard w>=320,h>=180,y>=top+6,y+h<=height-bottom-6 else {return nil}
            return Layout(composition:.windowBeside,opening:.init(x:x,y:y,width:w,height:h,cornerRadius:12))
        }
        return nil
    }
}

/// A bounded, temporary material inside the actual bedroom aperture.
enum SnowHalfCurtainPolicy {
    static let sideFraction:Double=0.18
    static func eligible(sceneKey:String,bedroom:Bool,quiet:Bool,normal:Bool,owner:Bool)->Bool {
        SnowBedroomPolicy.enabled(sceneKey:sceneKey,sleep:true,selected:bedroom,quiet:quiet) && normal && owner
    }
}

/// Only scenes with true native high-resolution assets use the enhanced path.
enum HDScenePolicy {
    static func video(sceneKey:String,enabled:Bool)->Bool {
        enabled && (sceneKey == "window" || sceneKey == "creek")
    }
    static func photo(sceneKey:String,enabled:Bool,rainVideo:Bool)->Bool {
        enabled && (video(sceneKey:sceneKey,enabled:enabled) || (sceneKey == "rain" && !rainVideo))
    }
}


/// Decode photographic backplates near the displaying device's pixel size.
/// No upscaling: the image decoder caps the maximum dimension; the lower
/// battery/economy ceiling reduces memory without changing source files.
enum PhotoDecodePolicy {
    static func maxPixel(width:Double,height:Double,scale:Double,efficient:Bool)->Int {
        guard width.isFinite,height.isFinite,scale.isFinite,width>0,height>0,scale>0 else {return 1200}
        let requested=min(4096,max(1024,max(width,height)*max(1,scale)*1.08))
        return Int(min(efficient ? 2200:4096,requested).rounded(.up))
    }

    /// Round only upward in 128-pixel bands: continuous split-view resizing
    /// reuses the same decoded bitmap within a band without reducing detail.
    /// Respect the original memory ceilings even at a nonaligned upper bound.
    static func cacheMaxPixel(width:Double,height:Double,scale:Double,efficient:Bool)->Int {
        let pixels=maxPixel(width:width,height:height,scale:scale,efficient:efficient)
        return min(efficient ? 2200:4096,((pixels+127)/128)*128)
    }
}

/// Three explicit presentation choices, using the two existing preferences.
/// Quiet remembers which visible choice it covered. Automatic sleep quiet
/// is separately owned by the real night-window policy and never edited here.
enum WindowSceneChoice: String, CaseIterable, Identifiable {
    case dynamic, still, quiet
    var id: Self { self }
    var title: String {
        switch self {
        case .dynamic: "动态"
        case .still: "静景"
        case .quiet: "静听"
        }
    }
    var symbol: String {
        switch self {
        case .dynamic: "play.rectangle"
        case .still: "photo"
        case .quiet: "headphones"
        }
    }
    var detail: String {
        switch self {
        case .dynamic: "使用已选择的动态背景"
        case .still: "只保留当前场景照片"
        case .quiet: "纯黑、只保留声音与计时"
        }
    }
}

struct WindowScenePreference: Equatable {
    var quiet: Bool
    var still: Bool
    var choice: WindowSceneChoice {
        if quiet {return .quiet}
        return still ? .still : .dynamic
    }
    func selecting(_ selected: WindowSceneChoice) -> Self {
        switch selected {
        case .dynamic: return Self(quiet:false,still:false)
        case .still: return Self(quiet:false,still:true)
        case .quiet: return Self(quiet:true,still:still)
        }
    }
}

/// A read-only description of the selected visual and definite policy limits,
/// never a claim that AV/Web has loaded a frame. No path or URL enters this model.
struct WindowSourcePresentation:Equatable {
    enum Kind:Equatable {case quiet,stillPhoto,stillLocal,bundledAdaptive,bundledFilm,photo,native,local,online}
    enum Unavailable:Equatable {case none,local,online}
    let kind:Kind
    let unavailable:Unavailable
    let videoSuppressed:Bool
    var animatedPhoto:Bool = false
    static func resolve(sceneKey:String,quiet:Bool,still:Bool,localSelected:Bool,localAvailable:Bool,
                        onlineSelected:Bool,onlineAvailable:Bool,photos:Bool,bundledRain:Bool,
                        liveVideos:Bool,snowBedroom:Bool,nativeVideoAllowed:Bool)->Self {
        if quiet {return Self(kind:.quiet,unavailable:.none,videoSuppressed:false)}
        let rain=sceneKey=="rain"
        let local=rain && localSelected && !onlineSelected && localAvailable
        let online=rain && onlineSelected && onlineAvailable
        let missing:Unavailable = rain && onlineSelected && !onlineAvailable ? .online:
            rain && localSelected && !onlineSelected && !localAvailable ? .local:.none
        if still {
            return Self(kind:local ? .stillLocal:.stillPhoto,unavailable:missing,videoSuppressed:false)
        }
        if online {return Self(kind:.online,unavailable:.none,videoSuppressed:false)}
        let kind:Kind
        if local {kind = .local}
        else if rain && photos && bundledRain && !onlineSelected {kind = .bundledAdaptive}
        else if sceneKey=="snow" && snowBedroom || (!rain && photos && liveVideos) {kind = .bundledFilm}
        else if photos {kind = .photo}
        else {kind = .native}
        let requestsVideo=kind == .local || kind == .bundledAdaptive || kind == .bundledFilm
        let animatedPhoto=kind == .bundledAdaptive || (kind == .bundledFilm && (sceneKey=="snow" || sceneKey=="ocean"))
        return Self(kind:kind,unavailable:missing,videoSuppressed:requestsVideo && !nativeVideoAllowed,animatedPhoto:animatedPhoto)
    }
    var title:String {
        let name:String
        switch kind {
        case .quiet:name="静听 · 不渲染窗景"
        case .stillPhoto:name="静景 · 内置照片"
        case .stillLocal:name="静景 · 本地影片单帧（不可用时内置照片）"
        case .bundledAdaptive:name="已选 · 自适应离线雨林（摄影＋动态雨雾）"
        case .bundledFilm:name=animatedPhoto ? "已选 · 内置摄影动画循环（离线）":"已选 · 内置实拍循环（离线）"
        case .photo:name="已选 · 内置摄影底图（离线）"
        case .native:name="已选 · 原生绘制（离线）"
        case .local:name="已选 · 本地影片"
        case .online:name="已选 · B 站官方播放器（联网）"
        }
        let missing:String
        switch unavailable {
        case .none:missing=""
        case .local:missing=" · 本地选择不可用"
        case .online:missing=" · 联网选择不可用"
        }
        return name+missing+(videoSuppressed ? " · 视频暂不启用":"")
    }
}

/// Thermal and energy pressure are runtime conditions, never persisted
/// as a change to the user's chosen scene or video quality.
enum BackgroundRenderBudget {
    enum SceneMode: Equatable { case hidden, still, dynamic }
    /// User still-scene choice never overrides quiet, actual visibility or the
    /// existing runtime motion/energy policy. It selects a distinct photo-only tree.
    static func sceneMode(quiet: Bool, still: Bool, visible: Bool = true) -> SceneMode {
        if quiet || !visible { return .hidden }
        return still ? .still : .dynamic
    }
    /// An explicit quiet window removes all scene layers, not just video.
    /// Visibility is an additional gate for online players on covered screens.
    static func sceneLayersAllowed(quiet:Bool,visible:Bool = true)->Bool {
        visible && !quiet
    }
    /// Imported videos may have transparency. Retain their poster even after
    /// the first frame, but release it for opaque bundled encoded loops.
    static func videoPosterRequired(bundledOpaque:Bool,frameFullyPresented:Bool)->Bool {
        !bundledOpaque || !frameFullyPresented
    }
    static func videoAllowed(active:Bool,reduceMotion:Bool,economy:Bool,lowPower:Bool,thermalPressure:Bool)->Bool {
        active && !reduceMotion && !economy && !lowPower && !thermalPressure
    }
    /// A choice label is never evidence that a native layer has presented its
    /// first frame. Only a definite prohibition from the existing decoder
    /// policy adds a notice. Photos, weather and a user-controlled Web player
    /// have different semantics and are deliberately not inferred here.
    static func nativeVideoSelectionTitle(_ title:String,requestsNativeVideo:Bool,active:Bool,
                                          reduceMotion:Bool,economy:Bool,lowPower:Bool,thermalPressure:Bool)->String {
        let selected="已选 · "+title
        guard requestsNativeVideo,!videoAllowed(active:active,reduceMotion:reduceMotion,economy:economy,
                                                lowPower:lowPower,thermalPressure:thermalPressure) else {return selected}
        return selected+" · 视频暂不启用"
    }
    static func weatherAnimated(active:Bool,reduceMotion:Bool,criticalThermal:Bool)->Bool {
        active && !reduceMotion && !criticalThermal
    }
    /// Serious as well as critical pressure makes procedural fallback static.
    static func nativeWeatherAnimated(active:Bool,reduceMotion:Bool,thermalPressure:Bool)->Bool {
        weatherAnimated(active:active,reduceMotion:reduceMotion,criticalThermal:thermalPressure)
    }
}


/// The UI draws from absolute time; only state transitions need a scheduler.
/// Recheck periodically for wall-clock adjustment, otherwise wake near the
/// deadline. A stopwatch has no scheduled transition at all.
enum DeadlineWakePolicy {
    static func focusDelay(deadline: Date?, now: Date) -> TimeInterval? {
        guard let deadline else { return nil }
        return max(0.01, min(60, deadline.timeIntervalSince(now)))
    }

    static func sleepDelay(deadline: Date?, now: Date, fadeSeconds: Int) -> TimeInterval? {
        guard let deadline else { return nil }
        let remaining = deadline.timeIntervalSince(now)
        guard remaining > 0 else { return 0.01 }
        let fade = Double(max(0, fadeSeconds))
        if remaining > fade { return max(0.01, min(30, remaining - fade)) }
        return max(0.01, min(1, remaining))
    }
}
