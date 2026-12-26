import SwiftUI
#if DEBUG
import OSLog
#endif

/// The visible dial is drawn from actual elapsed time, not a separate animation clock.
struct FocusDial: View {
    let progress: Double
    let accent: Color
    let active: Bool
    let elaborate: Bool
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            let value = MotionPolicy.normalizedProgress(progress)
            let radius = side * 0.426
            let angle = value * 2 * Double.pi - Double.pi / 2
            ZStack {
                Circle().fill(
                    RadialGradient(colors: [accent.opacity(active && elaborate ? 0.11 : 0.035), .clear],
                                   center: .center, startRadius: side * 0.05, endRadius: side * 0.56)
                )
                if elaborate {
                    DialTicks(accent: accent)
                    Circle().strokeBorder(
                        AngularGradient(colors: [.white.opacity(0.24), .clear, accent.opacity(0.17), .clear, .white.opacity(0.24)],
                                        center: .center),
                        lineWidth: 0.8
                    )
                    Circle().inset(by: side * 0.116).strokeBorder(.white.opacity(0.065), lineWidth: 0.65)
                }
                Circle().inset(by: side * 0.074)
                    .stroke(.white.opacity(0.09), lineWidth: 6)
                if value > 0 {
                    if elaborate && active {
                        Circle().inset(by: side * 0.074).trim(from: 0, to: value)
                            .stroke(accent.opacity(0.30), style: StrokeStyle(lineWidth: 11, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    Circle().inset(by: side * 0.074).trim(from: 0, to: value)
                        .stroke(AngularGradient(colors: [accent.opacity(0.62), accent, .white.opacity(0.92), accent],
                                               center: .center, startAngle: .degrees(0), endAngle: .degrees(360)),
                                style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    if elaborate && active {
                        Circle().fill(.white.opacity(0.95)).frame(width: 6, height: 6)
                            .shadow(color: accent, radius: 7).shadow(color: accent, radius: 13)
                            .position(x: side / 2 + radius * CGFloat(cos(angle)),
                                      y: side / 2 + radius * CGFloat(sin(angle)))
                    }
                }
            }.frame(width: side, height: side)
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

/// Draw the fixed divisions in two paths, not 60 separate SwiftUI views.
private struct DialTicks: View {
    let accent: Color
    var body: some View {
        Canvas { ctx, size in
            let side = min(size.width, size.height), c = side / 2
            var small = Path(), large = Path()
            for i in 0..<60 {
                let a = Double(i) * Double.pi / 30 - Double.pi / 2
                let major = i % 5 == 0
                let r1 = side * (major ? 0.463 : 0.481), r2 = side * 0.492
                let p1 = CGPoint(x: c + r1 * CGFloat(cos(a)), y: c + r1 * CGFloat(sin(a)))
                let p2 = CGPoint(x: c + r2 * CGFloat(cos(a)), y: c + r2 * CGFloat(sin(a)))
                if major {
                    large.move(to: p1); large.addLine(to: p2)
                } else {
                    small.move(to: p1); small.addLine(to: p2)
                }
            }
            ctx.stroke(small, with: .color(.white.opacity(0.12)), lineWidth: 0.55)
            ctx.stroke(large, with: .color(accent.opacity(0.54)), style: StrokeStyle(lineWidth: 1.15, lineCap: .round))
        }
    }
}

struct PanelReveal: ViewModifier {
    let visible: Bool
    let order: Int
    let elaborate: Bool
    func body(content: Content) -> some View {
        let shown = visible || !elaborate
        // Lead with the timer, then overlap supporting surfaces. Avoid a
        // uniform stagger or delaying repeated interactions.
        let delays = [0.0, 0.025, 0.060, 0.095, 0.125]
        let travel = [5.0, 12.0, 8.0, 6.0, 4.0]
        let i = min(max(order,0),delays.count-1)
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : travel[i])
            .scaleEffect(shown ? 1 : 0.99, anchor: .top)
            .animation(elaborate ? .spring(response: 0.40, dampingFraction: 1.0)
                .delay(delays[i]) : nil, value: shown)
    }
}

struct PolishedTimerButtonLabel: View {
    let running: Bool
    let elaborate: Bool
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: running ? "pause.fill" : "play.fill")
                .contentTransition(elaborate ? .symbolEffect(.replace) : .identity)
            Text(running ? "暂停" : "开始")
                .contentTransition(.opacity)
        }
        .animation(elaborate ? .spring(response:0.24,dampingFraction:1.0) : nil,value:running)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(running ? "暂停" : "开始")
    }
}


/// One-shot native transform/opacity animation, reserved for a real completion.
struct CompletionHalo: View {
    let token: UUID?
    let occurredAt: Date?
    let accent: Color
    let enabled: Bool
    @State private var visible=false
    @State private var expanded=false
    @Environment(\.scenePhase) private var phase
    private var eligibleToken:UUID? { enabled && phase == .active ? token:nil }

    var body: some View {
        GeometryReader { geometry in
            let radius = min(geometry.size.width,geometry.size.height) * 0.5
            ZStack {
            if visible {
                Circle()
                    .stroke(AngularGradient(colors:[accent.opacity(0.88),.white.opacity(0.96),accent.opacity(0.22),accent],center:.center),lineWidth:2)
                    .rotationEffect(.degrees(expanded ? 24:0))
                    .scaleEffect(expanded ? 1.45:0.92)
                    .opacity(expanded ? 0:0.90)
                Circle().stroke(accent.opacity(0.45),lineWidth:0.9)
                    .scaleEffect(expanded ? 1.22:0.88)
                    .opacity(expanded ? 0:0.60)
                // A few glints accompany the actual arrival, only once.
                ForEach(0..<6,id:\.self) { index in
                    let angle = Double(index)*Double.pi/3
                    Circle().fill(index.isMultiple(of:2) ? .white:accent)
                        .frame(width:index.isMultiple(of:2) ? 4:2,height:index.isMultiple(of:2) ? 4:2)
                        .offset(x:CGFloat(cos(angle))*radius*(expanded ? 1.30:0.82),
                                y:CGFloat(sin(angle))*radius*(expanded ? 1.30:0.82))
                        .opacity(expanded ? 0:0.82)
                }
            }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }.allowsHitTesting(false).accessibilityHidden(true)
            .task(id:eligibleToken) { @MainActor in
                // A changed eligibility cancels the previous render task.
                var baseline=Transaction(animation:nil)
                baseline.disablesAnimations=true
                withTransaction(baseline) {visible=false;expanded=false}
                guard !Task.isCancelled,
                      CompletionVisualRegistry.claim(token:eligibleToken,occurredAt:occurredAt,
                                                     eligible:eligibleToken != nil) else {return}
                withTransaction(baseline) {visible=true}
                #if DEBUG
                Logger(subsystem:"com.focushaven.study",category:"CompletionSmoke").notice("completion halo began")
                #endif
                do { try await Task.sleep(for:.milliseconds(32)) } catch {return}
                guard !Task.isCancelled else {return}
                withAnimation(FocusMomentMotion.arrival) {expanded=true}
                do { try await Task.sleep(for:.milliseconds(800)) } catch {return}
                guard !Task.isCancelled else {return}
                visible=false
            }
            .onChange(of:eligibleToken) { _, value in
                if value == nil {
                    var baseline=Transaction(animation:nil)
                    baseline.disablesAnimations=true
                    withTransaction(baseline) {visible=false;expanded=false}
                }
            }
    }
}


/// One quiet line and an actual time-driven waypoint. No map, location or
/// autonomous moving animation; a paused session stays at exactly the same spot.
struct JourneyRoute: View {
    let journey: FocusJourney
    let accent: Color
    var compact = false
    var showsHeader = true
    var trackWidth: CGFloat = 340
    var elaborate=false
    var body: some View {
        VStack(spacing:compact ? 7:10) {
            if showsHeader {
                HStack(alignment:.firstTextBaseline,spacing:8) {
                    Text(journey.stage.rawValue)
                        .font(.caption.weight(.medium)).foregroundStyle(accent)
                    Spacer(minLength:8)
                    Text(journey.destination).font(.subheadline.weight(.medium))
                        .lineLimit(1).foregroundStyle(.white.opacity(0.94))
                }
            }
            if let progress=journey.progress {
                GeometryReader { geometry in
                    let width=max(0,geometry.size.width-20)
                    let x=10+width*CGFloat(progress)
                    ZStack(alignment:.leading) {
                        Capsule().fill(.white.opacity(0.20))
                            .frame(width:width,height:2).offset(x:10)
                        Capsule().fill(accent.opacity(0.9))
                            .frame(width:width*CGFloat(progress),height:2).offset(x:10)
                        ForEach(journey.checkpointPositions,id:\.self) { stop in
                            Circle().fill(progress >= stop ? accent:.white.opacity(0.3))
                                .frame(width:stop == 1 ? 9:5,height:stop == 1 ? 9:5)
                                .position(x:10+width*CGFloat(stop),y:geometry.size.height/2)
                        }
                        Image(systemName:journey.stage == .arrived ? "checkmark.circle.fill":"tram.fill")
                            .font(.system(size:13,weight:.semibold))
                            .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                            .animation(FocusMomentMotion.change(enabled:elaborate),value:journey.stage)
                            .foregroundStyle(journey.stage == .arrived ? accent:.black.opacity(0.84))
                            .frame(width:22,height:22)
                            .background(journey.stage == .arrived ? Color.black.opacity(0.5):accent,in:Circle())
                            .position(x:min(max(x,11),max(11,geometry.size.width-11)),y:geometry.size.height/2)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                }.frame(height:24)
                HStack {
                    Text(journey.stage == .stopover ? "停靠":"出发")
                    Spacer()
                    Text(journey.stage == .arrived ? "完成":"终点").foregroundStyle(accent)
                }.font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.63))
            } else {
                Text("不设终点，只专注此刻").font(.caption2).foregroundStyle(.white.opacity(0.66))
                    .frame(maxWidth:.infinity,alignment:.leading)
            }
        }.frame(maxWidth:trackWidth)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel(showsHeader ? journey.stage.rawValue+"，目的地："+journey.destination:"旅程进度")
            .accessibilityValue(journey.progress.map { "\(Int($0*100))%" } ?? "不设固定终点")
    }
}
