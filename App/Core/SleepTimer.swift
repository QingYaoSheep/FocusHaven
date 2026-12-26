import Foundation

/// Independent of the focus timer. Absolute deadline prevents drift on suspension.
struct SleepTimerState: Equatable {
    private(set) var deadline: Date?
    private(set) var duration:TimeInterval=0
    var isActive: Bool { deadline != nil }

    mutating func start(minutes: Int, at now: Date = .now) {
        duration=Double(SleepRoutine.clampedMinutes(minutes)*60)
        deadline=now.addingTimeInterval(duration)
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


/// Interruption resume is permission from the system, not a new playback request.
/// Cancelling or disconnecting headphones clears the pending request explicitly.
struct AmbientInterruptionState: Equatable {
    enum Resolution: Equatable { case ignore, resume, stop }
    private(set) var isAwaitingResume = false

    mutating func begin(wasRequested: Bool) {
        if wasRequested { isAwaitingResume = true }
    }

    mutating func cancel() { isAwaitingResume = false }

    mutating func end(shouldResume: Bool, sleepExpired: Bool) -> Resolution {
        guard isAwaitingResume else { return .ignore }
        cancel()
        return shouldResume && !sleepExpired ? .resume : .stop
    }
}


/// Environment visuals and audio can be independently selected without resetting timers.
struct AmbientSourceSelection: Equatable {
    private(set) var independentKey: String?
    mutating func choose(_ key:String?) { independentKey=key }
    func resolvedKey(visualKey:String)->String { independentKey ?? visualKey }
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

/// A sleep session is independent of the focus workspace. Drafts are bounded
/// before being applied by an explicit start action.
enum SleepRoutine {
    static let presets=[15,30,45,60,90]
    static let supportedFades=[0,15,30,60,120]
    static func clampedMinutes(_ minutes:Int)->Int { min(180,max(1,minutes)) }
    static func label(seconds:TimeInterval)->String {
        let safe=seconds.isFinite ? min(180*60,max(0,seconds)):0
        let count=Int(safe.rounded(.up))
        return count>=3600 ? String(format:"%d:%02d:%02d",count/3600,count/60%60,count%60):
            String(format:"%02d:%02d",count/60,count%60)
    }
}
enum FocusWorkspaceMode:String,CaseIterable,Identifiable,Hashable,Codable {
    case focus,sleep
    var id:Self {self}
    var title:String {self == .focus ? "专注":"助眠"}
    var symbol:String {self == .focus ? "scope":"moon.stars.fill"}
    var subtitle:String {self == .focus ? "向目标靠近":"让思绪慢下来"}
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
enum SleepWindDownPolicy {
    static let fadeOptions=[5,10,20,30]
    static func visual(base:Double,final:Double,enabled:Bool,fadeMinutes:Int,
                       remaining:TimeInterval?,completed:Bool)->SleepWindDownVisual {
        let initial=min(0.65,max(0,base.isFinite ? base:0))
        let end=max(initial,min(0.85,max(0,final.isFinite ? final:initial)))
        if completed {return SleepWindDownVisual(stage:.finished,dim:enabled ? end:initial)}
        guard let remaining,remaining.isFinite else {return SleepWindDownVisual(stage:.ready,dim:initial)}
        guard enabled else {return SleepWindDownVisual(stage:.resting,dim:initial)}
        let duration=Double((fadeOptions.contains(fadeMinutes) ? fadeMinutes:10)*60)
        if remaining>duration {return SleepWindDownVisual(stage:.resting,dim:initial)}
        let x=min(1,max(0,1-remaining/duration))
        let eased=x*x*(3-2*x)
        return SleepWindDownVisual(stage:.dimming,dim:initial+(end-initial)*eased)
    }
    static func curtainVisible(enabled:Bool,completedAt:Date?,dismissedAt:Date?)->Bool {
        enabled && completedAt != nil && completedAt != dismissedAt
    }
}
