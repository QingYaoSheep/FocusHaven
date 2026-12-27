import Foundation

/// A validated view of real MusicKit playback time. Streaming/live/unknown
/// durations and NaN do not become fabricated progress.
struct PlaybackProgress: Equatable {
    let current: TimeInterval
    let duration: TimeInterval

    init?(current: TimeInterval, duration: TimeInterval?) {
        guard current.isFinite, let duration, duration.isFinite, duration > 0 else { return nil }
        self.duration = duration
        self.current = min(duration, max(0, current))
    }

    var fraction: Double { current / duration }
    func seekTime(fraction: Double) -> TimeInterval? {
        guard fraction.isFinite else { return nil }
        return min(1, max(0, fraction)) * duration
    }

    static func label(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < Double(Int.max / 2) else { return "--:--" }
        let s = Int(seconds.rounded(.down))
        return s >= 3600 ? String(format: "%d:%02d:%02d", s/3600, s/60%60, s%60) : String(format: "%02d:%02d", s/60, s%60)
    }
}

/// Presentation only. System authorization always gates metadata, even if a
/// previously observed queue still contains an entry. The pure summary gets
/// priority over all interactive presentations.
enum MusicBarPresentation: Equatable {
    case summary, compactUnavailable, full

    static func resolve(immersive: Bool, summaryOnly: Bool, authorized: Bool, hasEntry: Bool) -> Self {
        if summaryOnly { return .summary }
        if immersive && (!authorized || !hasEntry) { return .compactUnavailable }
        return .full
    }
}

/// UI scheduling only: never starts, pauses, changes or estimates any real
/// focus, sleep or MusicKit clock. A covered presenter may keep its local
/// editing state without running a second recurring display schedule.
enum ReadoutRefreshPolicy {
    static func allowsPeriodicUpdates(visible:Bool,foreground:Bool,needsTime:Bool)->Bool {
        visible && foreground && needsTime
    }
    /// Distinct from a user's selected exterior or optional sleep breathing:
    /// this only quiets continuous numeric/route presentation.
    static func animatesReadout(elaborate:Bool,quiet:Bool,pure:Bool)->Bool {
        elaborate && !quiet && !pure
    }
    static func focusInterval(elaborate:Bool,quiet:Bool,pure:Bool)->TimeInterval {
        animatesReadout(elaborate:elaborate,quiet:quiet,pure:pure) ? 0.5:1
    }
}

/// Track commanded playback separately from redraws; a new player resets intent.
struct PlaybackIntent: Equatable {
    private(set) var requested: Bool?
    mutating func update(_ playing: Bool) -> Bool {
        guard playing != requested else { return false }
        requested = playing
        return true
    }
    mutating func reset() { requested = nil }
}


/// Single policy for optional cinematic effects; accessibility and power take precedence.
enum MotionPolicy {
    /// A sleep window fades its outgoing cached picture in place. Focus
    /// keeps its original subtle movement; neither needs a second decoder.
    static func sceneTransitionTargetScale(sleeping:Bool)->Double {
        sleeping ? 1:1.018
    }
    static func allowsElaborate(enabled: Bool, reduceMotion: Bool, economy: Bool, lowPower: Bool) -> Bool {
        enabled && !reduceMotion && !economy && !lowPower
    }
    static func normalizedProgress(_ progress: Double) -> Double {
        guard progress.isFinite else { return 0 }
        return min(1, max(0, progress))
    }
}
