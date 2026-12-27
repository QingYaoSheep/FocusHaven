import SwiftUI

/// Only the current semantic moment changes tone. Previously completed
/// track fills retain the scene's normal accent and the actual proportions.
enum FocusJourneyMomentStyle {
    static func tint(_ signal:FocusJourneySignal,accent:Color)->Color {
        switch signal {
        case .resting:return Color(red:0.94,green:0.78,blue:0.55)
        case .waiting:return Color(red:0.98,green:0.85,blue:0.66)
        case .paused:return Color(red:0.76,green:0.83,blue:0.88)
        case .normal,.arrived:return accent
        }
    }
}

/// State feedback only; no recurring animations, delays to user actions or
/// decorative playback clocks. The platform glass button supplies press motion.
enum FocusMomentMotion {
    static func change(enabled:Bool)->Animation? {
        enabled ? .spring(response:0.26,dampingFraction:0.96):nil
    }
    static let arrival = Animation.easeOut(duration:0.76)
    static let departureRise:TimeInterval=0.12
    static let departureSettle:TimeInterval=0.28
}

struct FocusMomentLabel:View {
    let title:String
    let symbol:String
    let elaborate:Bool
    var body:some View {
        HStack(spacing:9) {
            Image(systemName:symbol)
                .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                .animation(FocusMomentMotion.change(enabled:elaborate),value:symbol)
            Text(title)
                .contentTransition(elaborate ? .opacity:.identity)
                .animation(FocusMomentMotion.change(enabled:elaborate),value:title)
        }.accessibilityElement(children:.ignore).accessibilityLabel(title)
    }
}

/// Dashboard and fullscreen can both exist during presentation transitions.
/// Only an eligible, fresh pulse may be claimed; the gate never owns a timer.
@MainActor enum CompletionVisualRegistry {
    private static var gate=CompletionPresentationGate()
    static func claim(token:UUID?,occurredAt:Date?,eligible:Bool)->Bool {
        gate.claim(token:token,occurredAt:occurredAt,now:.now,eligible:eligible)
    }
}

/// One claim across overlapping surface transitions; never shared with arrival.
@MainActor enum DepartureVisualRegistry {
    private static var gate=CompletionPresentationGate()
    static func claim(_ pulse:FocusDeparturePulse,eligible:Bool)->Bool {
        let accepted=gate.claim(token:pulse.id,occurredAt:pulse.startedAt,now:.now,eligible:eligible)
        #if DEBUG && targetEnvironment(simulator)
        if accepted,ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
            samples[pulse.id]=Sample()
        }
        #endif
        return accepted
    }

    #if DEBUG && targetEnvironment(simulator)
    private struct Sample {
        var visible=false
        var settled=false
        var runs=0
    }
    private static var samples:[UUID:Sample]=[:]
    static func observe(_ id:UUID?,amount:Double,immersive:Bool) {
        guard immersive,let id,var sample=samples[id] else {return}
        if amount>0.01 {
            if !sample.visible || sample.settled {sample.runs+=1}
            sample.visible=true;sample.settled=false
        }
        if sample.visible && amount==0 {sample.settled=true}
        samples[id]=sample
    }
    static func claimed(_ id:UUID)->Bool {samples[id] != nil}
    static func completed(_ id:UUID)->Bool {samples[id]?.runs==1 && samples[id]?.visible==true && samples[id]?.settled==true}
    #endif
}

/// Native one-shot keyframes apply solely to the existing moment label.
/// No animation delays the real departure or changes any layout metrics.
/// Ineligible views remove the animator. It never triggers on initial mount.
@MainActor struct DepartureMomentFeedback:ViewModifier {
    let pulse:FocusDeparturePulse?
    let session:FocusSession
    let eligible:Bool
    let accent:Color
    let immersive:Bool
    @State private var trigger:UUID?

    func body(content:Content)->some View {
        if eligible {
            let event=trigger
            let current=pulse?.id==event && pulse?.matches(session)==true
            let tint=accent
            let isImmersive=immersive
            content.keyframeAnimator(initialValue:0.0,trigger:event) { label,amount in
                let intensity=current ? amount:0
                label.scaleEffect(CGFloat(1+0.035*intensity))
                    .overlay {
                        Capsule().strokeBorder(tint.opacity(0.42*intensity),lineWidth:1)
                            .padding(-7).allowsHitTesting(false).accessibilityHidden(true)
                    }
                    #if DEBUG && targetEnvironment(simulator)
                    .onChange(of:intensity,initial:true) {_,value in
                        if ProcessInfo.processInfo.arguments.contains("--preview-window-glance") {
                            Task { @MainActor in DepartureVisualRegistry.observe(event,amount:value,immersive:isImmersive) }
                        }
                    }
                    #endif
            } keyframes: { _ in
                CubicKeyframe(1.0,duration:FocusMomentMotion.departureRise)
                CubicKeyframe(0.0,duration:FocusMomentMotion.departureSettle)
            }
            .onChange(of:pulse) {_,next in
                guard let next,next.matches(session),
                      DepartureVisualRegistry.claim(next,eligible:eligible) else {return}
                trigger=next.id
            }
        } else {
            content
        }
    }
}
