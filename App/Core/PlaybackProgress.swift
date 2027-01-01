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

/// Strict checking of actual Vision crop geometry is numeric, independent
/// of UI or platform-specific CoreGraphics convenience APIs.
struct ElapsedOCRPixelRect {
    let x:Double
    let y:Double
    let width:Double
    let height:Double
    var minX:Double {x}
    var minY:Double {y}
    var maxX:Double {x+width}
    var maxY:Double {y+height}
    var valid:Bool {
        x.isFinite && y.isFinite && width.isFinite && height.isFinite &&
            width>0 && height>0 && maxX.isFinite && maxY.isFinite
    }
    func contains(_ rect:ElapsedOCRPixelRect)->Bool {
        valid && rect.valid && minX<=rect.minX && minY<=rect.minY &&
            maxX>=rect.maxX && maxY>=rect.maxY
    }
}

/// The complete text is a single readout, independent of rail and scenery
/// motion. Both real clocks retain their own existing rounding semantics.
enum JourneyClockLabel {
    static func format(seconds:Int)->String {
        let value=max(0,seconds)
        return value>=3600
            ? String(format:"%d:%02d:%02d",value/3600,value/60%60,value%60)
            : String(format:"%02d:%02d",value/60,value%60)
    }

    /// A cropped elapsed clock may be reported by Vision as exactly two
    /// fragments. Accept all of them only if they form one adjacent
    /// horizontal line in the actual crop and the raw label was mounted.
    /// Never select alternatives, correct characters or infer a colon.
    static func matchesElapsedFragments(_ fragments:[(text:String,rect:ElapsedOCRPixelRect)],canvas:ElapsedOCRPixelRect,
                                        observed:Set<String>)->String? {
        guard fragments.count==2,canvas.valid,
              fragments.allSatisfy({fragment in
                  !fragment.text.isEmpty && fragment.text.utf8.count<5 &&
                  fragment.text.utf8.allSatisfy({(48...57).contains($0) || $0==58}) &&
                  fragment.rect.valid && canvas.contains(fragment.rect)
              }) else {return nil}
        let ordered=fragments.sorted {$0.rect.minX<$1.rect.minX}
        let a=ordered[0],b=ordered[1],h=min(a.rect.height,b.rect.height)
        let gap=b.rect.minX-a.rect.maxX
        guard h>0,gap>=0,gap<=h*0.15,
              abs(a.rect.minY-b.rect.minY)<=h*0.12,
              abs(a.rect.maxY-b.rect.maxY)<=h*0.12 else {return nil}
        let label=a.text+b.text,bytes=Array(label.utf8)
        guard bytes.count==5,bytes[2]==58,
              [bytes[0],bytes[1],bytes[3],bytes[4]].allSatisfy({(48...57).contains($0)}),
              bytes[3]<=53,observed.contains(label) else {return nil}
        return label
    }

    /// Native screenshot recognition must agree with real, mounted samples,
    /// not merely contain something shaped like a countdown.
    static func hasAdjacentCountdownSamples(_ samples:[Int])->Bool {
        guard samples.count>=3,samples.allSatisfy({$0>0 && $0<3600}) else {return false}
        var consecutive=1
        var found=false
        for index in 1..<samples.count {
            guard samples[index]<samples[index-1] else {return false}
            consecutive=samples[index]==samples[index-1]-1 ? consecutive+1:1
            if consecutive>=3 {found=true}
        }
        return found
    }
    static func matchesCapturedCountdown(first:String,second:String,samples:[Int])->Bool {
        guard hasAdjacentCountdownSamples(samples),
              let a=samples.firstIndex(where:{format(seconds:$0)==first}),
              let b=samples.firstIndex(where:{format(seconds:$0)==second}) else {return false}
        return a<b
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
    /// this only quiets continuous rail/dial presentation; whole clock text
    /// always updates atomically.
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
