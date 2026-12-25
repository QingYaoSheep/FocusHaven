import SwiftUI

/// Original scene illustration: static layers + a low-cost animated Canvas.
/// No external video downloads; animation is suspended by Reduce Motion.
struct SceneBackdrop: View {
    var scene: AmbientScene
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            LinearGradient(colors: palette, startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                let w = size.width, h = size.height
                let glow = CGRect(x: w * 0.04, y: -h * 0.16, width: w * 0.82, height: h * 0.72)
                context.fill(Path(ellipseIn: glow), with: .radialGradient(Gradient(colors: [scene.accent.opacity(0.28), .clear]), center: CGPoint(x: glow.midX, y: glow.midY), startRadius: 0, endRadius: max(w, h) * 0.45))
                for layer in 0..<3 {
                    let base = h * (0.69 + Double(layer) * 0.13)
                    let spacing = w / CGFloat(15 - layer * 3)
                    for index in -1..<17 {
                        let seed = index + 37 * (layer + 1)
                        let x = CGFloat(index) * spacing + unit(seed * 11) * spacing
                        let height = h * (0.16 + unit(seed * 23) * 0.24 + Double(layer) * 0.065)
                        if scene == .rain {
                            rainforest(context, x: x, base: base, height: height, seed: seed, layer: layer)
                        } else {
                            fir(context, x: x, base: base, height: height, layer: layer)
                        }
                    }
                }
                if scene == .snow {
                    // A warm cabin window silhouette frames the cold outdoors.
                    let frame = Color(red: 0.12, green: 0.10, blue: 0.12)
                    context.fill(Path(CGRect(x: 0, y: 0, width: w, height: 10)), with: .color(frame))
                    context.fill(Path(CGRect(x: w * 0.48, y: 0, width: 9, height: h)), with: .color(frame.opacity(0.42)))
                    context.fill(Path(CGRect(x: 0, y: h * 0.81, width: w, height: 13)), with: .color(frame.opacity(0.62)))
                }
            }
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || scenePhase != .active)) { timeline in
                Canvas { ctx, size in
                    let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
                    let w = size.width, h = size.height
                    let count = scene == .rain ? 123 : 94
                    for i in 0..<count {
                        let speed = scene == .rain ? 0.45 + unit(i * 7 + 5) * 0.63 : 0.04 + unit(i * 7 + 5) * 0.14
                        let v = (unit(i * 19 + 7) + time * speed).truncatingRemainder(dividingBy: 1)
                        let phase = (unit(i * 31 + 1) + time * (scene == .rain ? 0.07 : 0.016)).truncatingRemainder(dividingBy: 1)
                        let x = phase * w, y = v * h
                        let alpha = 0.10 + unit(i * 37 + 9) * 0.29
                        if scene == .rain {
                            var line = Path()
                            line.move(to: CGPoint(x: x, y: y))
                            line.addLine(to: CGPoint(x: x - 4, y: y + 11 + unit(i * 5) * 21))
                            ctx.stroke(line, with: .color(.white.opacity(alpha)), style: StrokeStyle(lineWidth: 0.7, lineCap: .round))
                        } else {
                            let r = 1 + unit(i * 17) * 2.8
                            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(alpha + 0.14)))
                        }
                    }
                }
            }
            LinearGradient(colors: [.black.opacity(0.12), .black.opacity(0.25), .black.opacity(0.67)], startPoint: .top, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
    private var palette: [Color] {
        scene == .rain ? [Color(red: 0.13, green: 0.30, blue: 0.30), Color(red: 0.08, green: 0.20, blue: 0.19), Color(red: 0.015, green: 0.06, blue: 0.08)] :
        [Color(red: 0.25, green: 0.31, blue: 0.44), Color(red: 0.13, green: 0.20, blue: 0.36), Color(red: 0.065, green: 0.08, blue: 0.17)]
    }
    private func unit(_ value: Int) -> Double {
        let x = sin(Double(value) * 12.9898 + 78.233) * 43758.5453
        return x - floor(x)
    }
    private func rainforest(_ ctx: GraphicsContext, x: CGFloat, base: CGFloat, height: CGFloat, seed: Int, layer: Int) {
        let trunk = 3 + CGFloat(layer) * 3
        let color = Color(red: 0.05 - Double(layer) * 0.012, green: 0.22 - Double(layer) * 0.048, blue: 0.18 - Double(layer) * 0.035)
        ctx.fill(Path(CGRect(x: x - trunk / 2, y: base - height * 0.79, width: trunk, height: height)), with: .color(color))
        for branch in 0..<5 {
            let width = height * (0.40 + unit(seed + branch * 25) * 0.31)
            let dy = height * (0.18 + Double(branch) * 0.12)
            let rect = CGRect(x: x - width / 2 + (unit(seed + branch) - 0.5) * width * 0.45, y: base - height + dy, width: width, height: height * 0.20)
            ctx.fill(Path(ellipseIn: rect), with: .color(color))
        }
    }
    private func fir(_ ctx: GraphicsContext, x: CGFloat, base: CGFloat, height: CGFloat, layer: Int) {
        let color = Color(red: 0.10 - Double(layer) * 0.025, green: 0.19 - Double(layer) * 0.037, blue: 0.27 - Double(layer) * 0.043)
        for branch in 0..<4 {
            let y = base - height + CGFloat(branch) * height * 0.18
            let width = height * (0.20 + CGFloat(branch) * 0.10)
            var p = Path()
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x - width / 2, y: y + height * 0.40))
            p.addLine(to: CGPoint(x: x + width / 2, y: y + height * 0.40))
            p.closeSubpath()
            ctx.fill(p, with: .color(color))
            var snow = Path()
            snow.move(to: CGPoint(x: x - width * 0.47, y: y + height * 0.39))
            snow.addLine(to: CGPoint(x: x, y: y + height * 0.36))
            snow.addLine(to: CGPoint(x: x + width * 0.47, y: y + height * 0.39))
            ctx.stroke(snow, with: .color(.white.opacity(0.18)), lineWidth: 1.2)
        }
    }
}
