import Foundation

/// Purpose-built focus entry points, not a second timer model.
enum FocusProgram:String,CaseIterable,Identifiable,Codable {
    case sprint,classic,deep,endurance
    var id:Self {self}
    var title:String {
        switch self {case .sprint:"轻量冲刺";case .classic:"番茄专注";case .deep:"深度心流";case .endurance:"长时阅读"}
    }
    var symbol:String {
        switch self {case .sprint:"bolt.fill";case .classic:"clock";case .deep:"scope";case .endurance:"book.fill"}
    }
    var subtitle:String {
        switch self {
        case .sprint:"先完成眼前的一小件事"
        case .classic:"专注与休息交替"
        case .deep:"留出完整的一段思考时间"
        case .endurance:"长时间、不分心的阅读或复习"
        }
    }
    var minutes:Int {switch self {case .sprint:15;case .classic:25;case .deep:50;case .endurance:90}}
    var shortRest:Int {self == .deep ? 10:5}
    var mode:TimerMode {self == .classic || self == .deep ? .pomodoro:.countdown}
    func requiresConfirmation(_ session:FocusSession,at now:Date = .now)->Bool {
        if let route = session.activeRoute, !(session.finishedCountdown && route.isLast) {
            return !session.isRunning
        }
        return !session.isRunning && !session.finishedCountdown && session.elapsedAt(now)>0
    }
    /// Running focus is never replaced. The caller must confirm any paused
    /// progress before invoking this method. Preserve history, attribution and
    /// the existing advance preferences, changing only the relevant duration.
    @discardableResult func start(_ session:inout FocusSession,at now:Date)->Bool {
        guard !session.isRunning else {return false}
        session.changeMode(mode,at:now)
        if mode == .countdown {
            session.configure(focus:session.focusMinutes,rest:session.breakMinutes,countdown:minutes,at:now)
        } else {
            // A completed previous round may be waiting in a rest phase.
            // An explicit new focus routine must always begin its focus phase.
            if session.phase != .focus {session.skipRest(at:now)}
            let current=session.rules
            session.configure(focus:minutes,rest:shortRest,countdown:session.countdownMinutes,at:now)
            session.configurePomodoro(longBreak:self == .deep ? 25:15,
                                     rounds:current.roundsPerLongBreak,autoAdvance:current.autoAdvance)
        }
        session.start(at:now)
        return true
    }
    static func cleanedIntention(_ text:String)->String? {
        let cleaned=text.trimmingCharacters(in:.whitespacesAndNewlines)
        return cleaned.isEmpty ? nil:String(cleaned.prefix(80))
    }
}

/// A rendered departure is a value, not permission to replace whatever
/// happens to be paused when a delayed confirmation is pressed.
/// Optional, local-only task attribution for this new departure. An
/// explicitly chosen task must still exist with its displayed title and
/// must not be completed. Legacy programmatic callers can keep the current
/// association, but the departure board always captures an explicit value.
enum FocusDepartureTaskSelection: Equatable {
    case preserve, unlinked, linked(id:UUID,title:String)

    init?(task:StudyTask) {
        guard !task.isDone,!task.title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else {return nil}
        self = .linked(id:task.id,title:task.title)
    }

    func permits(tasks:[StudyTask])->Bool {
        switch self {
        case .preserve,.unlinked:return true
        case .linked(let id,let title):
            return !title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
                tasks.contains {$0.id==id && !$0.isDone && $0.title==title}
        }
    }

    /// Applied only to a local, not-running copy after actual cutoff and
    /// confirmation checks; existing paused study has already been saved.
    @discardableResult func apply(to session:inout FocusSession,at now:Date)->Bool {
        guard !session.isRunning,now.timeIntervalSinceReferenceDate.isFinite else {return false}
        switch self {
        case .preserve:break
        case .unlinked:session.selectTask(nil,at:now)
        case .linked(let id,_):session.selectTask(id,at:now)
        }
        return true
    }
}

/// An ordinary same-day local reference, not an alarm or running cutoff.
/// Reject repeated/nonexistent clock minutes, timezone changes and any
/// intervening transition; use only the complete minutes genuinely available.
struct FocusArrivalTimeReference:Equatable {
    let target:Date
    let minutes:Int
    let calendarIdentifier:Calendar.Identifier
    let timeZoneIdentifier:String

    init?(selected:Date,at now:Date,calendar:Calendar = .current) {
        guard selected.timeIntervalSinceReferenceDate.isFinite,now.timeIntervalSinceReferenceDate.isFinite,
              let day=calendar.dateInterval(of:.day,for:now),
              let minute=calendar.dateInterval(of:.minute,for:selected)?.start,
              minute>=day.start,minute<day.end,
              calendar.timeZone.secondsFromGMT(for:now)==calendar.timeZone.secondsFromGMT(for:minute) else {return nil}
        let components=calendar.dateComponents([.hour,.minute,.second],from:minute)
        let search=day.start.addingTimeInterval(-1)
        guard let first=calendar.nextDate(after:search,matching:components,matchingPolicy:.strict,
                                         repeatedTimePolicy:.first,direction:.forward),
              let last=calendar.nextDate(after:search,matching:components,matchingPolicy:.strict,
                                         repeatedTimePolicy:.last,direction:.forward),
              first==minute,last==minute else {return nil}
        let interval=minute.timeIntervalSince(now)
        guard interval.isFinite,(60...14400).contains(interval) else {return nil}
        target=minute;minutes=Int(floor(interval/60))
        calendarIdentifier=calendar.identifier;timeZoneIdentifier=calendar.timeZone.identifier
    }
    func matches(at now:Date,calendar:Calendar = .current)->Bool {
        Self(selected:target,at:now,calendar:calendar)==self
    }
    static func suggested(at now:Date,calendar:Calendar = .current)->Date? {
        guard now.timeIntervalSinceReferenceDate.isFinite,
              let day=calendar.dateInterval(of:.day,for:now),
              let ordinary=calendar.dateInterval(of:.minute,for:now.addingTimeInterval(1800))?.start,
              let last=calendar.dateInterval(of:.minute,for:day.end.addingTimeInterval(-1))?.start else {return nil}
        let candidate=min(ordinary,last)
        return Self(selected:candidate,at:now,calendar:calendar)?.target
    }
}

/// One actual fullscreen presentation retains its explicit plan choice and
/// filter. Geometry determines only the first default and whether an explicit
/// wide choice updates the original wide preference; never owns a task/clock.
struct ImmersivePlanPresentation:Equatable {
    private(set) var requested:Bool?
    var filter:TaskFilter = .today

    func visibleChoice(wide:Bool,widePreference:Bool)->Bool {
        requested ?? (wide && widePreference)
    }
    mutating func initialize(wide:Bool,widePreference:Bool) {
        if requested==nil {requested=wide && widePreference}
    }
    /// Return a value only for an explicit wide-layout choice, preserving
    /// the existing AppStorage behavior. Compact choices are per cover.
    @discardableResult mutating func toggle(wide:Bool,widePreference:Bool)->Bool? {
        let next = !visibleChoice(wide:wide,widePreference:widePreference)
        requested=next
        return wide ? next:nil
    }
    mutating func chooseVisible(_ value:Bool) {requested=value}
    func visible(chrome:Bool,wide:Bool,widePreference:Bool)->Bool {
        chrome && visibleChoice(wide:wide,widePreference:widePreference)
    }
}

/// A one-time countdown, with no ticket, extra persistence or second
/// clock. The same original FocusSession receives the selected duration.
struct FocusSingleDeparture:Equatable {
    let minutes:Int
    let arrivalReference:FocusArrivalTimeReference?
    init?(minutes:Int) {
        guard (1...240).contains(minutes) else {return nil}
        self.minutes=minutes;arrivalReference=nil
    }
    init(reference:FocusArrivalTimeReference) {
        minutes=reference.minutes;arrivalReference=reference
    }
    func permits(at now:Date,calendar:Calendar = .current)->Bool {
        now.timeIntervalSinceReferenceDate.isFinite && (1...240).contains(minutes) &&
            (arrivalReference?.matches(at:now,calendar:calendar) ?? true)
    }
    @discardableResult func start(_ session:inout FocusSession,at now:Date,calendar:Calendar = .current)->Bool {
        guard permits(at:now,calendar:calendar),!session.isRunning else {return false}
        session.changeMode(.countdown,at:now)
        session.configure(focus:session.focusMinutes,rest:session.breakMinutes,countdown:minutes,at:now)
        session.start(at:now)
        return true
    }
}

/// A read-only planning reference: the current task's actual estimate
/// minus time already attributed to it in the existing session history.
/// Only a legal single departure is suggested, not task completion.
struct FocusTaskPlanRemainingSuggestion:Equatable {
    let selection:FocusDepartureTaskSelection
    let session:FocusSession
    let estimatedMinutes:Int
    let recordedSeconds:TimeInterval
    let minutes:Int

    init?(task:StudyTask,session:FocusSession,at now:Date) {
        guard !session.isRunning,now.timeIntervalSinceReferenceDate.isFinite,
              let selection=FocusDepartureTaskSelection(task:task),
              let estimate=task.validEstimatedMinutes else {return nil}
        let recorded=session.taskSeconds(for:task.id,asOf:now)
        guard recorded.isFinite,recorded>=0,
              let remaining=task.remainingEstimatedSeconds(focusedSeconds:recorded),
              remaining.isFinite,remaining>0,remaining<=Double(240*60),
              let plan=FocusSingleDeparture(minutes:Int(ceil(remaining/60))) else {return nil}
        self.selection=selection;self.session=session;estimatedMinutes=estimate
        recordedSeconds=recorded;minutes=plan.minutes
    }

    func matches(task:StudyTask,session:FocusSession,at now:Date)->Bool {
        Self(task:task,session:session,at:now)==self
    }
}

struct FocusDepartureDraft: Equatable {
    enum Destination: Equatable {
        case program(FocusProgram), single(FocusSingleDeparture), ticket(FocusTicket), route(FocusRoutePlan)
    }
    let destination:Destination
    let intention:String
    let withSound:Bool
    let enterImmersive:Bool
    let taskSelection:FocusDepartureTaskSelection

    init(destination:Destination,intention:String,withSound:Bool,enterImmersive:Bool,
         taskSelection:FocusDepartureTaskSelection = .preserve) {
        self.destination=destination
        self.intention=FocusProgram.cleanedIntention(intention) ?? ""
        self.withSound=withSound
        self.enterImmersive=enterImmersive
        self.taskSelection=taskSelection
    }
}
struct FocusDepartureIntent:Equatable {
    let session:FocusSession
    let draft:FocusDepartureDraft

    func requiresConfirmation(at now:Date)->Bool {
        // The replacement rule is independent of the newly selected plan.
        FocusProgram.classic.requiresConfirmation(session,at:now)
    }
    func permits(current:FocusSession,tickets:[FocusTicket],currentDraft:FocusDepartureDraft?,
                 confirmed:Bool,at now:Date,tasks:[StudyTask] = [])->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,current==session,!current.isRunning,
              currentDraft==draft,draft.taskSelection.permits(tasks:tasks),
              confirmed || !requiresConfirmation(at:now) else {return false}
        switch draft.destination {
        case .program:return true
        case .single(let single):return single.permits(at:now)
        case .ticket(let ticket):
            return ticket.normalized==ticket && tickets.first(where:{$0.id==ticket.id})==ticket
        case .route(let route):
            return route.isValid && route.goal==draft.intention
        }
    }
}

/// A reusable, local departure ticket. Saving a ticket never starts time or sound.
struct FocusTicket: Codable, Equatable, Identifiable {
    static let maximumCount = 6
    let id: UUID
    let title: String
    let minutes: Int
    let goal: String

    init?(id: UUID = UUID(), title: String, minutes: Int, goal: String) {
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, (1...240).contains(minutes) else { return nil }
        self.id = id
        self.title = String(name.prefix(24))
        self.minutes = minutes
        self.goal = FocusProgram.cleanedIntention(goal) ?? ""
    }

    var normalized: FocusTicket? {
        FocusTicket(id: id, title: title, minutes: minutes, goal: goal)
    }

    /// Decode older/corrupt local records defensively, retaining at most six
    /// distinct valid tickets in the original order.
    static func cleaned(_ tickets: [FocusTicket]) -> [FocusTicket] {
        var seen = Set<UUID>()
        return Array(tickets.compactMap { $0.normalized }
            .filter { seen.insert($0.id).inserted }.prefix(maximumCount))
    }

    static func upsert(_ ticket: FocusTicket, into tickets: inout [FocusTicket]) -> Bool {
        guard let valid = ticket.normalized else { return false }
        if let index = tickets.firstIndex(where: { $0.id == valid.id }) {
            tickets[index] = valid
        } else {
            guard tickets.count < maximumCount else { return false }
            tickets.append(valid)
        }
        return true
    }

    /// One ticket represents one finite countdown, not an independent clock.
    /// Existing task selection and past records stay on the same FocusSession.
    @discardableResult func start(_ session: inout FocusSession, at now: Date) -> Bool {
        guard let valid=normalized,let single=FocusSingleDeparture(minutes:valid.minutes) else {return false}
        return single.start(&session,at:now)
    }
}

/// A saved multistation preparation, never a running timer, task link or
/// historical receipt. Separate from legacy single tickets so an older app
/// cannot misread a multi-stop plan as one countdown.
struct FocusRouteTicket:Codable,Equatable,Identifiable {
    static let maximumCount=3
    static let maximumStoredBytes=32*1024
    static let storageKey="focus.routeTickets.v1"
    let id:UUID
    let title:String
    let plan:FocusRoutePlan

    init?(id:UUID=UUID(),title:String,plan:FocusRoutePlan) {
        guard !title.unicodeScalars.contains(where:{
            CharacterSet.newlines.contains($0) || CharacterSet.controlCharacters.contains($0)
        }) else {return nil}
        let name=title.trimmingCharacters(in:.whitespaces)
        guard !name.isEmpty,name.count<=24,name.utf8.count<=192,plan.isValid else {return nil}
        self.id=id;self.title=name;self.plan=plan
    }
    var normalized:Self? {Self(id:id,title:title,plan:plan)}
    static func cleaned(_ values:[Self])->[Self] {
        var result:[Self]=[]
        for raw in values {
            guard let value=raw.normalized,
                  !result.contains(where:{$0.id==value.id || $0.plan==value.plan}) else {continue}
            result.append(value)
            if result.count==maximumCount {break}
        }
        return result
    }
    private struct Storage:Codable {
        let schemaVersion:Int
        let tickets:[FocusRouteTicket]
    }
    /// Fail closed on unknown/corrupt collections; never normalize and
    /// silently overwrite storage when a future or damaged value appears.
    static func decodedStorage(_ data:Data)->[Self]? {
        guard data.count<=maximumStoredBytes,
              let envelope=try? JSONDecoder().decode(Storage.self,from:data),
              envelope.schemaVersion==1,cleaned(envelope.tickets)==envelope.tickets else {return nil}
        return envelope.tickets
    }
    static func encodedStorage(_ values:[Self])->Data? {
        guard cleaned(values)==values,
              let data=try? JSONEncoder().encode(Storage(schemaVersion:1,tickets:values)),
              data.count<=maximumStoredBytes else {return nil}
        return data
    }
    static func adding(_ ticket:Self,to current:[Self])->[Self]? {
        guard cleaned(current)==current,current.count<maximumCount,ticket.normalized==ticket,
              !current.contains(where:{$0.id==ticket.id || $0.plan==ticket.plan}) else {return nil}
        return current+[ticket]
    }
    static func removing(_ ticket:Self,from current:[Self])->[Self]? {
        guard cleaned(current)==current,current.first(where:{$0.id==ticket.id})==ticket else {return nil}
        return current.filter{$0.id != ticket.id}
    }
}

/// An explicit preview belongs to the exact prepared draft and current
/// local collection. The preview never carries a previously linked task
/// into a new route; the destination is copied only after user confirmation.
struct FocusRouteTicketIntent:Equatable {
    enum Choice:Equatable {case save(FocusRoutePlan),reuse(FocusRouteTicket)}
    let choice:Choice
    let session:FocusSession
    let arrival:FocusArrivalSnapshot?
    let draft:FocusDepartureDraft
    let tickets:[FocusRouteTicket]

    init?(choice:Choice,session:FocusSession,arrival:FocusArrivalSnapshot?,
          draft:FocusDepartureDraft,tickets:[FocusRouteTicket]) {
        guard !session.isRunning,FocusRouteTicket.cleaned(tickets)==tickets else {return nil}
        switch choice {
        case .save(let plan):
            guard plan.isValid,draft.destination == .route(plan),draft.intention==plan.goal,
                  tickets.count<FocusRouteTicket.maximumCount,
                  !tickets.contains(where:{$0.plan==plan}) else {return nil}
        case .reuse(let ticket):
            guard ticket.normalized==ticket,tickets.first(where:{$0.id==ticket.id})==ticket else {return nil}
        }
        self.choice=choice;self.session=session;self.arrival=arrival;self.draft=draft;self.tickets=tickets
    }
    var plan:FocusRoutePlan {
        switch choice {case .save(let plan):return plan;case .reuse(let ticket):return ticket.plan}
    }
    func matches(current:FocusSession,arrival:FocusArrivalSnapshot?,draft:FocusDepartureDraft?,
                 tickets:[FocusRouteTicket])->Bool {
        current==session && !current.isRunning && arrival==self.arrival &&
            draft==self.draft && tickets==self.tickets
    }
    /// The explicit recall always creates an unlinked local preparation.
    /// Existing sound/fullscreen choices are retained, but no time starts.
    func recalledDraft()->FocusDepartureDraft? {
        guard case .reuse(let ticket)=choice else {return nil}
        return FocusDepartureDraft(destination:.route(ticket.plan),intention:ticket.plan.goal,
            withSound:draft.withSound,enterImmersive:draft.enterImmersive,taskSelection:.unlinked)
    }
}

/// The genuinely completed current route may be saved as its final
/// *plan*, not a reconstruction from actual elapsed legs. The ticket
/// contains neither its receipt nor history/task association.
struct CompletedRoutePlanTicketIntent:Equatable {
    private let session:FocusSession
    private let receipt:FocusCompletedRouteReceipt
    let originalTickets:[FocusRouteTicket]
    let ticket:FocusRouteTicket

    init?(session:FocusSession,arrival:FocusArrivalSnapshot?,receipt:FocusCompletedRouteReceipt,
          tickets:[FocusRouteTicket],id:UUID=UUID()) {
        guard receipt.matches(session:session,arrival:arrival),
              let route=session.activeRoute,route.isValid,route.isLast,
              route.plan.goal==receipt.goal,receipt.stations==route.plan.studyMinutes.count,
              FocusRouteTicket.cleaned(tickets)==tickets else {return nil}
        let title=FocusRouteTicket(id:id,title:route.plan.goal,plan:route.plan)?.title ?? "本程旅票"
        guard let ticket=FocusRouteTicket(id:id,title:title,plan:route.plan),
              FocusRouteTicket.adding(ticket,to:tickets) != nil else {return nil}
        self.session=session;self.receipt=receipt;self.originalTickets=tickets;self.ticket=ticket
    }
    var plan:FocusRoutePlan {ticket.plan}
    private func matches(current:FocusSession,arrival:FocusArrivalSnapshot?,completed:FocusCompletedRouteReceipt?)->Bool {
        current==session && completed==receipt && receipt.matches(session:current,arrival:arrival) &&
            current.activeRoute?.plan==ticket.plan
    }
    func savedCollection(current:FocusSession,arrival:FocusArrivalSnapshot?,completed:FocusCompletedRouteReceipt?,
                         tickets:[FocusRouteTicket])->[FocusRouteTicket]? {
        guard matches(current:current,arrival:arrival,completed:completed),tickets==originalTickets else {return nil}
        return FocusRouteTicket.adding(ticket,to:tickets)
    }
    func undoneCollection(current:FocusSession,arrival:FocusArrivalSnapshot?,completed:FocusCompletedRouteReceipt?,
                          tickets:[FocusRouteTicket])->[FocusRouteTicket]? {
        guard matches(current:current,arrival:arrival,completed:completed),tickets==originalTickets+[ticket],
              FocusRouteTicket.removing(ticket,from:tickets)==originalTickets else {return nil}
        return originalTickets
    }
}

/// A finite itinerary, not a second timer. Each study station is followed by
/// an optional timed stop, except the final destination.
struct FocusRoutePlan: Codable, Equatable {
    let goal: String
    let studyMinutes: [Int]
    let stopMinutes: Int
    // Optional for old local Codable plans. Names are private preparation
    // context, not new segments, task attribution, or time records.
    let stationNames:[String]?
    static let stationNameLimit=24

    private static func normalizedStationNames(_ names:[String]?,count:Int)->[String]? {
        guard let names,names.count==count else {return nil}
        var result:[String]=[]
        for raw in names {
            // Reject internal line breaks and control characters, including
            // oversized combining sequences, rather than truncating content.
            guard !raw.unicodeScalars.contains(where:{CharacterSet.newlines.contains($0) || CharacterSet.controlCharacters.contains($0)}) else {return nil}
            let name=raw.trimmingCharacters(in:.whitespaces)
            guard name.count<=stationNameLimit,name.utf8.count<=192 else {return nil}
            result.append(name)
        }
        return result
    }

    init?(goal: String, studyMinutes: [Int], stopMinutes: Int,stationNames:[String]?=nil) {
        guard (2...4).contains(studyMinutes.count),
              studyMinutes.allSatisfy({ (1...180).contains($0) }),
              (0...30).contains(stopMinutes) else { return nil }
        self.goal = FocusProgram.cleanedIntention(goal) ?? ""
        self.studyMinutes = studyMinutes
        self.stopMinutes = stopMinutes
        if let stationNames {
            guard let names=Self.normalizedStationNames(stationNames,count:studyMinutes.count) else {return nil}
            self.stationNames=names.allSatisfy(\.isEmpty) ? nil:names
        } else {self.stationNames=nil}
    }

    func stationName(at number:Int)->String? {
        guard number>0,number<=studyMinutes.count,let stationNames,stationNames.count==studyMinutes.count else {return nil}
        let name=stationNames[number-1]
        return name.isEmpty ? nil:name
    }

    var isValid: Bool {
        guard let checked = FocusRoutePlan(goal: goal, studyMinutes: studyMinutes, stopMinutes: stopMinutes,stationNames:stationNames) else { return false }
        return checked == self
    }

    struct Segment: Equatable {
        let station: Int
        let minutes: Int
        let isStop: Bool
    }

    var segments: [Segment] {
        // Decoded external data is validated before being used.
        guard (2...4).contains(studyMinutes.count),
              studyMinutes.allSatisfy({ (1...180).contains($0) }),
              (0...30).contains(stopMinutes) else { return [] }
        return studyMinutes.enumerated().flatMap { index, minutes -> [Segment] in
            let study = Segment(station: index + 1, minutes: minutes, isStop: false)
            if index < studyMinutes.count - 1, stopMinutes > 0 {
                return [study, Segment(station: index + 1, minutes: stopMinutes, isStop: true)]
            }
            return [study]
        }
    }

    var totalMinutes: Int { segments.reduce(0) { $0 + $1.minutes } }
    /// Actual chronological positions of the study-station ends, including
    /// the time allocated to earlier stopovers.
    var checkpointPositions: [Double] {
        guard totalMinutes > 0 else { return [0,1] }
        var result: [Double] = [0]
        var elapsed = 0
        for segment in segments {
            elapsed += segment.minutes
            if !segment.isStop { result.append(Double(elapsed) / Double(totalMinutes)) }
        }
        return result
    }

}

/// A fixed, explicitly chosen time budget. Never discard a wall-clock
/// reference to create a misleading promise of an absolute arrival.
struct FocusBudgetRouteIntent:Equatable {
    let session:FocusSession
    let arrival:FocusArrivalSnapshot?
    let draft:FocusDepartureDraft
    let plan:FocusRoutePlan

    init?(session:FocusSession,arrival:FocusArrivalSnapshot?,draft:FocusDepartureDraft) {
        guard !session.isRunning,case .single(let source)=draft.destination,
              source.arrivalReference==nil,(20...120).contains(source.minutes) else {return nil}
        let count=source.minutes<=55 ? 2:3
        let rest=count==2 ? 3:5
        let study=source.minutes-rest*(count-1)
        guard let plan=FocusRoutePlan(goal:draft.intention,
            studyMinutes:(0..<count).map{study/count+($0<study%count ? 1:0)},stopMinutes:rest),
            plan.totalMinutes==source.minutes else {return nil}
        self.session=session;self.arrival=arrival;self.draft=draft;self.plan=plan
    }

    var preparedDraft:FocusDepartureDraft {
        FocusDepartureDraft(destination:.route(plan),intention:draft.intention,withSound:draft.withSound,
            enterImmersive:draft.enterImmersive,taskSelection:draft.taskSelection)
    }
    var reviewLabel:String {
        plan.segments.map{($0.isStop ? "停靠 ":"专注 ")+String($0.minutes)+" 分钟"}.joined(separator:" · ")
    }

    func mayAdopt(current:FocusSession,arrival:FocusArrivalSnapshot?,draft:FocusDepartureDraft?,
                  tasks:[StudyTask])->Bool {
        current==session && !current.isRunning && arrival==self.arrival && draft==self.draft &&
            self.draft.taskSelection.permits(tasks:tasks)
    }
    func mayRestore(current:FocusSession,arrival:FocusArrivalSnapshot?,draft:FocusDepartureDraft?,
                    tasks:[StudyTask])->Bool {
        current==session && !current.isRunning && arrival==self.arrival && draft==preparedDraft &&
            self.draft.taskSelection.permits(tasks:tasks)
    }
}

/// Planning-only arithmetic, not a timer or predicted running deadline.
/// No completed record is created by this estimate. Waiting or pausing may
/// make the actual arrival later and every real leg still requires the
/// original explicit continuation action.
struct FocusRoutePlanningSummary:Equatable {
    let studyMinutes:Int
    let stopMinutes:Int
    let totalMinutes:Int
    let referenceDeparture:Date
    let earliestArrival:Date

    init?(plan:FocusRoutePlan,referenceDeparture:Date) {
        guard plan.isValid,referenceDeparture.timeIntervalSinceReferenceDate.isFinite else {return nil}
        let segments=plan.segments
        studyMinutes=segments.filter{!$0.isStop}.reduce(0){$0+$1.minutes}
        stopMinutes=segments.filter{$0.isStop}.reduce(0){$0+$1.minutes}
        totalMinutes=studyMinutes+stopMinutes
        self.referenceDeparture=referenceDeparture
        let arrival=referenceDeparture.addingTimeInterval(Double(totalMinutes*60))
        guard arrival.timeIntervalSinceReferenceDate.isFinite else {return nil}
        earliestArrival=arrival
    }
    func conditionalArrivalLabel(calendar:Calendar = .current)->String {
        let from=referenceDeparture.formatted(.dateTime.month().day().hour().minute())
        let to=calendar.isDate(earliestArrival,inSameDayAs:referenceDeparture)
            ? earliestArrival.formatted(.dateTime.hour().minute())
            : earliestArrival.formatted(.dateTime.month().day().hour().minute())
        return "若 \(from) 出发，且每段结束即手动续程，最早约 \(to) 抵达。"
    }
}

struct FocusRouteState: Codable, Equatable {
    private(set) var plan: FocusRoutePlan
    private(set) var segmentIndex = 0
    // Optional for legacy Codable snapshots. At most three prior actual
    // stop legs, with their real elapsed seconds (never learning history).
    private(set) var shortenedStopSeconds: [Int: TimeInterval]?

    init(plan: FocusRoutePlan) { self.plan = plan }

    var current: FocusRoutePlan.Segment? {
        let segments = plan.segments
        guard segments.indices.contains(segmentIndex) else { return nil }
        return segments[segmentIndex]
    }
    var next: FocusRoutePlan.Segment? {
        let segments = plan.segments
        guard segmentIndex >= 0, segmentIndex < segments.count - 1 else { return nil }
        return segments[segmentIndex + 1]
    }
    var isValid: Bool {
        guard plan.isValid,current != nil else {return false}
        let parts=plan.segments
        let shortened=shortenedStopSeconds ?? [:]
        guard shortened.count<=3 else {return false}
        return shortened.allSatisfy { index, seconds in
            parts.indices.contains(index) && index<segmentIndex && parts[index].isStop &&
                seconds.isFinite && seconds>=0 && seconds<Double(parts[index].minutes*60)
        }
    }
    /// In the existing two-study encoded plan the scalar describes exactly
    /// one stop. Never rewrite a three/four-station shared stop duration.
    mutating func replaceOnlyUpcomingStop(minutes:Int)->Bool {
        guard isValid,segmentIndex==0,plan.studyMinutes.count==2,
              current?.isStop==false,let next,next.isStop,
              (1...30).contains(minutes),minutes != next.minutes,
              let changed=FocusRoutePlan(goal:plan.goal,studyMinutes:plan.studyMinutes,
                                        stopMinutes:minutes,stationNames:plan.stationNames),
              changed.segments.count==plan.segments.count,
              changed.segments.first==current else {return false}
        var replacement=self
        replacement.plan=changed
        guard replacement.isValid else {return false}
        self=replacement
        return true
    }

    /// Preserve the active segment and every completed/other future leg.
    /// The encoded plan shape is unchanged; only its one not-yet-started
    /// study duration differs. Saved departure templates are separate.
    mutating func replaceUpcomingStudy(station:Int,minutes:Int)->Bool {
        guard isValid,let current,let next,!next.isStop,next.station==station,
              (1...180).contains(minutes),minutes != next.minutes,
              plan.studyMinutes.indices.contains(station-1) else {return false}
        var durations=plan.studyMinutes
        durations[station-1]=minutes
        guard let changed=FocusRoutePlan(goal:plan.goal,studyMinutes:durations,
                                         stopMinutes:plan.stopMinutes,stationNames:plan.stationNames),
              changed.segments[segmentIndex]==current else {return false}
        var replacement=self
        replacement.plan=changed
        guard replacement.isValid else {return false}
        self=replacement
        return true
    }
    /// Only the two untouched, explicitly named studies after the first
    /// stop. Move their complete plan entries, never the preceding record.
    mutating func swapUpcomingNamedStudies()->Bool {
        guard isValid,segmentIndex==1,current?.isStop==true,current?.station==1,
              plan.studyMinutes.count==3,var names=plan.stationNames,
              names.count==3,!names[1].isEmpty,!names[2].isEmpty,names[1] != names[2] else {return false}
        var minutes=plan.studyMinutes
        names.swapAt(1,2);minutes.swapAt(1,2)
        guard let changed=FocusRoutePlan(goal:plan.goal,studyMinutes:minutes,stopMinutes:plan.stopMinutes,stationNames:names),
              changed.totalMinutes==plan.totalMinutes,
              changed.segments.prefix(2).elementsEqual(plan.segments.prefix(2)) else {return false}
        var replacement=self
        replacement.plan=changed
        guard replacement.isValid else {return false}
        self=replacement
        return true
    }
    func actualShortenedStop(at index:Int)->TimeInterval? {shortenedStopSeconds?[index]}
    var isLast: Bool { current != nil && next == nil }
    var stationLabel: String {
        guard let current else { return "" }
        let position=current.isStop ? "第 \(current.station) 站 · 中途停靠" :
            "第 \(current.station) / \(plan.studyMinutes.count) 站"
        return position+(plan.stationName(at:current.station).map {" · "+$0} ?? "")
    }
    var nextLabel: String {
        guard let next else { return "再次出发" }
        return next.isStop ? "开始停靠" : "驶向下一站"
    }
    mutating func advanceOrRestart() {
        if next != nil { segmentIndex += 1 }
        else { segmentIndex = 0;shortenedStopSeconds=nil }
    }
    /// Only the current stop may be shortened; preserve the plan itself and
    /// actual elapsed stop seconds. The caller owns actual study start.
    mutating func advanceAfterShortenedStop(elapsed:TimeInterval)->Bool {
        guard isValid,let current,current.isStop,let next,!next.isStop,
              elapsed.isFinite,elapsed>=0,elapsed<Double(current.minutes*60) else {return false}
        var shortened=shortenedStopSeconds ?? [:]
        shortened[segmentIndex]=elapsed
        shortenedStopSeconds=shortened
        segmentIndex+=1
        return true
    }
    /// Planned route position, not total time spent. A shortened stop moves
    /// to the next station; its unspent portion stays unfilled in the rail.
    func progress(elapsed: TimeInterval) -> Double {
        let parts = plan.segments
        guard let current, parts.indices.contains(segmentIndex), plan.totalMinutes > 0 else { return 0 }
        let completed = parts.prefix(segmentIndex).reduce(0) { $0 + $1.minutes * 60 }
        return min(1, (Double(completed) + min(max(0, elapsed), Double(current.minutes * 60))) / Double(plan.totalMinutes * 60))
    }
}

/// A truthful route diagram: planned segment proportions, and completed/
/// current/future state from the existing route index and reconciliation.
struct FocusRoutePresentation:Equatable {
    enum LegKind:Equatable {case study,stop}
    enum LegState:Equatable {
        case completed,shortened,current,future
        var accessibleTitle:String {
            switch self {
            case .completed: return "已完成"
            case .shortened: return "提前结束"
            case .current: return "当前"
            case .future: return "未开始"
            }
        }
    }
    struct Leg:Identifiable,Equatable {
        let id:Int
        let station:Int?
        let kind:LegKind
        let state:LegState
        let start:Double
        let end:Double
        let plannedMinutes:Int?
        var shortenedSeconds:TimeInterval?=nil
        var stationName:String?=nil
        var title:String {
            if state == .shortened {return "短停"}
            return kind == .stop ? "停靠":station.map {"\($0)站"} ?? "专注"
        }
        /// The route's marker may advance beyond an early stop, but the
        /// discarded planned time is never painted as its actual filled leg.
        func filledEnd(at progress:Double)->Double {
            let position=min(end,max(start,progress))
            guard state == .shortened,let seconds=shortenedSeconds,let plannedMinutes,plannedMinutes>0 else {return position}
            let fraction=min(1,max(0,seconds/Double(plannedMinutes*60)))
            return min(position,start+(end-start)*fraction)
        }
        var fullTitle:String {
            guard let station else {return title}
            let position=kind == .stop ? "第\(station)站停靠":"第\(station)站"
            return position+(stationName.map {" · "+$0} ?? "")
        }
        var plannedLabel:String {plannedMinutes.map {"计划 \($0) 分钟"} ?? ""}
    }
    /// The compact reading is always anchored at the actual route index,
    /// even when that station has ended and is waiting for an explicit action.
    struct Glance:Equatable {
        let current:Leg
        let next:Leg?
        let terminalArrived:Bool
        let stationCount:Int
        var currentTitle:String {
            if terminalArrived {return "已抵达 · "+current.fullTitle}
            if current.state == .completed {return current.fullTitle+"完成"}
            return current.fullTitle
        }
        var currentDetail:String {
            terminalArrived ? "全程 \(stationCount) 站已完成":current.plannedLabel
        }
        var nextTitle:String? {
            if let next {return "接下来 · "+next.fullTitle}
            return terminalArrived ? nil:"本段完成即抵达"
        }
        var nextDetail:String? {next?.plannedLabel}

        /// Compact visual itinerary describes each actual station only once.
        /// Full accessible wording and planned durations remain unchanged.
        var compactCurrentTitle:String {
            guard let station=current.station else {return currentTitle}
            let name=current.stationName.map {" · "+$0} ?? ""
            if terminalArrived {return "第\(station)/\(stationCount)站 · 已抵达"+name}
            let position=current.kind == .stop ? "第\(station)站停靠":"第\(station)/\(stationCount)站"
            return (current.state == .completed ? position+"完成":position)+name
        }
        var compactCurrentDetail:String {
            if terminalArrived {return "全程\(stationCount)站完成"}
            return current.plannedMinutes.map {"计划\($0)分"} ?? currentDetail
        }
        var compactNextTitle:String? {
            guard let next else {return terminalArrived ? nil:"本段完成即抵达"}
            if next.kind == .stop {return "下一步 · 停靠"}
            if let station=next.station {return "下一站 · 第\(station)站"+(next.stationName.map {" · "+$0} ?? "")}
            return nextTitle
        }
        var compactNextDetail:String? {next?.plannedMinutes.map {"计划\($0)分"}}
        var accessibleSummary:String {
            [currentTitle,currentDetail,nextTitle,nextDetail].compactMap{$0}.filter{!$0.isEmpty}.joined(separator:"，")
        }
    }
    let legs:[Leg]
    let hasStations:Bool
    let isRest:Bool
    let isRunning:Bool
    let isFinished:Bool
    let isPaused:Bool
    let stationIndex:Int?
    var hasShortenedStop:Bool {legs.contains{$0.state == .shortened}}
    var hasNamedStations:Bool {legs.contains{$0.stationName != nil}}
    private let actualLegIndex:Int?
    var glance:Glance? {
        guard hasStations,let index=actualLegIndex,legs.indices.contains(index) else {return nil}
        let current=legs[index]
        let next=legs.indices.contains(index+1) ? legs[index+1]:nil
        return Glance(current:current,next:next,terminalArrived:isFinished && next == nil,
                      stationCount:legs.filter{$0.kind == .study}.count)
    }

    init(session:FocusSession) {
        isRunning=session.isRunning
        isFinished=session.finishedCountdown
        isPaused = !session.isRunning && session.elapsed>0 && !session.finishedCountdown
        isRest = !session.isStudyPhase
        if let route=session.activeRoute,route.isValid,let current=route.current {
            hasStations=true
            stationIndex=current.station
            actualLegIndex=route.segmentIndex
            let total=Double(route.plan.totalMinutes)
            var elapsed=0.0
            legs=route.plan.segments.enumerated().map { index, segment in
                let start=elapsed/total
                elapsed += Double(segment.minutes)
                let shortened=route.actualShortenedStop(at:index)
                let state:LegState=shortened != nil ? .shortened:
                    (index<route.segmentIndex || (index==route.segmentIndex && session.finishedCountdown)
                     ? .completed:(index==route.segmentIndex ? .current:.future))
                return Leg(id:index,station:segment.station,kind:segment.isStop ? .stop:.study,
                           state:state,start:start,end:min(1,elapsed/total),plannedMinutes:segment.minutes,
                           shortenedSeconds:shortened,stationName:route.plan.stationName(at:segment.station))
            }
        } else {
            hasStations=false;stationIndex=nil;actualLegIndex=nil
            legs=session.mode == .stopwatch ? []:[
                .init(id:0,station:nil,kind:session.isStudyPhase ? .study:.stop,
                      state:session.finishedCountdown ? .completed:.current,start:0,end:1,plannedMinutes:nil)
            ]
        }
    }

    func statusTitle(stage:FocusJourney.Stage)->String {
        if hasStations {
            if isRest {
                if isFinished {return "停靠完成"}
                if isPaused {return "停靠暂停"}
                return isRunning ? "停靠休息":"准备停靠"
            }
            if isFinished && stage != .arrived {return "本站已完成"}
        } else if isRest {
            if isPaused {return "休息暂停"}
            return isRunning ? "休息中":"准备休息"
        }
        return stage.rawValue
    }
    func statusSymbol(stage:FocusJourney.Stage)->String {
        if stage == .arrived || (hasStations && isFinished) {return "checkmark.circle.fill"}
        if isPaused {return "pause.fill"}
        if isRest {return "cup.and.saucer.fill"}
        switch stage {
        case .ready: return "location.circle"
        case .traveling: return "tram.fill"
        case .paused: return "pause.fill"
        case .free: return "infinity"
        case .stopover: return "cup.and.saucer.fill"
        case .arrived: return "checkmark.circle.fill"
        }
    }
    var startTitle:String {hasStations || !isRest ? "起点":"休息开始"}
    var endTitle:String {hasStations ? "终点":(isRest ? "下一轮":"本段终点")}
    var accessibilityStops:String {
        guard hasStations else {return ""}
        return legs.map { leg in
            let position=leg.kind == .stop ? "第\(leg.station ?? 0)站后停靠":leg.title
            let label=position+(leg.stationName.map {" · "+$0} ?? "")
            if leg.state == .shortened,let seconds=leg.shortenedSeconds,let planned=leg.plannedMinutes {
                return label+"提前结束（实际停靠 "+TimerAccessibilityText.duration(seconds:Int(seconds.rounded(.down)))+"，计划 \(planned) 分钟）"
            }
            return label+leg.state.accessibleTitle
        }.joined(separator:"，")
    }
}

/// A one-time, read-only receipt of the route still ahead. No additional
/// time source, persistence, learning history or automatic continuation.
struct FocusRouteRemainingSnapshot:Equatable {
    enum Phase:Equatable {
        case running,paused,waiting,arrived
        var title:String {
            switch self {
            case .running:return "正在旅途"
            case .paused:return "本段暂停"
            case .waiting:return "等待手动续程"
            case .arrived:return "已抵达"
            }
        }
    }
    let reference:Date
    let phase:Phase
    let goal:String
    let legs:[FocusRoutePresentation.Leg]
    let currentIndex:Int
    let currentRemaining:TimeInterval
    let studyRemaining:TimeInterval
    let stopRemaining:TimeInterval
    let conditionalArrival:Date?
    private let original:FocusSession

    private static func reading(session:FocusSession,at now:Date)
        ->(route:FocusRouteState,phase:Phase,remaining:TimeInterval)? {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .countdown,
              let route=session.activeRoute,route.isValid,let current=route.current,
              session.duration==Double(current.minutes*60),session.elapsed.isFinite,session.elapsed>=0 else {return nil}
        if session.finishedCountdown {
            guard !session.isRunning,session.elapsed==session.duration else {return nil}
            return (route,route.isLast ? .arrived:.waiting,0)
        }
        if let started=session.startedAt {
            guard started.timeIntervalSinceReferenceDate.isFinite,started<=now,
                  let deadline=session.deadline,deadline.timeIntervalSinceReferenceDate.isFinite,
                  deadline>now,session.elapsed<session.duration else {return nil}
            let remaining=deadline.timeIntervalSince(now)
            guard remaining.isFinite,remaining>0,remaining<=session.duration else {return nil}
            return (route,.running,remaining)
        }
        guard session.elapsed>0,session.elapsed<session.duration else {return nil}
        return (route,.paused,session.duration-session.elapsed)
    }

    static func canOpen(session:FocusSession,at now:Date)->Bool {
        reading(session:session,at:now) != nil
    }

    init?(session:FocusSession,at now:Date) {
        guard let reading=Self.reading(session:session,at:now),
              let current=reading.route.current else {return nil}
        let route=reading.route
        let future=route.plan.segments.dropFirst(route.segmentIndex+1)
        let futureStudy=Double(future.filter{!$0.isStop}.reduce(0){$0+$1.minutes}*60)
        let futureStop=Double(future.filter{$0.isStop}.reduce(0){$0+$1.minutes}*60)
        reference=now;phase=reading.phase;goal=route.plan.goal
        legs=FocusRoutePresentation(session:session).legs
        currentIndex=route.segmentIndex;currentRemaining=reading.remaining
        studyRemaining=futureStudy+(current.isStop ? 0:reading.remaining)
        stopRemaining=futureStop+(current.isStop ? reading.remaining:0)
        if reading.phase == .running,let deadline=session.deadline {
            let arrival=deadline.addingTimeInterval(futureStudy+futureStop)
            guard arrival.timeIntervalSinceReferenceDate.isFinite else {return nil}
            conditionalArrival=arrival
        } else {conditionalArrival=nil}
        original=session
    }

    func matches(current:FocusSession)->Bool {current==original}
    // Durations are bounded by the validated 2–4 station plan. Only the
    // current fractional second rounds upward; no duration is guessed.
    static func duration(_ seconds:TimeInterval)->String {
        guard seconds.isFinite,seconds>=0,seconds<=Double((4*180+3*30)*60) else {return "未知"}
        return TimerAccessibilityText.duration(seconds:Int(seconds.rounded(.up)))
    }

    func conditionalArrivalLabel(calendar:Calendar = .current)->String? {
        guard let arrival=conditionalArrival else {return nil}
        let time=calendar.isDate(arrival,inSameDayAs:reference) ?
            arrival.formatted(.dateTime.hour().minute().second()):
            arrival.formatted(.dateTime.month().day().hour().minute().second())
        return "若余下每段结束即手动续程、不额外等待或暂停，条件最早 "+time+" 抵达。"
    }
}

/// A calm visual/readout signal derived only from the actual timer and
/// route state. Never changes the true phase, planned position or history.
enum FocusJourneySignal:Equatable {
    case normal,resting,waiting,paused,arrived
    var prefersStationGlance:Bool {self == .resting || self == .waiting || self == .paused}

    static func resolve(stage:FocusJourney.Stage,presentation:FocusRoutePresentation)->Self {
        if stage == .arrived {return .arrived}
        if presentation.isPaused || stage == .paused {return .paused}
        if presentation.hasStations && presentation.isFinished {return .waiting}
        if presentation.isRest {return presentation.isRunning ? .resting:.waiting}
        return .normal
    }

    func title(_ original:String,hasStations:Bool,isRest:Bool,isFinished:Bool)->String {
        // Explicit manual continuation is not the same as a moving train
        // or a running rest. Preserve the existing actual terminal receipt.
        if self == .waiting && hasStations && isFinished {
            return isRest ? "停靠完成 · 待续程":"本站已完成 · 待续程"
        }
        return original
    }
}

/// A quiet final approach to the real single countdown endpoint.
enum FocusArrivalApproachPhase: Equatable {
    case hidden, ordinary, approaching

    static func resolve(session:FocusSession,at now:Date,eligible:Bool)->Self {
        guard eligible,session.mode == .countdown,session.activeRoute==nil,
              session.isStudyPhase,session.isRunning,!session.finishedCountdown,
              let deadline=session.deadline,deadline>now else {return .hidden}
        let remaining=deadline.timeIntervalSince(now)
        guard remaining.isFinite,remaining>0 else {return .hidden}
        return remaining<=15 ? .approaching:.ordinary
    }
}

/// Read-only projection: the trip is the existing timer, not a second clock.
struct FocusJourney: Equatable {
    enum Stage: String, Equatable {
        case ready = "准备出发"
        case traveling = "正在途中"
        case paused = "旅途暂停"
        case arrived = "已抵达"
        case stopover = "中途停靠"
        case free = "自由旅程"
    }
    let stage: Stage
    let destination: String
    let progress: Double?
    let remainingSeconds: Int?
    let endpoint:JourneyEndpoint?
    let checkpointPositions: [Double]
    let routePresentation:FocusRoutePresentation
    var statusTitle:String {routePresentation.statusTitle(stage:stage)}
    var statusSymbol:String {routePresentation.statusSymbol(stage:stage)}
    var signal:FocusJourneySignal {.resolve(stage:stage,presentation:routePresentation)}
    var momentTitle:String {
        signal.title(statusTitle,hasStations:routePresentation.hasStations,
                     isRest:routePresentation.isRest,isFinished:routePresentation.isFinished)
    }
    init(session: FocusSession, intention: String?, taskTitle: String?, at now: Date) {
        routePresentation=FocusRoutePresentation(session:session)
        endpoint=JourneyEndpoint.focus(session)
        checkpointPositions = session.activeRoute?.plan.checkpointPositions ?? [0,0.5,1]
        let goal = [intention,taskTitle].compactMap { $0.flatMap(FocusProgram.cleanedIntention) }.first
        if let route = session.activeRoute, let current = route.current, route.isValid {
            progress = route.progress(elapsed: session.elapsedAt(now))
            remainingSeconds = session.displaySeconds(at: now)
            destination = FocusProgram.cleanedIntention(route.plan.goal) ?? goal ?? "完成本次旅途"
            if session.finishedCountdown && route.isLast { stage = .arrived }
            else if current.isStop || session.finishedCountdown { stage = .stopover }
            else if session.isRunning { stage = .traveling }
            else if session.elapsedAt(now) > 0 { stage = .paused }
            else { stage = .ready }
        } else if session.mode == .stopwatch {
            stage = session.isRunning || session.elapsedAt(now) == 0 ? .free : .paused
            destination = goal ?? "随心专注"
            progress = nil
            remainingSeconds = nil
        } else {
            progress = session.progress(at:now)
            remainingSeconds = session.displaySeconds(at:now)
            if session.mode == .pomodoro && session.phase != .focus {
                stage = .stopover
                destination = "下一段专注"
            } else {
                destination = goal ?? "完成本段专注"
                if session.finishedCountdown { stage = .arrived }
                else if session.isRunning { stage = .traveling }
                else if session.elapsedAt(now) > 0 { stage = .paused }
                else { stage = .ready }
            }
        }
    }
}

/// Ephemeral presentation of one actual, naturally reconciled phase.
/// It never starts a clock, changes a task, or contributes to history.
/// A static, explicitly opted-in compact ticket after a genuine natural
/// nonterminal route boundary. The original session/deadline/receipt own
/// every fact; there is no new timer or persisted route state.
struct FocusGlanceRouteWaiting:Equatable {
    let session:FocusSession
    let arrival:FocusArrivalSnapshot
    let primary:FocusPrimaryControlIntent
    let next:FocusRoutePlan.Segment
    let nextTitle:String

    init?(before:FocusSession,current:FocusSession,arrival:FocusArrivalSnapshot?,at now:Date) {
        guard now.timeIntervalSinceReferenceDate.isFinite,before.isRunning,before.mode == .countdown,
              let deadline=before.deadline,deadline.timeIntervalSinceReferenceDate.isFinite,deadline<=now,
              let route=before.activeRoute,route.isValid,let leg=route.current,let next=route.next,
              let arrival,arrival.kind == (leg.isStop ? .routeStop:.routeStudy),
              arrival.completedAt==deadline,arrival.isCurrent(for:current),
              current.finishedCountdown,!current.isRunning,current.activeRoute==route else {return nil}
        // Compare the entire actual natural reconciliation, including the
        // recorded study interval or the actual excluded stopover.
        var expected=before
        guard expected.advanceIfDue(at:now,inForeground:false),expected==current else {return nil}
        let primary=FocusPrimaryControlIntent(session:current)
        guard primary.action == (next.isStop ? .nextStop:.nextStudy),
              primary.permits(current:current,at:now) else {return nil}
        self.session=current;self.arrival=arrival;self.primary=primary;self.next=next
        let station="第 \(next.station) 站"
        let name=route.plan.stationName(at:next.station).map {station+" · "+$0} ?? station
        nextTitle=next.isStop ? name+" · 停靠":name
    }
}

struct FocusArrivalSnapshot: Equatable {
    enum Kind: String, Equatable {
        case countdown, routeStudy, routeStop, routeFinal, pomodoroStudy, pomodoroRest
        var title: String {
            switch self {
            case .countdown: return "本段抵达"
            case .routeStudy: return "本站完成"
            case .routeStop: return "停靠结束"
            case .routeFinal: return "旅途抵达"
            case .pomodoroStudy: return "专注完成"
            case .pomodoroRest: return "休息结束"
            }
        }
        var isStudy: Bool {self != .routeStop && self != .pomodoroRest}
        var isTerminal: Bool {self == .countdown || self == .routeFinal}
    }

    let kind: Kind
    let completedAt: Date
    let durationSeconds: Int
    let destination: String
    // Ephemeral only: continuation must use the actual task and explicit
    // goal from arrival, not a newly selected/renamed/completed task.
    fileprivate let onwardTask:FocusDepartureTaskSelection?
    fileprivate let onwardGoal:String
    var focusSeconds: Int {kind.isStudy ? durationSeconds:0}
    /// The receipt carries one naturally completed phase, not a historical
    /// journey aggregate. Keep that scope explicit even on the final station.
    var durationScopeTitle:String {
        switch kind {
        case .routeStudy:return "本站专注"
        case .routeFinal:return "末站专注"
        case .routeStop:return "本次停靠"
        case .countdown,.pomodoroStudy:return "专注"
        case .pomodoroRest:return "休息"
        }
    }
    var displayTitle:String {
        switch kind {
        case .routeStudy: return route?.next?.isStop == true ? "本站完成，准备停靠":"本站完成，准备下一站"
        case .routeStop: return "停靠结束，准备下一站"
        case .pomodoroStudy: return phase == .longRest ? "专注完成，准备长休息":"专注完成，休息一下"
        case .pomodoroRest: return "休息结束，准备下一轮"
        default: return kind.title
        }
    }

    // Identifies the resulting timer presentation, not a new persisted state.
    private let mode: TimerMode
    private let phase: FocusPhase
    private var route: FocusRouteState?
    private let elapsed: TimeInterval
    private let startedAt: Date?
    private let finished: Bool
    private let resultingDuration: TimeInterval

    /// Called only after StudyStore's single real advanceIfDue succeeds.
    /// The transition checks also reject an unadvanced zero, early reset,
    /// manual skip, a corrupt route, or an unrelated replacement session.
    init?(before: FocusSession, after: FocusSession, at now: Date,
          intention: String?, taskTitle: String?) {
        guard before.isRunning,!before.finishedCountdown,before.mode != .stopwatch,
              let deadline=before.deadline,deadline <= now,
              before.duration.isFinite,(1...Double(240*60)).contains(before.duration),
              before.completedFocusSessions >= 0,before.completedFocusSessions < Int.max,
              before.mode == after.mode,before.activeRoute == after.activeRoute else {return nil}
        let resolved:Kind
        if let route=before.activeRoute {
            guard before.mode == .countdown,route.isValid,let current=route.current else {return nil}
            resolved=current.isStop ? .routeStop:(route.isLast ? .routeFinal:.routeStudy)
        } else if before.mode == .pomodoro {
            resolved=before.phase == .focus ? .pomodoroStudy:.pomodoroRest
        } else {resolved = .countdown}
        if before.mode == .countdown {
            guard !after.isRunning,after.finishedCountdown,after.phase == before.phase,
                  after.elapsed == before.duration,after.duration == before.duration else {return nil}
        } else {
            // A completed focus phase advances exactly one round. A genuine
            // rest advances to focus without changing study-round totals.
            guard !after.finishedCountdown,after.elapsed == 0,
                  !after.isRunning || after.startedAt == now else {return nil}
            if resolved == .pomodoroStudy {
                guard after.phase != .focus,
                      after.completedFocusSessions == before.completedFocusSessions + 1 else {return nil}
            } else {
                guard after.phase == .focus,
                      after.completedFocusSessions == before.completedFocusSessions else {return nil}
            }
        }
        kind=resolved
        completedAt=deadline
        durationSeconds=Int(before.duration)
        destination=resolved.isStudy
            ? FocusJourney(session:before,intention:intention,taskTitle:taskTitle,at:deadline).destination
            : (resolved == .routeStop ? "中途停靠":"番茄休息")
        if let id=before.selectedTaskID {
            if let title=taskTitle,!title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {
                onwardTask = .linked(id:id,title:title)
            } else {onwardTask=nil}
        } else {onwardTask = .unlinked}
        onwardGoal=before.activeRoute.flatMap {FocusProgram.cleanedIntention($0.plan.goal)} ??
            intention.flatMap(FocusProgram.cleanedIntention) ?? ""
        mode=after.mode;phase=after.phase;route=after.activeRoute
        elapsed=after.elapsed;startedAt=after.startedAt;finished=after.finishedCountdown
        resultingDuration=after.duration
    }

    func isCurrent(for session: FocusSession)->Bool {
        session.mode == mode && session.phase == phase && session.activeRoute == route &&
        session.elapsed == elapsed && session.startedAt == startedAt &&
        session.finishedCountdown == finished && session.duration == resultingDuration
    }

    func afterUpcomingStopAdjustment(before:FocusSession,after:FocusSession,
                                     request:FocusNextStopAdjustmentIntent,minutes:Int,at now:Date)->Self? {
        guard kind == .routeStudy,isCurrent(for:before) else {return nil}
        var exact=before
        guard exact.adjustNextStop(ifUnchanged:request,minutes:minutes,at:now),exact==after else {return nil}
        var retained=self
        retained.route=after.activeRoute
        return retained.isCurrent(for:after) ? retained:nil
    }

    /// Carry the original nonterminal receipt over the exact authorized
    /// next-study edit. No new completion or elapsed time is fabricated.
    func afterUpcomingStudyAdjustment(before:FocusSession,after:FocusSession,
                                      request:FocusNextStudyAdjustmentIntent,minutes:Int,at now:Date)->Self? {
        guard (kind == .routeStudy || kind == .routeStop),isCurrent(for:before) else {return nil}
        var exact=before
        guard exact.adjustNextStudy(ifUnchanged:request,minutes:minutes,at:now),
              exact==after else {return nil}
        var unchangedReceipt=self
        unchangedReceipt.route=after.activeRoute
        guard unchangedReceipt.isCurrent(for:after) else {return nil}
        return unchangedReceipt
    }

    /// Only a real terminal countdown/route can offer a voluntary handoff.
    /// Paused journeys, rests and intermediate route stations remain protected.
    func permitsHomeward(for session:FocusSession)->Bool {
        guard kind.isTerminal,isCurrent(for:session),session.mode == .countdown,
              session.finishedCountdown,!session.isRunning else {return false}
        if let route=session.activeRoute {return kind == .routeFinal && route.isValid && route.isLast}
        return kind == .countdown
    }
}

/// A voluntary window view only after the genuine last station. The
/// compact caption is the actual last study, never total route time.
struct FocusArrivalWindowMoment:Equatable {
    private let receipt:FocusArrivalSnapshot
    private let session:FocusSession
    let minutes:Int

    init?(receipt:FocusArrivalSnapshot,session:FocusSession) {
        guard receipt.kind == .routeFinal,receipt.permitsHomeward(for:session),
              (60...(240*60)).contains(receipt.focusSeconds),receipt.focusSeconds % 60 == 0 else {return nil}
        self.receipt=receipt;self.session=session;minutes=receipt.focusSeconds/60
    }

    var caption:String {"末站专注 \(minutes) 分钟"}

    func matches(current:FocusSession,arrival:FocusArrivalSnapshot?)->Bool {
        session==current && receipt==arrival && receipt.permitsHomeward(for:current)
    }
}

/// Anonymous, ephemeral display data from the genuine current natural
/// completion of one countdown. The sheet receives no goal, task, history,
/// date, identifier or other private content. Multi-stage totals use their
/// separate existing completed-journey receipt.
struct FocusArrivalTicket:Equatable {
    let minutes:Int
    init?(receipt:FocusArrivalSnapshot,session:FocusSession) {
        guard receipt.kind == .countdown,session.activeRoute==nil,
              receipt.permitsHomeward(for:session),
              (60...(240*60)).contains(receipt.focusSeconds),receipt.focusSeconds % 60 == 0 else {return nil}
        minutes=receipt.focusSeconds/60
    }
}

/// The stable presentation owner keeps the exact old receipt and session
/// privately; only the anonymous projection is passed to the visual sheet.
struct FocusArrivalTicketRequest:Identifiable,Equatable {
    let id=UUID()
    let ticket:FocusArrivalTicket
    private let receipt:FocusArrivalSnapshot
    private let session:FocusSession
    init?(receipt:FocusArrivalSnapshot,session:FocusSession) {
        guard let ticket=FocusArrivalTicket(receipt:receipt,session:session) else {return nil}
        self.ticket=ticket;self.receipt=receipt;self.session=session
    }
    func matches(current:FocusSession,arrival:FocusArrivalSnapshot?)->Bool {
        current==session && arrival==receipt &&
            FocusArrivalTicket(receipt:receipt,session:current)==ticket
    }
}

/// A navigation decision only. The Dashboard owns actual presentation, and
/// must ask again after its cover dismisses. No timer or playback is changed.
enum FocusHomewardNavigation {
    enum Decision: Equatable {case unavailable,dismissFocusCover,showSleepWorkspace}
    static func decision(requested:FocusArrivalSnapshot,current:FocusArrivalSnapshot?,session:FocusSession,
                         workspace:FocusWorkspaceMode,coverPresented:Bool,foreground:Bool,
                         awaitingDismissal:Bool)->Decision {
        guard foreground,workspace == .focus,!awaitingDismissal,current == requested,
              requested.permitsHomeward(for:session) else {return .unavailable}
        return coverPresented ? .dismissFocusCover:.showSleepWorkspace
    }
    /// A pending request may only complete with an actual dismissal signal,
    /// never just because a binding was written false.
    static func afterDismissal(requested:FocusArrivalSnapshot,current:FocusArrivalSnapshot?,session:FocusSession,
                               workspace:FocusWorkspaceMode,coverPresented:Bool,foreground:Bool,
                               dismissalConfirmed:Bool,editorOpen:Bool)->Decision {
        guard dismissalConfirmed,!editorOpen,!coverPresented else {return .unavailable}
        return decision(requested:requested,current:current,session:session,workspace:workspace,
                        coverPresented:false,foreground:foreground,awaitingDismissal:false)
    }
    static func title(sleepActive:Bool)->String {
        sleepActive ? "回到当前夜旅":"今晚收工 · 助眠准备"
    }
}

/// A new destination is only navigation from a genuine completed trip.
/// Retain the exact displayed history/session and receipt until the real
/// cover dismissal. Opening a draft never starts or clears the timer.
struct FocusDestinationNavigationIntent:Equatable {
    let receipt:FocusArrivalSnapshot
    let session:FocusSession

    init?(receipt:FocusArrivalSnapshot,session:FocusSession) {
        guard receipt.permitsHomeward(for:session) else {return nil}
        self.receipt=receipt;self.session=session
    }
    func matches(current:FocusSession,arrival:FocusArrivalSnapshot?)->Bool {
        current==session && arrival==receipt && receipt.permitsHomeward(for:current)
    }
    func permits(current:FocusSession,arrival:FocusArrivalSnapshot?,workspace:FocusWorkspaceMode,
                 foreground:Bool,coverPresented:Bool,afterDismissal:Bool,editorOpen:Bool)->Bool {
        foreground && workspace == .focus && !editorOpen && matches(current:current,arrival:arrival) &&
            coverPresented != afterDismissal
    }
}

/// Explicit short continuation after, never instead of, a real terminal
/// arrival. This is a view/action snapshot, not persisted itinerary or clock.
struct FocusOnwardDepartureIntent:Equatable {
    static let choices=[5,10,15]
    let session:FocusSession
    let receipt:FocusArrivalSnapshot
    let minutes:Int
    let departure:FocusDepartureIntent

    init?(receipt:FocusArrivalSnapshot,session:FocusSession,minutes:Int,tasks:[StudyTask]) {
        guard Self.choices.contains(minutes),receipt.permitsHomeward(for:session),
              let task=receipt.onwardTask,task.permits(tasks:tasks),
              let single=FocusSingleDeparture(minutes:minutes) else {return nil}
        switch task {
        case .preserve:return nil
        case .unlinked:guard session.selectedTaskID==nil else {return nil}
        case .linked(let id,_):guard session.selectedTaskID==id else {return nil}
        }
        self.session=session;self.receipt=receipt;self.minutes=minutes
        let draft=FocusDepartureDraft(destination:.single(single),intention:receipt.onwardGoal,
            withSound:false,enterImmersive:true,taskSelection:task)
        departure=FocusDepartureIntent(session:session,draft:draft)
    }
    func permits(current:FocusSession,arrival:FocusArrivalSnapshot?,tasks:[StudyTask],at now:Date)->Bool {
        guard now.timeIntervalSinceReferenceDate.isFinite,now>=receipt.completedAt,
              arrival==receipt,current==session,
              Self(receipt:receipt,session:current,minutes:minutes,tasks:tasks)==self else {return false}
        return departure.permits(current:current,tickets:[],currentDraft:departure.draft,
                                 confirmed:false,at:now,tasks:tasks)
    }
}

/// One explicit checkoff of the actual linked task after its genuine
/// single-segment natural arrival. The receipt is not itself a claim that
/// homework is complete, and never creates another record or timer.
struct FocusArrivalTaskCompletionIntent:Equatable {
    let receipt:FocusArrivalSnapshot
    let session:FocusSession
    let task:StudyTask

    init?(receipt:FocusArrivalSnapshot,session:FocusSession,tasks:[StudyTask]) {
        guard receipt.kind == .countdown,session.activeRoute==nil,receipt.permitsHomeward(for:session),
              let linked=receipt.onwardTask,case .linked(let id,let title)=linked,
              session.selectedTaskID==id else {return nil}
        let matches=tasks.filter{$0.id==id}
        guard matches.count==1,let task=matches.first,!task.isDone,task.completedAt==nil,
              task.title==title,linked.permits(tasks:tasks) else {return nil}
        self.receipt=receipt;self.session=session;self.task=task
    }

    func permits(current:FocusSession,arrival:FocusArrivalSnapshot?,tasks:[StudyTask],at now:Date)->Bool {
        now.timeIntervalSinceReferenceDate.isFinite && now>=receipt.completedAt &&
            current==session && arrival==receipt &&
            Self(receipt:receipt,session:current,tasks:tasks)==self
    }
}

/// A full-journey receipt exists only when the live process observed
/// every real leg from explicit departure to the final natural arrival.
/// It is not Codable, a history record, or another timing mechanism.
struct FocusCompletedRouteReceipt:Equatable {
    enum Kind:Equatable {case study,stop,shortenedStop}
    struct Leg:Identifiable,Equatable {
        let id:Int
        let station:Int
        let name:String?
        let kind:Kind
        let beganAt:Date
        let completedAt:Date
        let seconds:TimeInterval
        var title:String {
            let base="第\(station)站"+(name.map{" · "+$0} ?? "")
            return kind == .study ? base:base+" · 停靠"
        }
        var status:String {
            switch kind {
            case .study:return "实际专注"
            case .stop:return "实际停靠"
            case .shortenedStop:return "实际停靠 · 提前续程"
            }
        }
    }
    let goal:String
    let departedAt:Date
    let arrival:FocusArrivalSnapshot
    let legs:[Leg]
    var studySeconds:TimeInterval {legs.filter{$0.kind == .study}.reduce(0){$0+$1.seconds}}
    var stopSeconds:TimeInterval {legs.filter{$0.kind != .study}.reduce(0){$0+$1.seconds}}
    var stations:Int {legs.filter{$0.kind == .study}.count}
    func matches(session:FocusSession,arrival current:FocusArrivalSnapshot?)->Bool {
        current==arrival && arrival.kind == .routeFinal && arrival.permitsHomeward(for:session)
    }
}

/// Bounded in-process chain of actual existing events, never a second
/// clock and never written into backup/CSV/Live Activity/history.
struct FocusRouteTraversalProof {
    private(set) var plan:FocusRoutePlan
    private let departedAt:Date
    private var beganAt:Date?
    private(set) var legs:[FocusCompletedRouteReceipt.Leg]=[]

    init?(session:FocusSession,at now:Date) {
        guard now.timeIntervalSinceReferenceDate.isFinite,session.mode == .countdown,
              let route=session.activeRoute,route.isValid,route.segmentIndex==0,
              session.startedAt==now,session.elapsed==0,!session.finishedCountdown,
              session.isStudyPhase,route.plan.segments.count<=7 else {return nil}
        plan=route.plan;departedAt=now;beganAt=now
    }
    func compatible(_ session:FocusSession)->Bool {
        guard session.mode == .countdown,let route=session.activeRoute,route.isValid,
              route.plan==plan,let current=route.current,session.duration==Double(current.minutes*60) else {return false}
        if session.finishedCountdown {
            return beganAt==nil && !session.isRunning && legs.count==route.segmentIndex+1
        }
        guard let beganAt,route.segmentIndex==legs.count else {return false}
        return session.startedAt.map{$0>=beganAt} ?? true
    }

    // Actual saved records from the sole FocusSession, not plan arithmetic.
    // Reject ambiguous imported overlaps, missing, truncated or crossed
    // boundaries. Paused time and waiting are absent from the real records.
    private func studyRecordsMatch(_ session:FocusSession,start:Date,end:Date,expected:TimeInterval)->Bool {
        let records=(session.history ?? []).filter{$0.end>start && $0.start<end}.sorted{$0.start<$1.start}
        if expected==0 {return records.isEmpty}
        var previousEnd=start
        var total:TimeInterval=0
        for record in records {
            guard record.mode == .countdown,record.start>=previousEnd,record.start>=start,
                  record.end<=end,record.end>record.start else {return false}
            total += record.end.timeIntervalSince(record.start)
            previousEnd=record.end
        }
        return total.isFinite && abs(total-expected)<0.025
    }
    private mutating func append(session:FocusSession,segment:FocusRoutePlan.Segment,
                                 index:Int,kind:FocusCompletedRouteReceipt.Kind,
                                 end:Date,seconds:TimeInterval)->Bool {
        guard let beganAt,legs.count==index,index<7,end.timeIntervalSinceReferenceDate.isFinite,
              end>=beganAt,seconds.isFinite,seconds>=0,seconds<=Double(segment.minutes*60),
              end.timeIntervalSince(beganAt)>=seconds-0.025,
              legs.last.map({$0.completedAt<=beganAt}) ?? (beganAt==departedAt),
              studyRecordsMatch(session,start:beganAt,end:end,expected:kind == .study ? seconds:0) else {return false}
        legs.append(.init(id:index,station:segment.station,name:plan.stationName(at:segment.station),kind:kind,
                          beganAt:beganAt,completedAt:end,seconds:seconds))
        self.beganAt=nil
        return true
    }

    mutating func recordNatural(before:FocusSession,after:FocusSession,arrival:FocusArrivalSnapshot)->Bool {
        guard compatible(before),before.isRunning,!before.finishedCountdown,
              let route=before.activeRoute,let part=route.current,after.activeRoute==route,
              arrival.completedAt==before.deadline,arrival.isCurrent(for:after),after.finishedCountdown,
              arrival.durationSeconds==part.minutes*60,
              arrival.kind == (part.isStop ? .routeStop:(route.isLast ? .routeFinal:.routeStudy)) else {return false}
        return append(session:after,segment:part,index:route.segmentIndex,kind:part.isStop ? .stop:.study,
                      end:arrival.completedAt,seconds:Double(arrival.durationSeconds)) && compatible(after)
    }
    mutating func beginFollowing(before:FocusSession,after:FocusSession,at now:Date)->Bool {
        guard compatible(before),before.finishedCountdown,
              let old=before.activeRoute,let next=after.activeRoute,
              old.segmentIndex+1==next.segmentIndex,next.plan==plan,next.isValid,
              next.segmentIndex==legs.count,after.startedAt==now,after.elapsed==0,!after.finishedCountdown,
              let last=legs.last,now>=last.completedAt else {return false}
        beganAt=now
        return compatible(after)
    }
    mutating func recordEarlyStop(before:FocusSession,after:FocusSession,at now:Date)->Bool {
        guard compatible(before),let old=before.activeRoute,let part=old.current,part.isStop,
              !before.finishedCountdown,let next=after.activeRoute,next.plan==plan,
              old.segmentIndex+1==next.segmentIndex,next.isValid,
              let seconds=next.actualShortenedStop(at:old.segmentIndex),
              abs(seconds-before.elapsedAt(now))<0.025,seconds<Double(part.minutes*60),
              after.startedAt==now,after.elapsed==0,!after.finishedCountdown,
              append(session:after,segment:part,index:old.segmentIndex,kind:.shortenedStop,end:now,seconds:seconds) else {return false}
        beganAt=now
        return compatible(after)
    }
    mutating func acceptUpcomingStopEdit(before:FocusSession,after:FocusSession,
                                         request:FocusNextStopAdjustmentIntent,minutes:Int,at now:Date)->Bool {
        guard compatible(before),let next=after.activeRoute else {return false}
        var exact=before
        guard exact.adjustNextStop(ifUnchanged:request,minutes:minutes,at:now),exact==after else {return false}
        plan=next.plan
        return compatible(after)
    }
    /// Called only after the original exact upcoming-study authorization.
    mutating func acceptUpcomingEdit(before:FocusSession,after:FocusSession)->Bool {
        guard compatible(before),let old=before.activeRoute,let next=after.activeRoute,
              old.segmentIndex==next.segmentIndex,next.isValid,old.plan.goal==next.plan.goal,
              old.plan.stationNames==next.plan.stationNames,old.plan.stopMinutes==next.plan.stopMinutes,
              old.plan.segments.count==next.plan.segments.count,
              old.plan.segments.prefix(old.segmentIndex+1).elementsEqual(next.plan.segments.prefix(old.segmentIndex+1)) else {return false}
        plan=next.plan
        return compatible(after)
    }
    /// Retain actual prior legs only if this exact authorized swap proves
    /// the only changed plan. Never relabel a previously observed study.
    mutating func acceptUpcomingStationSwap(before:FocusSession,after:FocusSession,
                                            request:FocusUpcomingStationSwapIntent,at now:Date)->Bool {
        guard compatible(before),let next=after.activeRoute else {return false}
        var exact=before
        guard exact.swapUpcomingStations(ifUnchanged:request,at:now),exact==after else {return false}
        var candidate=self
        candidate.plan=next.plan
        guard candidate.compatible(after) else {return false}
        self=candidate
        return true
    }
    func completed(session:FocusSession,arrival:FocusArrivalSnapshot)->FocusCompletedRouteReceipt? {
        guard compatible(session),arrival.kind == .routeFinal,arrival.permitsHomeward(for:session),
              legs.count==plan.segments.count,legs.last?.completedAt==arrival.completedAt,
              legs.allSatisfy({leg in
                  studyRecordsMatch(session,start:leg.beganAt,end:leg.completedAt,expected:leg.kind == .study ? leg.seconds:0)
              }) else {return nil}
        return .init(goal:plan.goal,departedAt:departedAt,arrival:arrival,legs:legs)
    }
}

/// A one-time rest preparation is not another timer or a saved preference.
/// Both the receipt and exact original idle/untimed playback request must
/// survive the real navigation and the later explicit Start.
struct FocusArrivalRestIntent:Equatable {
    static let choices=[5,10,15]
    let receipt:FocusArrivalSnapshot
    let session:FocusSession
    let minutes:Int
    let sceneKey:String
    let defaultMinutes:Int
    private let timer:SleepTimerState
    private let revision:UInt64
    private let playback:AmbientPlaybackControlIntent

    init?(receipt:FocusArrivalSnapshot,session:FocusSession,minutes:Int,sceneKey:String,
          defaultMinutes:Int,timer:SleepTimerState,revision:UInt64,playback:AmbientPlaybackControlIntent,
          builtIn:Bool) {
        guard Self.choices.contains(minutes),receipt.permitsHomeward(for:session),
              builtIn,!sceneKey.isEmpty,(1...180).contains(defaultMinutes),!timer.isActive,
              !playback.includesSchedule,playback.action != .cancelResume else {return nil}
        self.receipt=receipt;self.session=session;self.minutes=minutes
        self.sceneKey=sceneKey;self.defaultMinutes=defaultMinutes
        self.timer=timer;self.revision=revision;self.playback=playback
    }
    func matches(current:FocusSession,arrival:FocusArrivalSnapshot?,sceneKey:String,defaultMinutes:Int,
                 timer:SleepTimerState,revision:UInt64,playback:AmbientPlaybackControlIntent,builtIn:Bool)->Bool {
        guard let arrival,arrival==receipt,current==session else {return false}
        return Self(receipt:arrival,session:current,minutes:minutes,sceneKey:sceneKey,
            defaultMinutes:defaultMinutes,timer:timer,revision:revision,playback:playback,builtIn:builtIn)==self
    }
    func startDraft(at now:Date)->SleepRelativeStartDraft? {
        guard now.timeIntervalSinceReferenceDate.isFinite,now>=receipt.completedAt else {return nil}
        return SleepRelativeStartDraft(revision:revision,minutes:minutes)
    }
}

/// A brief, one-time sleep preparation from an actual paused single
/// countdown. It deliberately cannot impersonate a natural arrival.
struct PausedStudyRestIntent:Equatable {
    static let minutes=5
    let session:FocusSession
    let sceneKey:String
    let defaultMinutes:Int
    private let timer:SleepTimerState
    private let revision:UInt64
    private let playback:AmbientPlaybackControlIntent

    init?(session:FocusSession,arrival:FocusArrivalSnapshot?,sceneKey:String,
          defaultMinutes:Int,timer:SleepTimerState,revision:UInt64,
          playback:AmbientPlaybackControlIntent,builtIn:Bool) {
        guard arrival==nil,session.mode == .countdown,session.activeRoute==nil,
              !session.isRunning,!session.finishedCountdown,session.isStudyPhase,
              session.elapsed.isFinite,session.elapsed>0,session.elapsed<session.duration,
              FocusPrimaryControlIntent(session:session).action == .resume,
              builtIn,!sceneKey.isEmpty,(1...180).contains(defaultMinutes),!timer.isActive,
              !playback.includesSchedule,playback.action != .cancelResume else {return nil}
        self.session=session;self.sceneKey=sceneKey;self.defaultMinutes=defaultMinutes
        self.timer=timer;self.revision=revision;self.playback=playback
    }
    func matches(current:FocusSession,arrival:FocusArrivalSnapshot?,sceneKey:String,defaultMinutes:Int,
                 timer:SleepTimerState,revision:UInt64,playback:AmbientPlaybackControlIntent,builtIn:Bool)->Bool {
        Self(session:current,arrival:arrival,sceneKey:sceneKey,defaultMinutes:defaultMinutes,
             timer:timer,revision:revision,playback:playback,builtIn:builtIn)==self
    }
    func startDraft(at now:Date)->SleepRelativeStartDraft? {
        guard now.timeIntervalSinceReferenceDate.isFinite else {return nil}
        return SleepRelativeStartDraft(revision:revision,minutes:Self.minutes)
    }
}

/// System shortcuts contain only generic actions, never a student's goal.
/// Fixed, public-safe readout only. The external surface never receives
/// the task, intention, route name, station title, or private history.
struct FocusActivitySnapshot:Equatable {
    enum Phase:String,Equatable {
        case journey="专注旅途",stopover="中途停靠",focus="专注",shortRest="短休息",
             longRest="长休息",countdown="倒计时",stopwatch="正计时"
    }
    enum Status:Equatable {case running,paused,waiting}
    let phase:Phase
    let status:Status
    let rangeStart:Date?
    let deadline:Date?
    let countUpOrigin:Date?
    let seconds:Int
    let canCreate:Bool

    init?(session:FocusSession,arrival:FocusArrivalSnapshot?,now:Date) {
        if let route=session.activeRoute {
            guard route.isValid,let current=route.current else {return nil}
            phase=current.isStop ? .stopover:.journey
        } else {
            switch session.mode {
            case .countdown:phase = .countdown
            case .stopwatch:phase = .stopwatch
            case .pomodoro:phase=session.phase == .focus ? .focus:(session.phase == .longRest ? .longRest:.shortRest)
            }
        }

        let waitingRoute=session.activeRoute.map{$0.isValid && !$0.isLast && session.finishedCountdown} ?? false
        let waitingPomodoro=session.mode == .pomodoro && session.elapsed == 0 &&
            arrival.map{$0.isCurrent(for:session) && ($0.kind == .pomodoroStudy || $0.kind == .pomodoroRest)} == true
        if session.isRunning {
            status = .running
            deadline=session.deadline
            rangeStart=session.deadline != nil ? session.startedAt:nil
            countUpOrigin=session.mode == .stopwatch ? now.addingTimeInterval(-session.elapsedAt(now)):nil
            seconds=session.displaySeconds(at:now)
            canCreate=deadline.map{$0>now} ?? (countUpOrigin != nil)
        } else if waitingRoute || waitingPomodoro {
            status = .waiting
            deadline=nil;rangeStart=nil;countUpOrigin=nil;seconds=0
            canCreate=false
        } else if session.elapsedAt(now)>0 && !session.finishedCountdown {
            status = .paused
            deadline=nil;rangeStart=nil;countUpOrigin=nil
            seconds=session.displaySeconds(at:now)
            canCreate=false
        } else {return nil}
    }
}

enum FocusShortcutAction: Equatable { case plan, startClassic, showJourney, showLiveActivity }
enum FocusShortcutDecision: Equatable { case plan, startClassic, keepCurrent }

struct FocusShortcutRequest: Identifiable, Equatable {
    let id = UUID()
    let action: FocusShortcutAction
    let issuedAt: Date

    func decision(for session: FocusSession, now: Date) -> FocusShortcutDecision? {
        // A delayed launch or clock jump must not trigger a stale departure.
        guard (0...120).contains(now.timeIntervalSince(issuedAt)) else { return nil }
        let unfinished = session.isRunning || FocusProgram.classic.requiresConfirmation(session,at:now)
        switch action {
        case .plan: return .plan
        case .showJourney: return unfinished ? .keepCurrent : .plan
        case .showLiveActivity: return .keepCurrent // even a stale tap only opens the current focus space
        case .startClassic: return unfinished ? .keepCurrent : .startClassic
        }
    }
}

enum ImmersiveDialStyle:String,CaseIterable,Identifiable {
    case journey,orbit,line,minimal
    var id:Self {self}
    var title:String {switch self {case .journey:"专注旅途";case .orbit:"流光光环";case .line:"经典进度";case .minimal:"纯净数字"}}
    var symbol:String {switch self {case .journey:"tram.fill";case .orbit:"circle.dotted";case .line:"line.horizontal.3";case .minimal:"number"}}
}
