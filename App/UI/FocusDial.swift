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


/// A window-view route, not a map. Colored path length is the real timer
/// fraction; labeled study stations and timed stopovers are actual plan legs.
/// A single small time label for the true active endpoint. It never
/// schedules a refresh: the containing clock already renders real state.
struct JourneyDeadlineLabel:View {
    let endpoint:JourneyEndpoint
    let accent:Color
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    var body:some View {
        Text(endpoint.label(relativeTo:.now))
            .font(.caption2.monospacedDigit().weight(.medium))
            .foregroundStyle(accent.opacity(0.90))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal:false,vertical:true)
            #if DEBUG
            .onChange(of:endpoint,initial:true) { _, value in
                let args=ProcessInfo.processInfo.arguments
                if value.kind == .stopover && args.contains("--preview-multi-route") {
                    Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                        .notice("actual stopover deadline label mounted")
                        #if targetEnvironment(simulator)
                        _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-cutoff-mounted")
                        #endif
                } else if value.kind == .sleep && args.contains("--preview-sleep-running") {
                    Logger(subsystem:"com.focushaven.study",category:"SleepWorkspaceSmoke")
                        .notice("actual sleep cutoff label mounted")
                    #if targetEnvironment(simulator)
                    reportSleepCutoff(value)
                    #endif
                }
            }
            #if targetEnvironment(simulator)
            .onAppear {reportSleepCutoff(endpoint)}
            .onChange(of:readoutVisible) {_,visible in
                if visible {reportSleepCutoff(endpoint)}
            }
            #endif
            #endif
    }
    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func reportSleepCutoff(_ value:JourneyEndpoint) {
        guard readoutVisible,value.kind == .sleep,
              ProcessInfo.processInfo.arguments.contains("--preview-sleep-running"),
              let bridge=PureControlsCaptureBridge() else {return}
        _=bridge.publish("sleep-cutoff-\(value.date.timeIntervalSinceReferenceDate)")
    }
    #endif
}

struct JourneyRoute: View {
    let journey: FocusJourney
    let accent: Color
    var compact = false
    var showsHeader = true
    var trackWidth: CGFloat = 340
    var elaborate=false
    var showsHorizontalRail=true
    var openRemaining:(@MainActor ()->Void)?=nil
    var remainingSession:FocusSession?=nil
    var immersiveRemainingEvidence=false
    var completedReceiptAvailable=false
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var presentation:FocusRoutePresentation {journey.routePresentation}
    private var momentTint:Color {FocusJourneyMomentStyle.tint(journey.signal,accent:accent)}

    var body:some View {
        if let openRemaining {
            Button {openRemaining()} label: {
                routeContent.frame(minHeight:44).contentShape(Rectangle())
            }.buttonStyle(.plain)
                .accessibilityLabel(completedReceiptAvailable ? "查看本程行车回执":"查看余程")
                .accessibilityValue(accessibleProgress)
                .accessibilityHint("打开当前真实行程的只读快照，不改变专注计时")
                #if DEBUG && targetEnvironment(simulator)
                .background {
                    if immersiveRemainingEvidence,let remainingSession,
                       ProcessInfo.processInfo.arguments.contains("--preview-route-ticket") {
                        NativeControlMountProbe {id,view in
                            RouteRemainingNativeSmoke.shared.entry(id:id,session:remainingSession,mounted:view != nil,action:openRemaining)
                        }.allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                #endif
        } else {
            routeContent.accessibilityElement(children:.ignore)
                .accessibilityLabel(showsHeader ? journey.momentTitle+"，目的地："+journey.destination:"旅程进度")
                .accessibilityValue(accessibleProgress)
        }
    }

    private var routeContent:some View {
        VStack(spacing:compact ? 7:10) {
            if showsHeader {
                HStack(alignment:.firstTextBaseline,spacing:8) {
                    Label(journey.momentTitle,systemImage:journey.statusSymbol)
                        .font(.caption.weight(.semibold)).foregroundStyle(momentTint)
                    Spacer(minLength:8)
                    Text(journey.destination).font(.subheadline.weight(.medium))
                        .lineLimit(dynamicType.isAccessibilitySize ? nil:1).foregroundStyle(.white.opacity(0.94))
                }
            }
            if let raw=journey.progress {
                let progress=MotionPolicy.normalizedProgress(raw)
                if showsHorizontalRail {
                    rail(progress:progress)
                    HStack(alignment:.firstTextBaseline,spacing:5) {
                        Text(presentation.startTitle)
                        Spacer(minLength:2)
                        progressDetails(progress)
                        Spacer(minLength:2)
                        Text(presentation.endTitle).foregroundStyle(.white.opacity(0.92))
                    }.font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.76))
                } else {
                    progressDetails(progress)
                }
                if let glance=presentation.glance {
                    // Never require a horizontal swipe to find the current
                    // station. Compact windows show the real current / next
                    // stages; wide windows keep their whole itinerary.
                    Group {
                        if compact || horizontalSizeClass == .compact || dynamicType.isAccessibilitySize ||
                            journey.signal.prefersStationGlance || presentation.hasNamedStations {
                            itineraryGlance(glance)
                        } else {
                            ViewThatFits(in:.horizontal) {
                                itinerary.fixedSize(horizontal:true,vertical:false)
                                itineraryGlance(glance)
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.center)
                }
            } else {
                Label("自由旅程 · 不设固定终点",systemImage:"infinity")
                    .font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                    .frame(maxWidth:.infinity)
            }
        }.frame(maxWidth:trackWidth)
            #if DEBUG
            .onChange(of:presentation.hasShortenedStop,initial:true) { _, shortened in
                if shortened,ProcessInfo.processInfo.arguments.contains("--stopover-token"),
                   let leg=presentation.legs.first(where:{$0.state == .shortened}),
                   let seconds=leg.shortenedSeconds,seconds>0,
                   leg.filledEnd(at:1)<leg.end,
                   presentation.accessibilityStops.contains("提前结束") {
                    Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                        .notice("actual shortened stop rail keeps unspent planned portion unfilled")
                        #if targetEnvironment(simulator)
                        _=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-")?.publish("route-shortened-rail")
                        #endif
                }
            }
            #endif
    }

    private func progressDetails(_ progress:Double)->some View {
        VStack(spacing:3) {
            let percent=progress.formatted(.percent.precision(.fractionLength(0)))
            HStack(spacing:5) {
                Text(presentation.hasShortenedStop ? "路线位置 "+percent+" · 提前停靠":percent)
                    .monospacedDigit()
                if openRemaining != nil {
                    Label(completedReceiptAvailable ? "本程回执":"余程",systemImage:"chevron.down")
                        .font(.caption2.weight(.medium))
                }
            }.font(.caption.weight(.semibold)).foregroundStyle(momentTint)
            if let endpoint=journey.endpoint {JourneyDeadlineLabel(endpoint:endpoint,accent:momentTint)}
        }
    }

    private var accessibleProgress:String {
        guard let progress=journey.progress else {return "不设固定终点"}
        let percent=MotionPolicy.normalizedProgress(progress).formatted(.percent.precision(.fractionLength(0)))
        let value=presentation.hasStations ? "计划路线位置 "+percent:percent
        let stops=presentation.accessibilityStops
        let deadline=journey.endpoint?.label(relativeTo:.now)
        guard let glance=presentation.glance else {
            return [value,deadline].compactMap{$0}.joined(separator:"，")
        }
        return [value,deadline,glance.accessibleSummary,stops].compactMap{$0}.joined(separator:"，")
    }

    private func rail(progress:Double)->some View {
        GeometryReader { geometry in
            let inset=min(15,geometry.size.width/2)
            let width=max(0,geometry.size.width-2*inset)
            let y=geometry.size.height/2
            ZStack {
                ForEach(presentation.legs) { leg in
                    legLine(leg,inset:inset,width:width,y:y,progress:progress)
                }
                Circle().strokeBorder(.white.opacity(0.78),lineWidth:1.6)
                    .frame(width:10,height:10).position(x:inset,y:y)
                ForEach(presentation.legs) { leg in
                    let final=leg.end >= 1
                    Circle()
                        .fill(leg.state == .completed ? accent:Color.black.opacity(0.22))
                        .overlay {
                            Circle().strokeBorder(leg.state == .completed || leg.state == .shortened ? accent:.white.opacity(0.60),
                                                  lineWidth:1.4)
                        }
                        .overlay {
                            if leg.state == .shortened {
                                Capsule().fill(accent).frame(width:5,height:1.2).rotationEffect(.degrees(-45))
                            }
                        }
                        .frame(width:final ? 12:8,height:final ? 12:8)
                        .position(x:inset+width*CGFloat(leg.end),y:y)
                }
                Image(systemName:journey.statusSymbol)
                    .font(.system(size:13,weight:.semibold))
                    .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                    .animation(FocusMomentMotion.change(enabled:elaborate),value:journey.statusSymbol)
                    .foregroundStyle(.black.opacity(0.86))
                    .frame(width:27,height:27)
                    .background(momentTint,in:Circle())
                    .overlay {Circle().strokeBorder(.white.opacity(0.40),lineWidth:0.8)}
                    .position(x:inset+width*CGFloat(progress),y:y)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }.frame(height:32).allowsHitTesting(false).accessibilityHidden(true)
    }

    private func legLine(_ leg:FocusRoutePresentation.Leg,inset:CGFloat,width:CGFloat,y:CGFloat,
                         progress:Double)->some View {
        let start=inset+width*CGFloat(leg.start)
        let end=inset+width*CGFloat(leg.end)
        let filled=inset+width*CGFloat(leg.filledEnd(at:progress))
        let style=StrokeStyle(lineWidth:leg.kind == .stop ? 3:4,lineCap:.round,
                              dash:leg.kind == .stop ? [3,5]:[])
        return ZStack {
            Path {path in path.move(to:CGPoint(x:start,y:y));path.addLine(to:CGPoint(x:end,y:y))}
                .stroke(.white.opacity(leg.kind == .stop ? 0.34:0.25),style:style)
            if filled>start {
                Path {path in path.move(to:CGPoint(x:start,y:y));path.addLine(to:CGPoint(x:filled,y:y))}
                    .stroke(accent.opacity(leg.kind == .stop ? 0.72:0.97),style:style)
            }
        }
    }

    private func itineraryGlance(_ glance:FocusRoutePresentation.Glance)->some View {
        let layout = dynamicType.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment:.leading,spacing:7))
            : AnyLayout(HStackLayout(alignment:.center,spacing:9))
        return layout {
            VStack(alignment:.leading,spacing:2) {
                Text(glance.compactCurrentTitle).font(.footnote.weight(.semibold)).foregroundStyle(momentTint)
                    .lineLimit(dynamicType.isAccessibilitySize ? nil:2)
                Text(glance.compactCurrentDetail).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.90))
            }.frame(maxWidth:.infinity,alignment:.leading)
            if let nextTitle=glance.compactNextTitle {
                if !dynamicType.isAccessibilitySize {
                    Image(systemName:"arrow.right").font(.caption2).foregroundStyle(.white.opacity(0.48))
                }
                VStack(alignment:.leading,spacing:2) {
                    Text(nextTitle).font(.footnote.weight(.medium)).foregroundStyle(.white.opacity(0.96))
                        .lineLimit(dynamicType.isAccessibilitySize ? nil:2)
                    if let detail=glance.compactNextDetail {
                        Text(detail).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.88))
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
        .padding(.horizontal,5)
        .fixedSize(horizontal:false,vertical:true)
        #if DEBUG
        .onChange(of:glance,initial:true) { _, value in
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--preview-multi-route"),
               let bridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-") {
                if value.current.kind == .study,value.current.station==1,value.current.state == .completed,
                   value.compactCurrentTitle=="第1/2站完成 · 基础题",value.compactNextTitle=="下一步 · 停靠" {
                    _=bridge.publish("route-named-waiting")
                }
                if value.current.kind == .study,value.current.station==2,value.current.state == .current,
                   value.current.plannedMinutes==2,value.compactCurrentTitle=="第2/2站 · 错题复盘",
                   value.compactNextTitle=="本段完成即抵达" {
                    _=bridge.publish("route-named-next")
                }
            }
            #endif
            if ProcessInfo.processInfo.arguments.contains("--preview-multi-route"),
               value.current.kind == .stop,value.current.state == .current,
               value.current.station == 1,value.current.plannedMinutes == 1,
               value.next?.kind == .study,value.next?.station == 2,value.next?.plannedMinutes == 2,
               value.current.stationName == "基础题",value.next?.stationName == "错题复盘",
               value.compactCurrentTitle == "第1站停靠 · 基础题",value.compactCurrentDetail == "计划1分",
               value.compactNextTitle == "下一站 · 第2站 · 错题复盘",value.compactNextDetail == "计划2分" {
                Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                    .notice("compact journey glance mounted for actual stop and next study station")
                    #if targetEnvironment(simulator)
                    if let bridge=PureControlsCaptureBridge(argument:"--stopover-token",directoryPrefix:"early-stop-") {
                        _=bridge.publish("route-named-glance")
                        _=bridge.publish("route-glance")
                    }
                    #endif
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-train-window"),
               value.current.kind == .study,value.current.state == .current,
               value.current.station == 1,value.stationCount == 3,value.current.plannedMinutes == 25,
               value.next?.kind == .stop,value.next?.plannedMinutes == 5,
               value.compactCurrentTitle == "第1/3站",value.compactNextTitle == "下一步 · 停靠",
               value.compactCurrentDetail == "计划25分",value.compactNextDetail == "计划5分" {
                Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                    .notice("train concise actual station count and next planned stop summary mounted")
                RainLandscapeReceipt.publish("landscape-train-summary")
            }
        }
        #endif
    }

    private var itinerary:some View {
        HStack(spacing:compact ? 5:8) {
            ForEach(presentation.legs) { leg in
                let selected=leg.state == .current
                let done=leg.state == .completed
                HStack(spacing:3) {
                    Image(systemName:done ? "checkmark.circle.fill":(leg.state == .shortened ? "forward.end.fill":(leg.kind == .stop ? "cup.and.saucer.fill":"circle.fill")))
                        .font(.system(size:leg.kind == .stop || done ? 9:6,weight:.semibold))
                    Text(leg.title).font(.caption2.weight(selected ? .semibold:.medium)).monospacedDigit()
                }
                .foregroundStyle(selected ? momentTint:(done ? accent:.white.opacity(0.72)))
                .padding(.horizontal,compact ? 5:7).padding(.vertical,5)
                .background(selected ? momentTint.opacity(0.12):Color.clear,in:Capsule())
                .overlay {
                    if selected {Capsule().strokeBorder(momentTint.opacity(0.34),lineWidth:1)}
                }
                .fixedSize(horizontal:true,vertical:false)
            }
        }
    }
}

/// The left-side railway rail is a projection of the exact existing journey.
/// No extra ticks, imaginary distance, intermediate stations or stopwatch ETA.
struct VerticalJourneyRail:View {
    let journey:FocusJourney
    let accent:Color
    let tight:Bool
    let elaborate:Bool
    var approach:FocusArrivalApproachPhase = .hidden
    var approachSession:FocusSession?=nil
    private var presentation:FocusRoutePresentation {journey.routePresentation}

    var body:some View {
        VStack(spacing:5) {
            Text(presentation.startTitle == "起点" ? "始发":presentation.startTitle)
                .font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                .lineLimit(1).minimumScaleFactor(0.70)
            if let raw=journey.progress {
                let progress=MotionPolicy.normalizedProgress(raw)
                GeometryReader {geometry in
                    let mid=geometry.size.width/2
                    let inset=min(13,geometry.size.height/2)
                    let length=max(0,geometry.size.height-2*inset)
                    ZStack {
                        ForEach(presentation.legs) {leg in
                            segment(leg,mid:mid,inset:inset,length:length,progress:progress)
                        }
                        Circle().strokeBorder(.white.opacity(0.84),lineWidth:1.5)
                            .frame(width:10,height:10).position(x:mid,y:inset)
                        ForEach(presentation.legs) {leg in
                            let final=leg.end>=1
                            let lampLit=final && approach == .approaching
                            Circle().fill(lampLit ? FocusArrivalApproachAppearance.tint:
                                (leg.state == .completed ? accent:Color(red:0.08,green:0.12,blue:0.15)))
                                .overlay {Circle().strokeBorder(lampLit ? FocusArrivalApproachAppearance.tint:
                                    (leg.state == .completed || leg.state == .shortened ? accent:.white.opacity(0.72)),lineWidth:1.3)}
                                .overlay {
                                    if leg.state == .shortened {
                                        Capsule().fill(accent).frame(width:5,height:1.2).rotationEffect(.degrees(-45))
                                    }
                                }
                                .frame(width:final ? 13:8,height:final ? 13:8)
                                .position(x:mid,y:inset+CGFloat(leg.end)*length)
                        }
                        Image(systemName:journey.statusSymbol)
                            .font(.system(size:13,weight:.semibold))
                            .foregroundStyle(.black.opacity(0.88))
                            .frame(width:26,height:26)
                            // The moving marker may overlap the final dot;
                            // use the same warm tint on the original marker,
                            // not an extra glow or animation.
                            .background(approach == .approaching ? FocusArrivalApproachAppearance.tint:
                                FocusJourneyMomentStyle.tint(journey.signal,accent:accent),in:Circle())
                            .overlay {Circle().strokeBorder(.white.opacity(0.45),lineWidth:0.8)}
                            .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                            .animation(FocusMomentMotion.change(enabled:elaborate),value:journey.statusSymbol)
                            #if DEBUG && targetEnvironment(simulator)
                            .background {
                                if let approachSession,FocusArrivalApproachNativeSmoke.requested {
                                    NativeControlMountProbe(minimum:1) {id,view in
                                        FocusArrivalApproachNativeSmoke.shared.observe(id:id,view:view,part:.lamp,
                                            session:approachSession,phase:approach)
                                    }.allowsHitTesting(false).accessibilityHidden(true)
                                }
                            }
                            #endif
                            .position(x:mid,y:inset+CGFloat(progress)*length)
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                    #if DEBUG
                    .onChange(of:geometry.size.height>60 && geometry.size.width>20 &&
                              presentation.hasStations && presentation.isRunning && progress>0,initial:true) { _, measured in
                        if measured,ProcessInfo.processInfo.arguments.contains("--preview-train-window") {
                            Logger(subsystem:"com.focushaven.study",category:"RainOrientationSmoke")
                                .notice("train vertical rail mounted from actual focus journey")
                            RainLandscapeReceipt.publish("landscape-train-rail")
                        }
                    }
                    #endif
                }.frame(height:tight ? 94:152)
            }
            Text(presentation.endTitle == "本段终点" ? "终点":presentation.endTitle)
                .font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.85))
                .lineLimit(1).minimumScaleFactor(0.70)
        }.padding(.vertical,6)
            .allowsHitTesting(false)
            // The shared JourneyRoute still exposes actual percentage, cutoff,
            // current/next stations and leg state as a single accessible value.
            .accessibilityHidden(true)
    }

    private func segment(_ leg:FocusRoutePresentation.Leg,mid:CGFloat,inset:CGFloat,length:CGFloat,progress:Double)->some View {
        let start=inset+CGFloat(leg.start)*length
        let end=inset+CGFloat(leg.end)*length
        let filled=inset+CGFloat(leg.filledEnd(at:progress))*length
        let stroke=StrokeStyle(lineWidth:leg.kind == .stop ? 3:4,lineCap:.round,dash:leg.kind == .stop ? [3,5]:[])
        return ZStack {
            Path {path in path.move(to:CGPoint(x:mid,y:start));path.addLine(to:CGPoint(x:mid,y:end))}
                .stroke(.white.opacity(leg.kind == .stop ? 0.40:0.28),style:stroke)
            if filled>start {
                Path {path in path.move(to:CGPoint(x:mid,y:start));path.addLine(to:CGPoint(x:mid,y:filled))}
                    .stroke(accent.opacity(leg.kind == .stop ? 0.72:0.97),style:stroke)
            }
        }
    }
}
