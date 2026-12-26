import SwiftUI

/// State feedback only; no recurring animations, delays to user actions or
/// decorative playback clocks. The platform glass button supplies press motion.
enum FocusMomentMotion {
    static func change(enabled:Bool)->Animation? {
        enabled ? .spring(response:0.26,dampingFraction:0.96):nil
    }
    static let arrival = Animation.easeOut(duration:0.76)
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
