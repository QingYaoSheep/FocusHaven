import SwiftUI

struct Panel: ViewModifier {
    @AppStorage("appearance.panelFrost") private var frost = 0.42
    @Environment(\.colorSchemeContrast) private var contrast
    func body(content: Content) -> some View {
        let opacity = contrast == .increased ? 0.85 : min(0.85, max(0.22, frost))
        let shape = RoundedRectangle(cornerRadius: 27)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(Color.black.opacity(contrast == .increased ? 0.48 : 0.25))
                    shape.fill(.ultraThinMaterial).opacity(opacity)
                }
            }
            .overlay {
                if contrast == .increased {
                    shape.strokeBorder(.white.opacity(0.23),lineWidth:0.8)
                } else {
                    shape.strokeBorder(LinearGradient(colors:[.white.opacity(0.24),.white.opacity(0.055),.black.opacity(0.16),.white.opacity(0.10)],
                                                      startPoint:.topLeading,endPoint:.bottomTrailing),lineWidth:0.85)
                }
            }
    }
}
