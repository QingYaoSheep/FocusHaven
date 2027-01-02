import Foundation

/// Visual-only optional breathing cue. No schedule, deadline, timer, health
/// measurement or playback input. The existing animation Timeline supplies
/// its reference time; this pure projection is not a second clock.
enum SleepBreathingCuePolicy {
    enum Phase:Equatable {
        case inhale,exhale
        var title:String {self == .inhale ? "缓缓吸气":"缓缓呼气"}
    }
    struct Sample:Equatable {
        let phase:Phase
        let expansion:Double
    }
    static let framesPerSecond:Double=15
    static let minimumDiameter:Double=200
    static func permitsAnimation(enabled:Bool,elaborate:Bool,visible:Bool,foreground:Bool,
                                 quiet:Bool,pure:Bool,accessibility:Bool,thermalPressure:Bool,
                                 diameter:Double)->Bool {
        enabled && elaborate && visible && foreground && !quiet && !pure && !accessibility &&
            !thermalPressure && diameter.isFinite && diameter>=minimumDiameter
    }
    static func sample(referenceSeconds:Double)->Sample? {
        guard referenceSeconds.isFinite else {return nil}
        let remainder=referenceSeconds.truncatingRemainder(dividingBy:10)
        let position=remainder<0 ? remainder+10:remainder
        let inhale=position<4
        let linear=inhale ? position/4:1-(position-4)/6
        let clamped=min(1,max(0,linear))
        let smooth=clamped*clamped*(3-2*clamped)
        return Sample(phase:inhale ? .inhale:.exhale,expansion:smooth)
    }
}

/// Independent of the focus timer. Absolute deadline prevents drift on suspension.
struct SleepTimerState: Equatable {
    private(set) var deadline: Date?
    private(set) var duration:TimeInterval=0
    var isActive: Bool { deadline != nil }

    mutating func start(minutes: Int, at now: Date = .now) {
        duration=Double(SleepRoutine.clampedMinutes(minutes)*60)
        deadline=now.addingTimeInterval(duration)
    }
    /// Start only a valid, explicitly chosen absolute cutoff. The existing
    /// deadline remains the sole authority, even across midnight or DST.
    @discardableResult mutating func start(until cutoff:Date,at now:Date)->Bool {
        let interval=cutoff.timeIntervalSince(now)
        guard !isActive,interval.isFinite,(60...10800).contains(interval) else {return false}
        duration=interval
        deadline=cutoff
        return true
    }
    mutating func cancel() { deadline=nil;duration=0 }
    func remainingFraction(at now:Date = .now)->Double {
        guard isActive,duration>0 else {return 0}
        return min(1,max(0,remaining(at:now)/duration))
    }
    func remaining(at now: Date = .now) -> TimeInterval {
        guard let deadline else { return 0 }
        return max(0, deadline.timeIntervalSince(now))
    }
    /// The original deadline identifies a natural completion even if the app
    /// observes it late after an audio interruption or background suspension.
    func completionDeadline(at now: Date = .now) -> Date? {
        guard let deadline, now >= deadline else { return nil }
        return deadline
    }
    func isExpired(at now: Date = .now) -> Bool {
        completionDeadline(at: now) != nil
    }
    /// Preserve the original deadline during a potentially slow player setup,
    /// even if tickSleep has since cleared the expired timer.
    static func permitsAutomaticPlayback(deadline: Date?, at now: Date = .now) -> Bool {
        deadline.map { now < $0 } ?? true
    }
    /// Ease to silence over the selected final interval; zero means stop at deadline.
    func gain(at now: Date = .now, fadeSeconds: TimeInterval = 30) -> Double {
        guard isActive else { return 1 }
        if isExpired(at: now) { return 0 }
        guard fadeSeconds.isFinite, fadeSeconds > 0 else { return 1 }
        let x = min(1, max(0, remaining(at: now) / max(1, fadeSeconds)))
        return x * x * (3 - 2 * x)
    }
}


/// Read-only beginning of the original timed night, never a second Date
/// authority or a separate schedule. Invalid/backward time has no entry.
enum SleepGentleOnsetPolicy {
    static let seconds:TimeInterval=8
    private static func departure(_ timer:SleepTimerState)->Date? {
        guard let deadline=timer.deadline,deadline.timeIntervalSinceReferenceDate.isFinite,
              timer.duration.isFinite,(60...10800).contains(timer.duration) else {return nil}
        return deadline.addingTimeInterval(-timer.duration)
    }
    static func remaining(timer:SleepTimerState,now:Date)->TimeInterval? {
        guard now.timeIntervalSinceReferenceDate.isFinite,let start=departure(timer),
              now>=start,!timer.isExpired(at:now) else {return nil}
        let remaining=seconds-now.timeIntervalSince(start)
        return remaining>0 ? remaining:nil
    }
    static func gain(timer:SleepTimerState,at now:Date)->Double {
        guard let start=departure(timer),now.timeIntervalSinceReferenceDate.isFinite else {return 1}
        let x=min(1,max(0,now.timeIntervalSince(start)/seconds))
        return x*x*(3-2*x)
    }
    static func wakeDelay(timer:SleepTimerState,now:Date)->TimeInterval? {
        remaining(timer:timer,now:now).map {max(0.01,min(1,$0))}
    }
}

/// AVAudioPlayer ramps *towards* a target over a duration. During the
/// existing final fade, use the absolute envelope at the end of that actual
/// ramp, not the envelope's previously sampled value. This describes only
/// a gain command; it does not schedule playback or create another timer.
struct SleepGainRampPlan:Equatable {
    let targetGain:Double
    let duration:TimeInterval

    static func resolve(timer:SleepTimerState,now:Date,fadeSeconds:TimeInterval,
                        requestedDuration:TimeInterval,scheduledTick:Bool=false,gentleOnset:Bool=false)->Self {
        let requested=requestedDuration.isFinite ? max(0,requestedDuration):0
        guard let deadline=timer.deadline else {return Self(targetGain:1,duration:requested)}
        guard now.timeIntervalSinceReferenceDate.isFinite,deadline.timeIntervalSinceReferenceDate.isFinite else {
            return Self(targetGain:0,duration:0)
        }
        let remaining=deadline.timeIntervalSince(now)
        guard remaining.isFinite,remaining>0 else {return Self(targetGain:0,duration:0)}
        if gentleOnset,let entry=SleepGentleOnsetPolicy.remaining(timer:timer,now:now) {
            let ramp=min(remaining,min(entry,scheduledTick ? 1:requested))
            let end=ramp>=remaining ? deadline:now.addingTimeInterval(ramp)
            return Self(targetGain:min(SleepGentleOnsetPolicy.gain(timer:timer,at:end),
                                       timer.gain(at:end,fadeSeconds:fadeSeconds)),duration:ramp)
        }
        // No early fade and no fade-to-zero for the explicit zero-second
        // option. The original worker still stops precisely at the cutoff.
        guard fadeSeconds.isFinite,fadeSeconds>0,remaining<=max(1,fadeSeconds) else {
            return Self(targetGain:1,duration:requested)
        }
        // The existing fade worker requests its next update within one
        // second. A manual mix/volume/crossfade retains its own duration.
        let ramp=min(remaining,scheduledTick ? 1:requested)
        let end=ramp>=remaining ? deadline:now.addingTimeInterval(ramp)
        return Self(targetGain:timer.gain(at:end,fadeSeconds:fadeSeconds),duration:ramp)
    }
}

/// An ephemeral full-screen readout preference, not a timer or an audio
/// command. The real completion curtain always takes visual priority.
enum SleepClosedEyesPolicy {
    static func canEnter(timer:SleepTimerState,at now:Date,hasStopAction:Bool)->Bool {
        guard hasStopAction,timer.isActive,now.timeIntervalSinceReferenceDate.isFinite,
              let deadline=timer.deadline,deadline.timeIntervalSinceReferenceDate.isFinite else {return false}
        return now<deadline
    }
    static func showsReadout(closedEyes:Bool,curtainVisible:Bool)->Bool {
        !closedEyes && !curtainVisible
    }
}

/// Ephemeral visual choice for this one presented night. The natural
/// completion curtain retains precedence; neither this policy nor its
/// restoration creates a timer, sound request, or a persistent preference.
enum SleepLightsOutPolicy {
    static func canEnter(timer:SleepTimerState,at now:Date,hasStopAction:Bool,
                         ownerActive:Bool,blocked:Bool)->Bool {
        ownerActive && !blocked && SleepClosedEyesPolicy.canEnter(timer:timer,at:now,hasStopAction:hasStopAction)
    }
    static func showsScene(lightsOut:Bool,curtainVisible:Bool)->Bool {!lightsOut && !curtainVisible}
    static func showsReadout(lightsOut:Bool,closedEyes:Bool,curtainVisible:Bool)->Bool {
        !lightsOut && SleepClosedEyesPolicy.showsReadout(closedEyes:closedEyes,curtainVisible:curtainVisible)
    }
}

/// Static appointment from the one actual sleep deadline. This is not
/// a readout of remaining seconds or evidence of an observed stop event.
struct SleepBlackoutAppointment:Equatable {
    let deadline:Date
    let revision:UInt64

    init?(timer:SleepTimerState,revision:UInt64,at now:Date,lightsOut:Bool,closedEyes:Bool,
          curtainVisible:Bool,ownerActive:Bool,playing:Bool,hasScheduledStop:Bool) {
        guard lightsOut,!closedEyes,!curtainVisible,ownerActive,playing,hasScheduledStop,
              now.timeIntervalSinceReferenceDate.isFinite,
              timer.duration.isFinite,timer.duration>0,
              let deadline=timer.deadline,deadline.timeIntervalSinceReferenceDate.isFinite,
              now<deadline else {return nil}
        self.deadline=deadline;self.revision=revision
    }
}

/// Explicitly schedule only an existing steady audible request, from its
/// current ordinary untimed window. No immediate fade or automatic black
/// state may contradict the "留在窗边" promise.
enum SleepUntimedAppointmentPolicy {
    static func permits(timer:SleepTimerState,minutes:Int,fadeSeconds:Int,quietLead:Int,playing:Bool,
                        awaitingResume:Bool,positiveMaster:Bool,stable:Bool,ownerActive:Bool,blocked:Bool)->Bool {
        timer.deadline==nil && !timer.isActive && (1...180).contains(minutes) &&
            fadeSeconds>=0 && quietLead>=0 && minutes*60>fadeSeconds && minutes>quietLead &&
            playing && !awaitingResume && positiveMaster && stable && ownerActive && !blocked
    }
}

/// A locally selected, untimed place to sit. There is no second timer.
/// A later real schedule immediately returns ownership to the original night.
enum SleepUntimedRestPolicy {
    static func mayDisplay(timer:SleepTimerState,blocked:Bool)->Bool {
        !timer.isActive && !blocked
    }
    static func mayEnter(timer:SleepTimerState,awaitingResume:Bool,ownerActive:Bool,blocked:Bool)->Bool {
        ownerActive && !awaitingResume && mayDisplay(timer:timer,blocked:blocked)
    }
    /// Black is a temporary appearance within this existing no-cutoff
    /// presentation, not a timer or a second stored quiet preference.
    static func mayDarken(timer:SleepTimerState,awaitingResume:Bool,ownerActive:Bool,
                          sitting:Bool,completed:Bool)->Bool {
        sitting && !completed && mayEnter(timer:timer,awaitingResume:awaitingResume,
                                            ownerActive:ownerActive,blocked:false)
    }
}

/// The pure night toolbar offers one stop, never a hidden audio start.
struct SleepPureStopIntent: Equatable {
    private let revision:UInt64
    private let original:SleepTimerState
    var includesSchedule:Bool {original.isActive}

    init?(revision:UInt64,timer:SleepTimerState,hasPlaybackRequest:Bool) {
        guard timer.isActive || hasPlaybackRequest else {return nil}
        self.revision=revision
        self.original=timer
    }
    func permits(currentRevision:UInt64,timer:SleepTimerState,hasPlaybackRequest:Bool,at now:Date)->Bool {
        revision == currentRevision && original == timer &&
            (timer.isActive || hasPlaybackRequest) && now.timeIntervalSinceReferenceDate.isFinite &&
            !timer.isExpired(at:now)
    }
}

/// The displayed environment control is an explicit action, not a toggle
/// evaluated again after the real deadline is reconciled. A stale action
/// cannot start a new sound, stop a newer request or erase natural completion.
struct AmbientPlaybackControlIntent: Equatable {
    enum Action: Equatable {
        case start, stop, cancelResume

        var label: String {
            switch self {
            case .start: return "播放环境音"
            case .stop: return "关闭环境音"
            case .cancelResume: return "取消环境音自动恢复"
            }
        }
    }

    let action: Action
    private let revision: UInt64
    private let original: SleepTimerState
    var includesSchedule:Bool {original.isActive}

    init(revision: UInt64, timer: SleepTimerState, playing: Bool, awaitingResume: Bool) {
        self.revision = revision
        original = timer
        if awaitingResume { action = .cancelResume }
        else if playing || timer.isActive { action = .stop }
        else { action = .start }
    }

    func permits(currentRevision: UInt64, timer: SleepTimerState,
                 playing: Bool, awaitingResume: Bool, at now: Date) -> Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite, !timer.isExpired(at: now) else { return false }
        return self == Self(revision: currentRevision, timer: timer, playing: playing, awaitingResume: awaitingResume)
    }
}

/// The existing night controls describe whether they attach a cutoff to
/// current sound, cancel a waiting request, or finish a real schedule.
/// This is a read-only presentation of the same captured playback command.
struct SleepControlPresentation:Equatable {
    let intent:AmbientPlaybackControlIntent
    let completed:Bool

    var primaryTitle:String {
        if intent.includesSchedule {return "立即结束助眠"}
        switch intent.action {
        case .start:return completed ? "开始下一次":"开始助眠"
        case .stop:return "为当前声音定时"
        case .cancelResume:return "为待恢复声音定时"
        }
    }
    var primaryHint:String {
        if intent.includesSchedule {
            return "同时停止静屿环境音、取消等待恢复与本次定时，不影响 Apple Music 或专注计时"
        }
        switch intent.action {
        case .start:return "明确开始新的助眠定时"
        case .stop:return "为正在播放的声音添加截止，不重新开始播放"
        case .cancelResume:return "仅为原等待恢复意图添加截止，不主动恢复播放"
        }
    }
    var stopTitle:String {
        if intent.includesSchedule {
            return intent.action == .cancelResume ? "结束定时与等待恢复":"停止环境音与定时"
        }
        return intent.action == .cancelResume ? "取消环境音自动恢复":"立即停止环境音"
    }
    var shortStopTitle:String {intent.action == .cancelResume ? "取消恢复":"停声"}
    var timedStartTitle:String {intent.action == .start ? "开始助眠":"设置停声定时"}
}

/// Change only the existing preparation duration. A stale picker cannot
/// edit the preparation after another request or a real cutoff has begun.
struct SleepPreparedDurationChoice:Equatable {
    let revision:UInt64
    let minutes:Int
    func resolvedMinutes(currentRevision:UInt64,timer:SleepTimerState)->Int? {
        guard revision==currentRevision,!timer.isActive,(1...180).contains(minutes) else {return nil}
        return minutes
    }
}

/// Ordinary next-duration control captures the displayed default as well
/// as the existing real schedule revision. Other explicit one-off or
/// absolute-time actions do not refer to this preference.
struct SleepDisplayedPreparation:Equatable {
    let revision:UInt64
    let minutes:Int
    func permits(currentRevision:UInt64,currentMinutes:Int,timer:SleepTimerState)->Bool {
        !timer.isActive && revision==currentRevision && (1...180).contains(minutes) && minutes==currentMinutes
    }
    func relativeDraft(currentRevision:UInt64,currentMinutes:Int,timer:SleepTimerState)->SleepRelativeStartDraft? {
        guard permits(currentRevision:currentRevision,currentMinutes:currentMinutes,timer:timer) else {return nil}
        return SleepRelativeStartDraft(revision:revision,minutes:minutes)
    }
}

/// A relative start is an explicit action tied to the schedule revision
/// shown on the original button/menu or editor; it cannot replace a timer.
struct SleepRelativeStartDraft: Equatable {
    let revision: UInt64
    let minutes: Int
    func resolvedDeadline(currentRevision: UInt64, timer: SleepTimerState, now: Date) -> Date? {
        guard revision == currentRevision, !timer.isActive, (1...180).contains(minutes),
              now.timeIntervalSinceReferenceDate.isFinite else {return nil}
        let cutoff=now.addingTimeInterval(Double(minutes*60))
        return cutoff.timeIntervalSinceReferenceDate.isFinite ? cutoff:nil
    }
}

/// A conditional example in the preparation area, never an actual deadline.
/// No polling, no persistent new date and no effect on the eventual start.
struct SleepRelativePreparation: Equatable {
    let minutes: Int
    let reference: Date
    let exampleStop: Date
    init?(minutes: Int, reference: Date) {
        guard reference.timeIntervalSinceReferenceDate.isFinite else {return nil}
        let value=SleepRoutine.clampedMinutes(minutes)
        let stop=reference.addingTimeInterval(Double(value*60))
        guard stop.timeIntervalSinceReferenceDate.isFinite else {return nil}
        self.minutes=value
        self.reference=reference
        self.exampleStop=stop
    }
    func label(calendar: Calendar = .current) -> String {
        let formatter=DateFormatter()
        formatter.locale=Locale(identifier:"zh_Hans_CN")
        formatter.calendar=calendar
        formatter.timeZone=calendar.timeZone
        formatter.dateFormat="M月d日 HH:mm"
        let from=formatter.string(from:reference)
        if calendar.isDate(reference,inSameDayAs:exampleStop) {formatter.dateFormat="HH:mm"}
        let to=formatter.string(from:exampleStop)
        return "若 \(from) 开始，约 \(to) 停声"
    }
}

/// One nonpersistent editor draft; selecting a time never starts or replaces
/// audio. A revision ties it to the actual schedule lifecycle at opening.
struct SleepExactCutoffDraft:Equatable {
    let revision:UInt64
    var selected:Date

    static func suggested(at now:Date,calendar:Calendar = .current)->Date {
        let later=now.addingTimeInterval(30*60)
        return calendar.dateInterval(of:.minute,for:later)?.start ?? later
    }
    func resolvedDeadline(currentRevision:UInt64,timer:SleepTimerState,now:Date,
                          calendar:Calendar = .current)->Date? {
        guard revision == currentRevision,!timer.isActive,selected.timeIntervalSinceReferenceDate.isFinite,
              now.timeIntervalSinceReferenceDate.isFinite,
              let minuteInterval=calendar.dateInterval(of:.minute,for:selected),
              minuteInterval.contains(selected) else {return nil}
        let minute=minuteInterval.start
        // A DatePicker supplies a concrete date, not a recurring local-hour
        // rule. Never silently move a passed selection to tomorrow.
        let interval=minute.timeIntervalSince(now)
        guard interval.isFinite,(60...10800).contains(interval) else {return nil}
        return minute
    }
}

/// Cancel a particular running sleep schedule without making a playback
/// request. An already-due deadline wins; an old button cannot cancel a new one.
/// A conservative, one-time adjustment before any current automatic
/// wind-down boundary. This is a value snapshot of existing choices, not
/// another timer or a history of previously shown dimming.
struct SleepCutoffAdjustmentSettings:Equatable {
    let fadeSeconds:Int
    let dimEnabled:Bool
    let dimLead:Int
    let baseDim:Double
    let finalDim:Double
    let quietLead:Int
    let manualQuiet:Bool
    let automaticQuiet:Bool
    let restoredAutomaticQuiet:Bool

    var stableLead:TimeInterval {
        let fade=Double(SleepRoutine.normalizedFade(fadeSeconds))
        let dim=SleepWindDownPolicy.hasEffectiveDimming(base:baseDim,final:finalDim,enabled:dimEnabled)
            ? SleepWindDownPolicy.fadeDuration(dimLead):0
        let quiet=Double(SleepNightWindowState.normalizedLead(quietLead)*60)
        return max(fade,max(dim,quiet))
    }
    var permitsAdjustment:Bool {
        baseDim.isFinite && finalDim.isFinite && !manualQuiet && !automaticQuiet && !restoredAutomaticQuiet
    }
}

/// A visual-only preview can neither cross the current natural cutoff nor
/// claim ownership once any real wind-down boundary has already begun.
enum SleepActiveGalleryPolicy {
    static func permits(timer:SleepTimerState,settings:SleepCutoffAdjustmentSettings,at now:Date)->Bool {
        guard settings.permitsAdjustment,now.timeIntervalSinceReferenceDate.isFinite,
              let deadline=timer.deadline,timer.duration.isFinite,(60...10800).contains(timer.duration),
              deadline.addingTimeInterval(-timer.duration)<=now else {return false}
        return deadline.timeIntervalSince(now)>settings.stableLead
    }
}

/// A visible timed-sitting offer is valid only before any real wind-down
/// boundary. This does not authorize a new player or timer.
enum SleepTimedSittingPolicy {
    static func permits(timer:SleepTimerState,settings:SleepCutoffAdjustmentSettings,
                        control:AmbientPlaybackControlIntent,revision:UInt64,steady:Bool,at now:Date)->Bool {
        steady && control.action == .stop && control.includesSchedule &&
            control.permits(currentRevision:revision,timer:timer,playing:true,awaitingResume:false,at:now) &&
            SleepActiveGalleryPolicy.permits(timer:timer,settings:settings,at:now)
    }
}

/// User-visible delta from the existing absolute stop, not from the tap
/// time. Reconstruct the single deadline and total duration from the same
/// original departure so the progress fraction is not reset.
struct SleepCutoffAdjustmentDraft:Equatable {
    static let deltas=[-5,5,10]
    let original:SleepTimerState
    let revision:UInt64
    let settings:SleepCutoffAdjustmentSettings
    let delta:Int
    let target:Date

    init?(timer:SleepTimerState,revision:UInt64,settings:SleepCutoffAdjustmentSettings,delta:Int,at now:Date) {
        guard Self.deltas.contains(delta),let deadline=timer.deadline else {return nil}
        original=timer;self.revision=revision;self.settings=settings;self.delta=delta
        target=deadline.addingTimeInterval(Double(delta*60))
        guard resolvedTimer(current:timer,currentRevision:revision,currentSettings:settings,at:now) != nil else {return nil}
    }
    func resolvedTimer(current:SleepTimerState,currentRevision:UInt64,
                       currentSettings:SleepCutoffAdjustmentSettings,at now:Date)->SleepTimerState? {
        guard current==original,currentRevision==revision,currentSettings==settings,
              settings.permitsAdjustment,now.timeIntervalSinceReferenceDate.isFinite,
              let deadline=original.deadline,original.duration.isFinite,(60...10800).contains(original.duration),
              deadline.timeIntervalSince(now)>settings.stableLead,
              target.timeIntervalSince(now)>settings.stableLead,
              target.timeIntervalSince(now)>=60 else {return nil}
        let departure=deadline.addingTimeInterval(-original.duration)
        guard departure<=now else {return nil}
        var adjusted=SleepTimerState()
        guard adjusted.start(until:target,at:departure) else {return nil}
        return adjusted
    }
}

enum SleepScheduleChoice {
    enum Resolution:Equatable {case unavailable,completeDue,cancelKeepingPlayback}
    static func cancel(timer:SleepTimerState,expectedDeadline:Date,now:Date,
                       currentRevision:UInt64,expectedRevision:UInt64)->Resolution {
        // An explicit adjustment can restore exactly the original cutoff.
        // A previously rendered cancel must not acquire the newer schedule.
        guard currentRevision==expectedRevision else {return .unavailable}
        return cancel(timer:timer,expectedDeadline:expectedDeadline,now:now)
    }
    static func cancel(timer:SleepTimerState,expectedDeadline:Date,now:Date)->Resolution {
        guard now.timeIntervalSinceReferenceDate.isFinite,expectedDeadline.timeIntervalSinceReferenceDate.isFinite,
              let actual=timer.deadline,actual == expectedDeadline else {return .unavailable}
        return timer.isExpired(at:now) ? .completeDue:.cancelKeepingPlayback
    }
}

/// Anonymous, display-only categories. A Bluetooth transport can connect
/// speakers as well as headphones, so it is never called a headset.
enum AmbientOutputCategory:Equatable {
    case wiredHeadphones,builtInSpeaker,builtInReceiver,externalDevice,multiple,unknown

    static func resolve(_ categories:[Self])->Self {
        if categories.count>1 {return .multiple}
        return categories.first ?? .unknown
    }
    var title:String {
        switch self {
        case .wiredHeadphones:return "有线耳机"
        case .builtInSpeaker:return "设备扬声器"
        case .builtInReceiver:return "设备听筒"
        case .externalDevice:return "蓝牙或其他外部音频"
        case .multiple:return "多路音频输出"
        case .unknown:return "输出类型未知"
        }
    }
}

/// Anonymous, in-memory explanation of the last actual safety stop; no
/// route fingerprint, time, recording name or history reaches this message.
struct AmbientSafetyStopNotice:Equatable {
    enum Cause:Equatable {
        case outputUnavailable,systemResumeNotPermitted,originalOutputUnverified,mediaServicesReset
        var title:String {
            switch self {
            case .outputUnavailable:return "原音频输出不可用"
            case .systemResumeNotPermitted:return "系统未允许自动恢复"
            case .originalOutputUnverified:return "无法确认原音频输出"
            case .mediaServicesReset:return "系统音频服务已重置"
            }
        }
    }
    let cause:Cause
    let cancelledSleepSchedule:Bool
    var title:String {
        "静屿环境音 · "+cause.title+"，已安全停止"+(cancelledSleepSchedule ? "；助眠定时已取消":"。")
    }
}

enum AmbientOutputPresentation:Equatable {
    case silent,awaitingSystem,playing(AmbientOutputCategory),safetyStopped(AmbientSafetyStopNotice)
    static func resolve(playing:Bool,awaitingResume:Bool,output:AmbientOutputCategory,
                        safetyStop:AmbientSafetyStopNotice?=nil)->Self {
        if awaitingResume {return .awaitingSystem}
        if playing {return .playing(output)}
        if let safetyStop {return .safetyStopped(safetyStop)}
        return .silent
    }
    var title:String {
        switch self {
        case .silent:return "静屿环境音 · 未播放"
        case .awaitingSystem:return "静屿环境音 · 已暂停，等待系统恢复建议"
        case .playing(let output):return "静屿环境音 · 播放中 · "+output.title
        case .safetyStopped(let notice):return notice.title
        }
    }
}

/// A closed-eye exception is an actual existing output state, not a new
/// timer or a diagnosis of hardware. Ordinary playback (including a zero
/// setting), silent, ready and natural completion need no new message.
struct SleepClosedEyesAudioNotice:Equatable {
    let title:String
    let accessibilityExplanation:String

    static func resolve(closedEyes:Bool,curtainVisible:Bool,
                        output:AmbientOutputPresentation)->Self? {
        guard closedEyes,!curtainVisible else {return nil}
        switch output {
        case .awaitingSystem:
            return Self(title:"环境音暂停 · 等待系统",accessibilityExplanation:output.title)
        case .safetyStopped(let notice):
            return Self(title:notice.cancelledSleepSchedule ? "已安全停声 · 定时已取消":"已安全停声",
                        accessibilityExplanation:notice.title)
        case .silent,.playing:return nil
        }
    }
}

/// A setting, not physical loudness or a PCM measurement. Preserve the
/// difference between exact zero and a small but nonzero configured level.
struct AmbientMasterLevel:Equatable {
    let value:Double?
    init(_ raw:Double) {
        value=raw.isFinite && (0...1).contains(raw) ? raw:nil
    }
    var isZero:Bool {value==0}
    var percentageLabel:String {
        guard let value else {return "未知"}
        if value>0 && value<0.01 {return "<1%"}
        return "\(Int(value*100))%"
    }
}

/// Actual output remains independent of the selected level. In particular
/// zero does not release players, cancel a cutoff or revoke a pending request.
struct AmbientOutputReadout:Equatable {
    let status:AmbientOutputPresentation
    let master:AmbientMasterLevel

    var title:String {
        // Preserve an actual safety stop's explanation and privacy.
        if case .safetyStopped = status {return status.title}
        if master.isZero {return status.title+" · 音量设为0%"}
        if master.value == nil {return status.title+" · 设定音量未知"}
        return status.title
    }
}

/// An ephemeral fingerprint of the actual output ports. Neither port
/// identifiers nor playback bookmarks are persisted or logged.
struct AmbientOutputIdentity:Equatable {
    private let ports:[String]
    init?(ports:[String]) {
        guard !ports.isEmpty,ports.allSatisfy({!$0.isEmpty}) else {return nil}
        self.ports=ports.sorted()
    }
    /// The final, post-activation check must have an observed identical route.
    func permitsPlayback(on observed:AmbientOutputIdentity?)->Bool {
        observed == self
    }
}

/// Preserve an interrupted recording's position only for that same recording.
struct AmbientLoopBookmark:Equatable {
    let sceneKey:String
    let seconds:TimeInterval
    func position(for key:String,duration:TimeInterval)->TimeInterval? {
        guard key==sceneKey,seconds.isFinite,seconds>=0,
              duration.isFinite,duration>0 else {return nil}
        return seconds.truncatingRemainder(dividingBy:duration)
    }
}

/// A system resumption recommendation is permission to attempt reactivation,
/// never a fresh playback intent. The actual output is checked again before sound.
struct AmbientInterruptionState: Equatable {
    enum Resolution: Equatable { case ignore, resume, stop }
    private(set) var isAwaitingResume = false
    private(set) var interruptedOutput:AmbientOutputIdentity?

    mutating func begin(wasRequested: Bool,output:AmbientOutputIdentity?) {
        // Duplicate deactivation cannot replace the original safe route.
        guard wasRequested,!isAwaitingResume else {return}
        isAwaitingResume=true
        interruptedOutput=output
    }

    mutating func cancel() {
        isAwaitingResume=false
        interruptedOutput=nil
    }

    mutating func end(shouldResume:Bool,sleepExpired:Bool,observedOutput:AmbientOutputIdentity?)->Resolution {
        guard isAwaitingResume else {return .ignore}
        let expected=interruptedOutput
        cancel()
        guard shouldResume,!sleepExpired,let expected else {return .stop}
        // An inactive session can temporarily have no reported output. It
        // may activate, but must prove the expected route before any playback.
        if let observedOutput,!expected.permitsPlayback(on:observedOutput) {return .stop}
        return .resume
    }
}


/// Environment visuals and audio can be independently selected without resetting timers.
struct AmbientSourceSelection: Equatable {
    private(set) var independentKey: String?
    mutating func choose(_ key:String?) { independentKey=key }
    func resolvedKey(visualKey:String)->String { independentKey ?? visualKey }
}


/// A user's explicit, one-time visual-only selection pins the currently
/// requested recording using the existing independent-source preference.
/// No request, no followed source, or an external current rain window
/// cannot offer the action. It never creates or resumes playback.
struct AmbientVisualOnlyIntent:Equatable {
    let ownerKey:String
    let visualKey:String
    let sourceKey:String
    let configuredLayerKey:String?
    let actualLayerKey:String?
    let localSelected:Bool
    let onlineSelected:Bool
    let awaitingResume:Bool
    private let cutoff:SleepTimerState
    private let playback:AmbientPlaybackControlIntent

    init?(ownerKey:String,visualKey:String,independentKey:String?,requestedKey:String?,
          configuredLayerKey:String?,actualLayerKey:String?,localSelected:Bool,onlineSelected:Bool,
          timer:SleepTimerState,revision:UInt64,playing:Bool,awaitingResume:Bool) {
        guard independentKey==nil,(playing || awaitingResume),
              !ownerKey.isEmpty,!visualKey.isEmpty,let requestedKey,!requestedKey.isEmpty,
              !(visualKey=="rain" && onlineSelected) else {return nil}
        self.ownerKey=ownerKey;self.visualKey=visualKey;sourceKey=requestedKey
        self.configuredLayerKey=configuredLayerKey;self.actualLayerKey=actualLayerKey
        self.localSelected=localSelected;self.onlineSelected=onlineSelected
        self.awaitingResume=awaitingResume;cutoff=timer
        playback=AmbientPlaybackControlIntent(revision:revision,timer:timer,playing:playing,awaitingResume:awaitingResume)
    }

    func allowsTarget(_ key:String)->Bool {
        !key.isEmpty && key != visualKey && (key != "rain" || (!localSelected && !onlineSelected))
    }

    func permits(current:Self?,targetKey:String,at now:Date)->Bool {
        current==self && now.timeIntervalSinceReferenceDate.isFinite && !cutoff.isExpired(at:now) &&
            allowsTarget(targetKey)
    }
}

/// A label describes the actual requested/playing recording, not merely
/// the visual that happens to be on screen. Idle choices are explicitly
/// prospective; an interrupted request is explicitly pending system recovery.
struct AmbientSourcePresentation:Equatable {
    enum Stage:Equatable {case idle,playing,awaitingResume}
    let stage:Stage
    let primaryKey:String?
    let secondaryKey:String?

    static func resolve(visualKey:String,independentKey:String?,configuredLayerKey:String?,
                        requestedKey:String?,playingLayerKey:String?,playing:Bool,awaitingResume:Bool)->Self {
        func distinct(_ layer:String?,from primary:String?)->String? {
            guard let primary,let layer,layer != primary else {return nil}
            return layer
        }
        if awaitingResume {
            return Self(stage:.awaitingResume,primaryKey:requestedKey,
                        secondaryKey:distinct(configuredLayerKey,from:requestedKey))
        }
        if playing {
            return Self(stage:.playing,primaryKey:requestedKey,
                        secondaryKey:distinct(playingLayerKey,from:requestedKey))
        }
        let planned=independentKey ?? visualKey
        return Self(stage:.idle,primaryKey:planned,secondaryKey:distinct(configuredLayerKey,from:planned))
    }
}

/// Read-only mixer setting. Percentages describe configured gain shares,
/// never currently audible loudness, output volume or the sleep fade.
struct AmbientBlendSetting:Equatable {
    enum Relation:Equatable {case nextPlayback,pending,playingSame,playingDifferent}
    let primaryKey:String
    let secondaryKey:String?
    let primaryShare:String?
    let secondaryShare:String?
    let relation:Relation

    init(primaryKey:String,configuredLayerKey:String?,blend:Double,actual:AmbientSourcePresentation) {
        self.primaryKey=primaryKey
        let layer=configuredLayerKey==primaryKey ? nil:configuredLayerKey
        secondaryKey=layer
        if layer==nil {
            primaryShare=nil;secondaryShare=nil
        } else if !blend.isFinite || blend<0 || blend>1 {
            primaryShare="未知";secondaryShare="未知"
        } else if blend==0 {
            primaryShare="100%";secondaryShare="0%"
        } else if blend==1 {
            primaryShare="0%";secondaryShare="100%"
        } else if blend<0.01 {
            primaryShare=">99%";secondaryShare="<1%"
        } else if blend>0.99 {
            primaryShare="<1%";secondaryShare=">99%"
        } else {
            // One rounding decision, two complementary configured shares.
            let share=Int((blend*100).rounded())
            primaryShare="\(100-share)%";secondaryShare="\(share)%"
        }
        switch actual.stage {
        case .idle:relation = .nextPlayback
        case .awaitingResume:relation = .pending
        case .playing:
            relation=actual.primaryKey==primaryKey && actual.secondaryKey==layer ? .playingSame:.playingDifferent
        }
    }
    var explanation:String {
        switch relation {
        case .nextPlayback:return "下次播放的增益设定，不代表实际响度。"
        case .pending:return "等待系统允许恢复；这里只显示设定。"
        case .playingSame:return "设定的增益分配，不代表实际响度。"
        case .playingDifferent:return "上方是实际播放音源，与所设组合不同。比例仅为设定。"
        }
    }
}

/// A constant-sum blend keeps the selected master level and sleep fade shared
/// by both layers, even when two recordings peak at the same moment.
struct AmbientMixGains: Equatable {
    let primary: Double
    let secondary: Double
    static func unit(_ value:Double)->Double {
        value.isFinite ? min(1,max(0,value)):0
    }
    static func make(master:Double,blend:Double,sleepGain:Double,hasDistinctSecondary:Bool)->Self {
        let total=unit(master)*unit(sleepGain)
        let secondaryShare=hasDistinctSecondary ? unit(blend):0
        return Self(primary:total*(1-secondaryShare),secondary:total*secondaryShare)
    }
}

/// Listening changes only a gain mask; it never constructs a playback
/// request or boosts the selected source to the total master gain.
enum AmbientAuditionChoice:String,CaseIterable,Equatable {
    case mixed,primary,secondary
    var title:String {
        switch self {
        case .mixed:"原混音"
        case .primary:"只听主音景"
        case .secondary:"只听叠加音景"
        }
    }
    func gains(_ original:AmbientMixGains)->AmbientMixGains {
        switch self {
        case .mixed:original
        case .primary:AmbientMixGains(primary:original.primary,secondary:0)
        case .secondary:AmbientMixGains(primary:0,secondary:original.secondary)
        }
    }
    // Audition is only for a genuinely steady dual request. The original
    // scheduler revokes it as soon as the real final fade begins.
    static func permits(timer:SleepTimerState,now:Date,fadeSeconds:Int,gentleOnset:Bool,
                        base:AmbientMixGains)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,!gentleOnset,
              base.primary>0,base.secondary>0 else {return false}
        guard let deadline=timer.deadline else {return true}
        let remaining=deadline.timeIntervalSince(now)
        return remaining.isFinite && remaining>Double(max(0,fadeSeconds))
    }
}

/// Explicit use of the existing master setting, not a new mute mode,
/// audio request or timer. A remembered positive level authorizes only
/// an exact zero-master restore in the same steady playback context.
enum AmbientQuickMuteAction:Equatable {
    case mute,restore(Double)
    func target(current:Double,blend:Double,timer:SleepTimerState,at now:Date,
                fadeSeconds:Int,gentleOnset:Bool)->Double? {
        guard current.isFinite,(0...1).contains(current),blend.isFinite,(0...1).contains(blend) else {return nil}
        let reference:Double,target:Double
        switch self {
        case .mute:
            guard current>0 else {return nil}
            reference=current;target=0
        case .restore(let previous):
            guard current==0,previous.isFinite,previous>0,previous<=1 else {return nil}
            reference=previous;target=previous
        }
        let base=AmbientMixGains.make(master:reference,blend:blend,sleepGain:1,hasDistinctSecondary:true)
        guard AmbientAuditionChoice.permits(timer:timer,now:now,fadeSeconds:fadeSeconds,
                                             gentleOnset:gentleOnset,base:base) else {return nil}
        return target
    }
}

/// Explicit ephemeral stereo balance for the actual already playing pair.
/// No gain changes, audio engine, route selection or device-hearing claim.
enum AmbientStereoBalanceChoice:String,CaseIterable,Equatable {
    case center,left,right
    var title:String {
        switch self {
        case .center:"原声居中"
        case .left:"轻偏左"
        case .right:"轻偏右"
        }
    }
    var pan:Float {
        switch self {case .center:0;case .left:-0.16;case .right:0.16}
    }
    static func permits(primaryChannels:Int,secondaryChannels:Int,outputChannels:Int,
                        routeVerified:Bool,mono:Bool)->Bool {
        primaryChannels==2 && secondaryChannels==2 && outputChannels==2 && routeVerified && !mono
    }
}

/// A readout's spoken duration uses the same displayed seconds; colons
/// can be interpreted as a time of day by assistive technologies.
enum TimerAccessibilityText {
    static func duration(seconds:Int)->String {
        let count=max(0,seconds)
        let hours=count/3600, minutes=count/60%60, remainder=count%60
        if hours>0 {return "\(hours) 小时 \(minutes) 分钟 \(remainder) 秒"}
        if minutes>0 {return "\(minutes) 分钟 \(remainder) 秒"}
        return "\(remainder) 秒"
    }
}

/// A sleep session is independent of the focus workspace. Drafts are bounded
/// before being applied by an explicit start action.
enum SleepRoutine {
    static let presets=[15,30,45,60,90]
    static let supportedFades=[0,15,30,60,120]
    static func clampedMinutes(_ minutes:Int)->Int { min(180,max(1,minutes)) }
    static func normalizedFade(_ seconds:Int)->Int {supportedFades.contains(seconds) ? seconds:30}
    static func displaySeconds(_ seconds:TimeInterval)->Int {
        let safe=seconds.isFinite ? min(180*60,max(0,seconds)):0
        return Int(safe.rounded(.up))
    }
    static func label(seconds:TimeInterval)->String {
        JourneyClockLabel.format(seconds:displaySeconds(seconds))
    }
}
enum FocusWorkspaceMode:String,CaseIterable,Identifiable,Hashable,Codable {
    case focus,sleep
    var id:Self {self}
    var title:String {self == .focus ? "专注":"助眠"}
    var symbol:String {self == .focus ? "scope":"moon.stars.fill"}
    var subtitle:String {self == .focus ? "向目标靠近":"让思绪慢下来"}
}

/// View-only state for the automatic black window. The real sleep deadline
/// identifies the session; a restore is never a change to manual quiet mode.
struct SleepNightWindowState: Equatable {
    static let leadOptions = [0, 2, 5, 10, 15]
    private(set) var visible = false
    private(set) var restoredDeadline: Date?

    static func normalizedLead(_ minutes: Int) -> Int {
        leadOptions.contains(minutes) ? minutes : 0
    }

    private func threshold(deadline: Date?, leadMinutes: Int) -> Date? {
        let lead = Self.normalizedLead(leadMinutes)
        guard let deadline, deadline != restoredDeadline, lead > 0 else { return nil }
        return deadline.addingTimeInterval(-Double(lead * 60))
    }

    /// Wake the existing sleep loop at the visual boundary, not on a second clock.
    func nextBoundaryDelay(deadline: Date?, leadMinutes: Int, now: Date) -> TimeInterval? {
        guard let threshold = threshold(deadline: deadline, leadMinutes: leadMinutes) else { return nil }
        let delay = threshold.timeIntervalSince(now)
        return delay > 0 ? delay : nil
    }

    mutating func reconcile(deadline: Date?, completedAt: Date?, leadMinutes: Int, now: Date) {
        if let deadline {
            visible = threshold(deadline: deadline, leadMinutes: leadMinutes).map { now >= $0 } ?? false
        } else {
            // Keep an already black window at the natural cutoff to avoid a
            // flash of scenery. Settings changed after completion cannot create one.
            visible = visible && completedAt != nil && completedAt != restoredDeadline &&
                Self.normalizedLead(leadMinutes) > 0
        }
    }

    mutating func restore(deadline: Date?) {
        guard visible, let deadline else { return }
        restoredDeadline = deadline
        visible = false
    }

    mutating func reset() { self = Self() }
}

/// Actual end of a currently running interval, not a prediction of unstarted
/// route segments. Formatting is shared by focus and sleep. No new clock.
struct JourneyEndpoint:Equatable {
    enum Kind:Equatable {
        case focus,rest,station,stopover,terminal,sleep
        var title:String {
            switch self {
            case .focus:return "本段截止"
            case .rest:return "休息结束"
            case .station:return "本站截止"
            case .stopover:return "停靠结束"
            case .terminal:return "终点截止"
            case .sleep:return "环境音停止"
            }
        }
    }
    let kind:Kind
    let date:Date

    static func focus(_ session:FocusSession)->Self? {
        guard session.isRunning,!session.finishedCountdown,session.mode != .stopwatch,
              let date=session.deadline,date.timeIntervalSinceReferenceDate.isFinite else {return nil}
        if let route=session.activeRoute {
            guard route.isValid,let current=route.current else {return nil}
            return Self(kind:current.isStop ? .stopover:(route.isLast ? .terminal:.station),date:date)
        }
        return Self(kind:session.isStudyPhase ? .focus:.rest,date:date)
    }
    static func sleep(_ timer:SleepTimerState)->Self? {
        guard let date=timer.deadline,date.timeIntervalSinceReferenceDate.isFinite else {return nil}
        return Self(kind:.sleep,date:date)
    }
    static func hasDifferentDay(_ date:Date,relativeTo reference:Date,calendar:Calendar = .current)->Bool {
        !calendar.isDate(date,inSameDayAs:reference)
    }
    static func timeLabel(_ date:Date,relativeTo reference:Date)->String {
        if hasDifferentDay(date,relativeTo:reference) {
            return date.formatted(.dateTime.month().day().hour().minute().second())
        }
        return date.formatted(.dateTime.hour().minute().second())
    }
    func label(relativeTo reference:Date)->String {
        kind.title+" "+Self.timeLabel(date,relativeTo:reference)
    }
}

/// A truthful currently active endpoint for the other workspace's existing
/// selector. It never owns or ticks a timer or predicts another segment.
enum WorkspaceActivitySignal:Equatable {
    case timed(JourneyEndpoint),stopwatch

    static func focus(_ session:FocusSession,at now:Date)->Self? {
        guard session.isRunning,!session.finishedCountdown else {return nil}
        if session.mode == .stopwatch {return .stopwatch}
        guard let endpoint=JourneyEndpoint.focus(session),endpoint.date>now else {return nil}
        return .timed(endpoint)
    }
    static func sleep(_ timer:SleepTimerState,at now:Date)->Self? {
        guard let endpoint=JourneyEndpoint.sleep(timer),endpoint.date>now else {return nil}
        return .timed(endpoint)
    }
    func brief(relativeTo reference:Date)->String {
        switch self {
        case .stopwatch:return "正计时中"
        case .timed(let endpoint):
            let time:String
            if JourneyEndpoint.hasDifferentDay(endpoint.date,relativeTo:reference) {
                time=endpoint.date.formatted(.dateTime.month().day().hour().minute())
            } else {
                time=endpoint.date.formatted(.dateTime.hour().minute())
            }
            let statusLabel: String
            switch endpoint.kind {
            case .sleep: statusLabel = "定时停声"
            case .stopover: statusLabel = "停靠至"
            case .rest: statusLabel = "休息至"
            case .focus, .station, .terminal: statusLabel = "专注至"
            }
            return "\(statusLabel) \(time)"
        }
    }
    func spoken(relativeTo reference:Date)->String {
        switch self {
        case .stopwatch:return "正计时进行中，没有预定截止时间"
        case .timed(let endpoint):
            if endpoint.kind == .sleep {
                return "助眠定时进行中，计划停止时间 "+JourneyEndpoint.timeLabel(endpoint.date,relativeTo:reference)
            }
            return "计时进行中，"+endpoint.label(relativeTo:reference)
        }
    }
}

/// A read-only schedule of boundaries in the existing sleep session.
/// No dates are invented for a draft, no clocks are created, no actions occur.
struct SleepTimelineProjection:Equatable {
    enum Context:Equatable {case preview,active,nextPreview}
    enum Event:Equatable {
        case start,dim,quiet,fade,stop
        var title:String {
            switch self {
            case .start:return "开始"
            case .dim:return "渐暗"
            case .quiet:return "自动静听"
            case .fade:return "环境音渐弱"
            case .stop:return "环境音停止"
            }
        }
    }
    struct Boundary:Equatable,Identifiable {
        let offset:TimeInterval
        let fraction:Double
        let date:Date?
        let events:[Event]
        var id:TimeInterval {offset}
        var title:String {events.map(\.title).joined(separator:" · ")}
    }
    let duration:TimeInterval
    let context:Context
    let start:Date?
    let deadline:Date?
    let boundaries:[Boundary]
    let manualQuiet:Bool
    let restored:Bool
    let dimMayBeHidden:Bool

    /// This is a schedule assembled from current choices, not an event log.
    /// Even dates now in the past cannot prove the app rendered a dim or quiet
    /// transition then, particularly if the system suspended the process.
    var heading:String {
        switch context {
        case .preview:return "夜旅安排 · 设置预览"
        case .nextPreview:return "上次已结束 · 下次设置预览"
        case .active:return "本次夜旅 · 当前安排"
        }
    }
    var scheduleExplanation:String {
        context == .active ?
            "中间时点按当前设置推算，不是已发生的记录；停声截止来自本次定时。" :
            "按当前选择预览相对时长，尚未开始新的定时。"
    }
    func boundaryTitle(_ point:Boundary)->String {
        guard context == .active else {return point.title}
        // The schedule start is not necessarily the moment audio began.
        // The absolute deadline is a cutoff, not evidence sound already stopped.
        return point.events.map {event in
            switch event {
            case .start:return "定时开始"
            case .stop:return "停声截止"
            default:return event.title
            }
        }.joined(separator:" · ")
    }

    init(timer:SleepTimerState,completedAt:Date?,draftMinutes:Int,autoDim:Bool,dimLead:Int,
         quietLead:Int,fadeSeconds:Int,manualQuiet:Bool,restored:Bool,
         baseDim:Double=0.24,finalDim:Double=0.78) {
        let activeDeadline=timer.duration.isFinite && timer.duration>0 ? timer.deadline:nil
        let span=activeDeadline != nil ? timer.duration:Double(SleepRoutine.clampedMinutes(draftMinutes)*60)
        let origin=activeDeadline?.addingTimeInterval(-span)
        duration=span
        context=activeDeadline != nil ? .active:(completedAt != nil ? .nextPreview:.preview)
        start=origin;deadline=activeDeadline
        self.manualQuiet=manualQuiet
        let restoredForSession=activeDeadline != nil && restored
        self.restored=restoredForSession
        let quiet=SleepNightWindowState.normalizedLead(quietLead)
        let fade=SleepRoutine.normalizedFade(fadeSeconds)
        let dimOffset=max(0,span-SleepWindDownPolicy.fadeDuration(dimLead))
        let quietOffset=max(0,span-Double(quiet*60))
        let quietScheduled=quiet>0 && !restoredForSession
        let effectiveDim=SleepWindDownPolicy.hasEffectiveDimming(base:baseDim,final:finalDim,enabled:autoDim)
        dimMayBeHidden=effectiveDim && (manualQuiet || quietScheduled)

        var ordered:[(offset:TimeInterval,event:Event)]=[(0,.start)]
        if effectiveDim {ordered.append((dimOffset,.dim))}
        if quietScheduled {ordered.append((quietOffset,.quiet))}
        if fade>0 {ordered.append((max(0,span-Double(fade)),.fade))}
        ordered.append((span,.stop))
        let offsets=Set(ordered.map{$0.offset}).sorted()
        boundaries=offsets.map { offset in
            Boundary(offset:offset,fraction:offset/span,date:origin?.addingTimeInterval(offset),
                     events:ordered.filter{$0.offset==offset}.map(\.event))
        }
    }
}

/// A low-motion summary of the actual sleep session, not a second countdown.
/// Ordinary readout only: an undated real request is not a countdown.
/// Explicit short-rest preparation and actual completion retain their old face.
enum SleepOrdinaryReadout:Equatable {
    case numeric,untimed,awaiting
    static func resolve(active:Bool,completed:Bool,allowsStatus:Bool,playing:Bool,awaitingResume:Bool)->Self {
        guard !active,!completed,allowsStatus else {return .numeric}
        if awaitingResume {return .awaiting}
        return playing ? .untimed:.numeric
    }
    var title:String? {
        switch self {case .numeric:nil;case .untimed:"不定时";case .awaiting:"等待恢复"}
    }
}

enum SleepNightJourneyStage: Equatable {
    case ready, listening, dimming, quiet, fading, finished

    static func resolve(active: Bool, completed: Bool, remaining: TimeInterval,
                        quiet: Bool, dimming: Bool, fadeSeconds: Int) -> Self {
        if completed { return .finished }
        guard active else { return .ready }
        if fadeSeconds > 0,remaining.isFinite,remaining>0,remaining <= Double(fadeSeconds) {return .fading}
        if quiet { return .quiet }
        return dimming ? .dimming : .listening
    }

    /// The actual cutoff is displayed separately, keeping the status compact
    /// and truthful when audio is interrupted or the screen is already black.
    func readoutStatus(quiet:Bool,output:AmbientOutputPresentation,master:AmbientMasterLevel,
                       remaining:TimeInterval)->String {
        if self == .finished {return subtitle}
        if self == .ready {
            switch output {
            case .awaitingSystem:return master.isZero ? "等待系统建议 · 音量0% · 无定时":"等待系统恢复建议 · 无定时"
            case .playing:
                if master.value==nil {return "播放中 · 设定音量未知 · 无定时"}
                return master.isZero ? "播放中 · 音量0% · 无定时":"环境音播放中 · 无定时"
            case .silent,.safetyStopped:return subtitle
            }
        }
        // A reached cutoff is not yet a published natural completion.
        guard remaining.isFinite,remaining>0 else {return "到点 · 等待状态同步"}
        switch output {
        case .awaitingSystem:return quiet ? "静听 · 等待系统恢复建议":"等待系统恢复建议"
        case .silent,.safetyStopped:return quiet ? "静听 · 环境音未播放":"定时中 · 环境音未播放"
        case .playing:break
        }
        if master.isZero {return quiet ? "静听 · 音量设为0%":"播放中 · 音量设为0%"}
        guard master.value != nil else {return "设定音量未知"}
        if self == .fading && quiet {return "静听 · 环境音渐弱"}
        if self == .listening {return "夜旅进行中"}
        if self == .quiet {return "静听中"}
        return subtitle
    }

    var subtitle: String {
        switch self {
        case .ready: "尚未开始定时"
        case .listening: "夜旅进行中 · 至环境音停止"
        case .dimming: "背景渐暗中"
        case .quiet: "静听中 · 至环境音停止"
        case .fading: "环境音渐弱"
        case .finished: "夜旅已结束"
        }
    }
}

/// Presentation follows the audio timer's existing deadline; it never creates
/// another timer or changes device brightness.
enum SleepWindDownStage:Equatable {
    case ready,resting,dimming,finished
}
struct SleepWindDownVisual:Equatable {
    let stage:SleepWindDownStage
    let dim:Double
}
/// A session-local read-only receipt for the naturally completed scheduled
/// cutoff. This is not a measured stop time, a history entry or sleep quality.
struct SleepStopReceipt: Equatable {
    let scheduledCutoff: Date
    let revision: UInt64

    static func resolve(completedAt: Date?, dismissedAt: Date?, revision: UInt64,
                        timer: SleepTimerState, hasPlaybackRequest: Bool,
                        playersReleased: Bool, safetyStopped: Bool) -> Self? {
        guard let cutoff = completedAt, cutoff.timeIntervalSinceReferenceDate.isFinite,
              dismissedAt != cutoff, !timer.isActive, !hasPlaybackRequest,
              playersReleased, !safetyStopped else {return nil}
        return Self(scheduledCutoff: cutoff, revision: revision)
    }
}
enum SleepWindDownPolicy {
    static let fadeOptions=[5,10,20,30]
    static func fadeDuration(_ minutes:Int)->TimeInterval {
        Double((fadeOptions.contains(minutes) ? minutes:10)*60)
    }
    /// Preserve the existing opacity limits and no-brightening rule. A
    /// selected automatic fade may genuinely be a constant background.
    private static func normalizedRange(base:Double,final:Double)->(initial:Double,end:Double) {
        let initial=min(0.65,max(0,base.isFinite ? base:0))
        let end=max(initial,min(0.85,max(0,final.isFinite ? final:initial)))
        return (initial,end)
    }
    /// A small additional attenuation of the real interior sill only.
    /// It derives from the already rendered global dim value, not another
    /// time calculation, schedule, or user preference.
    static func sillAttenuation(visual:SleepWindDownVisual,base:Double,final:Double,enabled:Bool,eligible:Bool)->Double {
        guard eligible,enabled,visual.dim.isFinite else {return 0}
        let range=normalizedRange(base:base,final:final)
        guard range.end>range.initial else {return 0}
        let progress=min(1,max(0,(visual.dim-range.initial)/(range.end-range.initial)))
        return 0.42*progress
    }
    static func hasEffectiveDimming(base:Double,final:Double,enabled:Bool)->Bool {
        let range=normalizedRange(base:base,final:final)
        return enabled && range.end>range.initial
    }
    static func isDimming(base:Double,final:Double,enabled:Bool,fadeMinutes:Int,remaining:TimeInterval)->Bool {
        hasEffectiveDimming(base:base,final:final,enabled:enabled) &&
        remaining.isFinite && remaining>0 && remaining<=fadeDuration(fadeMinutes)
    }
    /// A rendering schedule, not another sleep timer. Opacity is constant
    /// until the actual fade boundary, and a constant range needs no schedule.
    static func firstDimmingUpdate(deadline:Date?,now:Date,enabled:Bool,
                                   foreground:Bool,fadeMinutes:Int,base:Double=0.24,final:Double=0.78)->Date? {
        guard hasEffectiveDimming(base:base,final:final,enabled:enabled),
              foreground,let deadline,deadline>now else {return nil}
        return max(now,deadline.addingTimeInterval(-fadeDuration(fadeMinutes)))
    }
    static func visual(base:Double,final:Double,enabled:Bool,fadeMinutes:Int,
                       remaining:TimeInterval?,completed:Bool)->SleepWindDownVisual {
        let range=normalizedRange(base:base,final:final)
        let initial=range.initial,end=range.end
        if completed {return SleepWindDownVisual(stage:.finished,dim:enabled ? end:initial)}
        guard let remaining,remaining.isFinite else {return SleepWindDownVisual(stage:.ready,dim:initial)}
        guard enabled,end>initial else {return SleepWindDownVisual(stage:.resting,dim:initial)}
        let duration=fadeDuration(fadeMinutes)
        if remaining>duration {return SleepWindDownVisual(stage:.resting,dim:initial)}
        // Preserve the already-due opacity, but do not call it an ongoing
        // transition or invent completion before the actual timer reconciles.
        if remaining<=0 {return SleepWindDownVisual(stage:.resting,dim:end)}
        let x=min(1,max(0,1-remaining/duration))
        let eased=x*x*(3-2*x)
        return SleepWindDownVisual(stage:.dimming,dim:initial+(end-initial)*eased)
    }
    /// An explicit local, static brightness preview, never a timer state
    /// or a claim of completion. Reuse the real final opacity calculation.
    static func finalPreview(base:Double,final:Double,enabled:Bool,fadeMinutes:Int,
                             idle:Bool,owner:Bool)->SleepWindDownVisual? {
        guard idle,owner,base.isFinite,final.isFinite,
              hasEffectiveDimming(base:base,final:final,enabled:enabled) else {return nil}
        let end=visual(base:base,final:final,enabled:enabled,fadeMinutes:fadeMinutes,remaining:0,completed:false)
        return SleepWindDownVisual(stage:.ready,dim:end.dim)
    }
    static func curtainVisible(enabled:Bool,completedAt:Date?,dismissedAt:Date?)->Bool {
        enabled && completedAt != nil && completedAt != dismissedAt
    }
}
