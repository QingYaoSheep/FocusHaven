import SwiftUI

/// The homepage composes the same pure readout and actions used in fullscreen.
struct WindowlineFocusHero: View {
    let session: FocusSession
    let intention: String?
    let taskTitle: String?
    let accent: Color
    let wide: Bool
    let quiet: Bool
    let elaborate: Bool
    let style: ImmersiveDialStyle
    let completion: String?
    let pulseID: UUID?
    let pulseAt: Date?
    let onToggle: () -> Void
    let onReset: () -> Void
    let onSkipRest: () -> Void

    var body: some View {
        VStack(alignment:.center,spacing:wide ? 25:18) {
            WindowlineFocusReadout(session:session,intention:intention,taskTitle:taskTitle,
                                   accent:accent,quiet:quiet,elaborate:elaborate,style:style,
                                   completion:completion,pulseID:pulseID,pulseAt:pulseAt,
                                   clockSize:wide ? 124:86,tight:false,contextVisible:true)
            WindowlineFocusActions(session:session,accent:accent,elaborate:elaborate,
                                   onToggle:onToggle,onReset:onReset,onSkipRest:onSkipRest)
        }
        .padding(.horizontal,wide ? 24:10)
        .padding(.vertical,wide ? 24:12)
        .frame(maxWidth:700)
    }
}

/// A single low-frequency timeline for the real FocusSession. Configuration is
/// read-only; the view never owns a store, deadline, scene or playback request.
struct WindowlineFocusReadout: View {
    let session: FocusSession
    let intention: String?
    let taskTitle: String?
    let accent: Color
    let quiet: Bool
    let elaborate: Bool
    let style: ImmersiveDialStyle
    let completion: String?
    let pulseID: UUID?
    let pulseAt: Date?
    let clockSize: CGFloat
    let tight: Bool
    let contextVisible: Bool
    @Environment(\.scenePhase) private var phase
    @ScaledMetric(relativeTo:.largeTitle) private var scale:CGFloat=1

    private var effectiveStyle:ImmersiveDialStyle {
        if quiet || session.activeRoute != nil {return .journey}
        if !contextVisible && style == .orbit {return .minimal}
        return style
    }

    var body:some View {
        TimelineView(.animation(minimumInterval:quiet ? 1:0.5,paused:!session.isRunning || phase != .active)) { context in
            let now=context.date
            let journey=FocusJourney(session:session,intention:intention,taskTitle:taskTitle,at:now)
            let progress=session.mode == .stopwatch
                ? session.elapsedAt(now).truncatingRemainder(dividingBy:60)/60
                : session.progress(at:now)
            VStack(alignment:.center,spacing:tight ? 6:14) {
                if (contextVisible && effectiveStyle != .minimal) || effectiveStyle == .journey {
                    Text(journey.stage.rawValue)
                        .font(.caption.weight(.semibold)).tracking(2)
                        .foregroundStyle(accent)
                        .contentTransition(elaborate ? .opacity:.identity)
                        .animation(elaborate ? .easeOut(duration:0.22):nil,value:journey.stage)
                    Text(journey.destination)
                        .font(.system(size:tight ? 17:(clockSize >= 94 ? 30:24),weight:.medium,design:.rounded))
                        .multilineTextAlignment(.center).lineLimit(tight ? 1:2)
                        .accessibilityAddTraits(.isHeader)
                    if !tight,let route=session.activeRoute {
                        Text(route.stationLabel).font(.caption.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.70))
                    }
                }
                clock(Self.label(session.displaySeconds(at:now)),progress:progress)
                switch effectiveStyle {
                case .journey:
                    JourneyRoute(journey:journey,accent:accent,compact:tight || clockSize < 94,
                                 showsHeader:false,trackWidth:clockSize >= 94 ? 480:340)
                        .frame(maxWidth:.infinity,alignment:.center)
                case .line:
                    if session.mode != .stopwatch {
                        GeometryReader {geometry in
                            Capsule().fill(.white.opacity(0.14))
                                .overlay(alignment:.leading) {
                                    Capsule().fill(accent)
                                        .frame(width:geometry.size.width*min(1,max(0,progress)))
                                }
                        }.frame(maxWidth:300).frame(height:4).frame(maxWidth:.infinity)
                            .accessibilityLabel("计时进度")
                            .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
                    }
                case .orbit,.minimal:
                    EmptyView()
                }
                if contextVisible,let completion {
                    Text(completion).font(.caption.weight(.medium)).foregroundStyle(accent)
                        .lineLimit(tight ? 1:2)
                }
            }.frame(maxWidth:.infinity,alignment:.center)
        }
    }

    private func clock(_ time:String,progress:Double) -> some View {
        let orbit=effectiveStyle == .orbit
        let ringSize=min(tight ? 106:202,max(82,clockSize*1.95))
        let requested=clockSize*scale
        let fontSize=max(28,orbit ? min(requested,ringSize*0.40):requested)
        return ZStack {
            if orbit {
                FocusDial(progress:progress,accent:accent,active:session.isRunning,elaborate:elaborate)
                    .frame(width:ringSize,height:ringSize)
                    .accessibilityHidden(true)
            }
            Text(time)
                .font(.system(size:fontSize,weight:.ultraLight,design:.rounded))
                .monospacedDigit().contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(orbit ? 0.32:0.43)
                .frame(maxWidth:orbit ? ringSize*0.75:.infinity)
                .accessibilityLabel("计时器").accessibilityValue(time)
        }
        .frame(maxWidth:.infinity,minHeight:orbit ? ringSize:max(40,clockSize*0.88))
        .overlay {
            let halo=min(210,max(100,clockSize*1.8))
            CompletionHalo(token:pulseID,occurredAt:pulseAt,accent:accent,enabled:elaborate)
                .frame(width:halo,height:halo)
        }
    }

    static func label(_ seconds:Int) -> String {
        let value=max(0,seconds)
        if value >= 3600 {return String(format:"%d:%02d:%02d",value/3600,value/60%60,value%60)}
        return String(format:"%02d:%02d",value/60,value%60)
    }
}

/// These callbacks go back to the same StudyStore from either workspace.
struct WindowlineFocusActions:View {
    let session:FocusSession
    let accent:Color
    let elaborate:Bool
    let onToggle:()->Void
    let onReset:()->Void
    let onSkipRest:()->Void

    var body:some View {
        GlassEffectContainer(spacing:10) {
            HStack(spacing:10) {
                Button {
                    withAnimation(elaborate ? .spring(response:0.28,dampingFraction:1):nil) {onToggle()}
                } label: {
                    HStack(spacing:9) {
                        Image(systemName:session.isRunning ? "pause.fill" : (session.routeActionTitle == nil ? "play.fill":"tram.fill"))
                            .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                        Text(actionTitle).contentTransition(elaborate ? .opacity:.identity)
                    }
                    .font(.headline).lineLimit(1).minimumScaleFactor(0.72)
                    .frame(maxWidth:.infinity,minHeight:50)
                    .accessibilityElement(children:.ignore).accessibilityLabel(actionTitle)
                }.buttonStyle(.glassProminent).tint(accent).foregroundStyle(.black)
                Button(action:onReset) {
                    Image(systemName:"arrow.counterclockwise").frame(width:46,height:46)
                }.buttonStyle(.glass)
                    .accessibilityLabel(session.activeRoute != nil ? "结束当前旅途":"重置")
                if session.mode == .pomodoro && session.phase != .focus {
                    Button(action:onSkipRest) {
                        Image(systemName:"forward.end.fill").frame(width:44,height:44)
                    }.buttonStyle(.glass).accessibilityLabel("跳过休息")
                }
            }.frame(maxWidth:380).frame(maxWidth:.infinity)
        }
    }

    private var actionTitle:String {
        if session.isRunning {return "暂停"}
        if let title=session.routeActionTitle {return title}
        if session.elapsed > 0 && !session.finishedCountdown {return "继续"}
        return "出发"
    }
}

/// Collapsible preparation retains every existing route, mode and preset entry.
struct WindowlineFocusPreparation: View {
    let session: FocusSession
    let task: StudyTask?
    let accent: Color
    let elaborate: Bool
    let onRoutine: () -> Void
    let onMode: (TimerMode) -> Void
    let onPreset: (Int) -> Void
    let onCustom: () -> Void
    let onClearTask: () -> Void
    @Namespace private var presetSelection

    var body: some View {
        WindowlineFold(title:"旅程准备",summary:session.activeRoute?.stationLabel ?? session.mode.title,
                       symbol:"slider.horizontal.3",accent:accent,elaborate:elaborate,initiallyExpanded:true) {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Button(action:onRoutine) {Label("规划旅途与旅票",systemImage:"ticket")}
                        .buttonStyle(.glass).tint(accent)
                    Spacer(minLength:0)
                }
                if let task {
                    HStack(spacing:8) {
                        Label(task.title,systemImage:"scope")
                            .font(.caption.weight(.medium)).lineLimit(1)
                        Spacer(minLength:0)
                        Button(action:onClearTask) {
                            Image(systemName:"xmark.circle.fill").foregroundStyle(.secondary)
                                .frame(width:44,height:44)
                        }.buttonStyle(.plain).accessibilityLabel("取消关联任务")
                    }
                }
                if session.activeRoute == nil {
                    Picker("计时模式",selection:Binding(get:{session.mode},set:onMode)) {
                        ForEach(TimerMode.allCases) {mode in Text(mode.title).tag(mode)}
                    }.pickerStyle(.segmented).disabled(session.isRunning)
                        .accessibilityHint(session.isRunning ? "暂停计时后可切换模式":"")
                    if session.mode != .stopwatch { presetRow }
                    if session.mode == .pomodoro { pomodoroProgress }
                } else {
                    Text("每一站结束后，由你决定何时继续。重置可结束当前路线。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    private var presetRow: some View {
        HStack(spacing:6) {
            ForEach(session.quickPresetMinutes,id:\.self) { minutes in
                let selected = Int(session.duration/60) == minutes
                Button {onPreset(minutes)} label: {
                    Text("\(minutes)m").font(.caption.monospacedDigit().weight(.medium))
                        .frame(maxWidth:.infinity,minHeight:44)
                        .foregroundStyle(selected ? accent:.white.opacity(0.75))
                        .background {
                            if selected {
                                if elaborate {
                                    Capsule().fill(accent.opacity(0.20))
                                        .matchedGeometryEffect(id:"windowline-preset",in:presetSelection)
                                } else {Capsule().fill(accent.opacity(0.20))}
                            } else {Capsule().fill(.white.opacity(0.055))}
                        }
                }.buttonStyle(.plain).accessibilityLabel("\(minutes) 分钟")
                    .accessibilityAddTraits(selected ? .isSelected:[])
            }
            Menu {
                ForEach(session.additionalPresetMinutes,id:\.self) { minutes in
                    Button("\(minutes) 分钟") {onPreset(minutes)}
                }
                Button("自定义分钟数…",systemImage:"slider.horizontal.3",action:onCustom)
            } label: {
                Image(systemName:"ellipsis").font(.caption.weight(.semibold))
                    .frame(width:44,height:44).background(.white.opacity(0.055),in:Capsule())
                    .foregroundStyle(accent)
            }.accessibilityLabel("更多计时预设")
        }.disabled(session.isRunning).opacity(session.isRunning ? 0.55:1)
    }

    private var pomodoroProgress: some View {
        HStack(spacing:6) {
            ForEach(0..<session.rules.roundsPerLongBreak,id:\.self) { i in
                Capsule().fill(i < session.cycleProgress ? accent:.white.opacity(0.14)).frame(height:3)
            }
            Text("\(session.cycleProgress)/\(session.rules.roundsPerLongBreak)")
                .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
        }.accessibilityLabel("当前番茄组进度")
    }
}
