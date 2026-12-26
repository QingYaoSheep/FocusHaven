import SwiftUI
#if DEBUG
import OSLog
#endif

/// Independent sleep workspace: an absolute audio cutoff plus a visual rest
/// space. It never modifies the study timer or Apple Music playback.
struct SleepStudioView:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let elaborate:Bool
    let compact:Bool
    let quiet:Bool
    let onPresets:()->Void
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    var body:some View {
        VStack(spacing:compact ? 14:20) {
            HStack(spacing:10) {
                VStack(alignment:.leading,spacing:4) {
                    Text("夜间静息").font(.title2.weight(.semibold))
                    Text("慢慢放下今天，让声音自然渐弱。").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {onPresets()} label: {
                    Label("音景收藏",systemImage:"bookmark.fill").font(.caption.weight(.medium))
                        .padding(.horizontal,7).padding(.vertical,4)
                }.buttonStyle(.glass).tint(scene.accent)
            }
            SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,
                           breathing:breathing && sound.sleepCompletedAt == nil,elaborate:elaborate,quiet:quiet,diameter:compact ? 206:250)
                .frame(maxWidth:.infinity)
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate)
            HStack(alignment:.center) {
                Image(systemName:"sun.min").foregroundStyle(.secondary).font(.caption)
                Slider(value:$sleepDim,in:0...0.65).tint(scene.accent).accessibilityLabel("助眠背景暗度")
                Image(systemName:"moon.fill").foregroundStyle(.secondary).font(.caption)
            }.padding(.horizontal,8)
            SleepWindDownSettings(accent:scene.accent)
            Text("仅调暗应用内背景，到时停止环境音，不影响 Apple Music 或专注计时。")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.padding(compact ? 16:22).modifier(Panel())
    }
}

/// One-second deadline display; animated orbit is a separate lightweight layer.
struct SleepClockFace:View {
    @Bindable var sound:AmbientSound
    let minutes:Int
    let scene:AmbientScene
    let breathing:Bool
    let elaborate:Bool
    var quiet=false
    let diameter:CGFloat
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimLead") private var lead=10
    var body:some View {
        ZStack {
            if !quiet {
                RestOrbit(accent:scene.accent,enabled:breathing,elaborate:elaborate)
                    .frame(width:diameter,height:diameter)
            }
            if sound.sleepTimer.isActive {
                TimelineView(.periodic(from:.now,by:1)) {time in
                    face(seconds:sound.sleepTimer.remaining(at:time.date),
                         remaining:sound.sleepTimer.remainingFraction(at:time.date))
                }
            } else {
                face(seconds:sound.sleepCompletedAt != nil ? 0:Double(minutes*60),
                     remaining:sound.sleepCompletedAt != nil ? 0:1)
            }
        }.frame(width:diameter,height:diameter)
            .accessibilityElement(children:.combine)
    }
    private func face(seconds:Double,remaining:Double)->some View {
        ZStack {
            if !quiet {
            Circle().stroke(.white.opacity(0.09),lineWidth:1.5)
            Circle().trim(from:0,to:remaining).stroke(
                AngularGradient(colors:[scene.accent.opacity(0.22),scene.accent.opacity(0.85),.white.opacity(0.72)],
                                center:.center,startAngle:.degrees(-90),endAngle:.degrees(270)),
                style:StrokeStyle(lineWidth:3,lineCap:.round))
                .rotationEffect(.degrees(-90))
                .animation(elaborate ? .easeInOut(duration:0.26):nil,value:remaining)
            }
            VStack(spacing:7) {
                Image(systemName:"moon.stars.fill").font(.system(size:25,weight:.light))
                    .foregroundStyle(scene.accent)
                Text(SleepRoutine.label(seconds:seconds))
                    .font(.system(size:diameter*0.22,weight:.light,design:.rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .animation(elaborate ? .easeOut(duration:0.22):nil,value:Int(seconds.rounded(.up)))
                Text(sound.isAwaitingResume ? "等待声音恢复":
                     (sound.sleepTimer.isActive ? (quiet ? "静听中 · 至环境音停止":(autoDim && seconds<=Double(lead*60) ? "背景渐暗中":"至环境音停止")):
                      (sound.sleepCompletedAt != nil ? "助眠已结束":"准备好时开始")))
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(18)
        }.frame(width:diameter-24,height:diameter-24)
    }
}

/// Rest motion is optional and isolated: animate only scale and opacity of
/// a few circles, with no video decoder, blur animation or layout invalidation.
private struct RestOrbit:View {
    let accent:Color
    let enabled:Bool
    let elaborate:Bool
    @Environment(\.scenePhase) private var phase
    var body:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[accent.opacity(0.15),accent.opacity(0.03),.clear],
                                         center:.center,startRadius:4,endRadius:132))
            if enabled && elaborate && phase == .active {
                TimelineView(.animation(minimumInterval:1.0/30.0)) {time in
                    let wave=(sin(time.date.timeIntervalSinceReferenceDate*2*Double.pi/8)+1)*0.5
                    Circle().stroke(accent.opacity(0.12+wave*0.10),lineWidth:1.4)
                        .scaleEffect(0.80+wave*0.18)
                    Circle().stroke(accent.opacity(0.06+wave*0.08),lineWidth:1)
                        .scaleEffect(0.90+wave*0.17)
                    Circle().trim(from:0.06,to:0.23)
                        .stroke(AngularGradient(colors:[accent.opacity(0.08),accent.opacity(0.40),.clear],center:.center),
                                style:StrokeStyle(lineWidth:1.5,lineCap:.round))
                        .rotationEffect(.degrees(time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy:18)/18*360))
                        .scaleEffect(0.91+wave*0.07)
                }
            } else {
                Circle().stroke(accent.opacity(0.13),lineWidth:1)
                Circle().stroke(accent.opacity(0.055),lineWidth:1).scaleEffect(1.06)
            }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Used by both the home sleep space and the full-screen sleep sanctuary.
/// Preferences are local; changing the duration does not start or reset audio.
struct SleepSessionControls:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @Namespace private var durationSelection
    @State private var custom=false
    var body:some View {
        VStack(spacing:11) {
            HStack(spacing:5) {
                ForEach(SleepRoutine.presets,id:\.self) {value in
                    Button {
                        withAnimation(elaborate ? .spring(response:0.30,dampingFraction:0.92):nil) {minutes=value}
                    } label: {
                        Text("\(value)m").font(.caption.weight(.medium)).monospacedDigit()
                            .frame(maxWidth:.infinity,minHeight:34)
                            .foregroundStyle(minutes==value ? scene.accent:.white.opacity(0.8))
                            .background {
                                if value==minutes {
                                    if elaborate {
                                        Capsule().fill(scene.accent.opacity(0.19)).matchedGeometryEffect(id:"sleep-duration",in:durationSelection)
                                    } else {Capsule().fill(scene.accent.opacity(0.19))}
                                }
                            }
                    }.buttonStyle(.plain).accessibilityLabel("\(value)分钟")
                        .accessibilityAddTraits(minutes==value ? .isSelected:[])
                }
                Button {custom=true} label: {
                    Image(systemName:"ellipsis").frame(width:32,height:34)
                }.buttonStyle(.glass).accessibilityLabel("自定义助眠时长")
            }.padding(4).background(.white.opacity(0.055),in:Capsule())
                .disabled(sound.sleepTimer.isActive)
            HStack {
                Menu {
                    Picker("结束渐弱",selection:$sound.sleepFadeSeconds) {
                        ForEach(AmbientSound.supportedSleepFades,id:\.self) {v in
                            Text(v==0 ? "立即停止":"\(v) 秒").tag(v)
                        }
                    }
                } label: {
                    Label(sound.sleepFadeSeconds==0 ? "立即停止":"渐弱 \(sound.sleepFadeSeconds)s",systemImage:"waveform.path")
                        .font(.caption).padding(.horizontal,9).padding(.vertical,7)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                Spacer(minLength:3)
                Button {
                    withAnimation(elaborate ? .spring(response:0.32,dampingFraction:0.9):nil) {breathing.toggle()}
                } label: {
                    Label(breathing ? "呼吸光环开启":"呼吸光环",systemImage:"wind")
                        .font(.caption).foregroundStyle(breathing ? scene.accent:.white.opacity(0.8))
                        .padding(.horizontal,9).padding(.vertical,7)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                    .accessibilityValue(breathing ? "开启":"关闭")
            }
            Button {
                if sound.sleepTimer.isActive {sound.stop()}
                else {sound.startSleepTimer(minutes:SleepRoutine.clampedMinutes(minutes),scene:scene)}
            } label: {
                Label(sound.sleepTimer.isActive ? "结束助眠":(sound.sleepCompletedAt != nil ? "开始下一次":"开始助眠"),
                      systemImage:sound.sleepTimer.isActive ? "stop.fill":"moon.stars.fill")
                    .font(.headline).frame(maxWidth:.infinity).padding(.vertical,8)
                    .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
            }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
        }.sheet(isPresented:$custom) {
            NavigationStack {
                Form {
                    Section("时长") {
                        Text("\(SleepRoutine.clampedMinutes(minutes)) 分钟").font(.largeTitle).monospacedDigit()
                        Slider(value:Binding(get:{Double(SleepRoutine.clampedMinutes(minutes))},set:{minutes=Int($0.rounded())}),
                               in:1...180,step:1).tint(scene.accent)
                        Stepper("精确调整",value:Binding(get:{SleepRoutine.clampedMinutes(minutes)},set:{minutes=$0}),in:1...180)
                    }
                }.navigationTitle("自定义助眠时长").navigationBarTitleDisplayMode(.inline)
                    .toolbar {ToolbarItem(placement:.confirmationAction) {Button("完成") {custom=false}}}
            }.presentationDetents([.medium])
        }
    }
}

/// The full-screen sleep sanctuary shows only sleep state and optional controls.
/// No changes to system brightness, device settings or the focus timer.
struct SleepImmersiveView:View {
    @Bindable var sound:AmbientSound
    let presets:ScenePresetStore
    @State private var presetLibrary=false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("scene.v1") private var sceneKey=AmbientScene.rain.rawValue
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var dim=0.24
    @AppStorage("sleep.blankOnComplete") private var blankOnComplete=false
    @AppStorage("sleep.quietWindow") private var quiet=false
    private var curtainVisible:Bool {
        SleepWindDownPolicy.curtainVisible(enabled:blankOnComplete,completedAt:sound.sleepCompletedAt,dismissedAt:sound.dismissedSleepCurtainAt)
    }
    @AppStorage("appearance.economyRendering") private var economy=false
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    @State private var lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var chrome=true
    #if DEBUG
    @State private var windDownPreview=false
    #endif
    private var scene:AmbientScene {AmbientScene(rawValue:sceneKey) ?? .rain}
    private var elaborate:Bool {!quiet && MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,lowPower:lowPower)}
    var body:some View {
        GeometryReader {g in
            ZStack {
                SceneBackdrop(scene:scene,animate:sound.sleepCompletedAt == nil,quiet:quiet)
                if !quiet { SleepDimmingLayer(sound:sound) }
                VStack(spacing:12) {
                    HStack {
                        Button {dismiss()} label: {Image(systemName:"arrow.down.right.and.arrow.up.left").frame(width:44,height:44)}
                            .buttonStyle(.glass).accessibilityLabel("退出助眠全屏")
                        Spacer()
                        if chrome {
                            Menu {
                                Button(quiet ? "恢复动态背景":"开启静听模式",systemImage:"headphones") {quiet.toggle()}
                                ForEach(AmbientScene.allCases) {item in
                                    Button(item.title,systemImage:item.symbol) {sceneKey=item.rawValue;sound.changeScene(item)}
                                }
                            } label: {Label(quiet ? "静听模式":scene.title,systemImage:quiet ? "headphones":scene.symbol).font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)}
                        }
                        Spacer()
                        Button {
                            withAnimation(elaborate ? .spring(response:0.36,dampingFraction:0.9):nil) {chrome.toggle()}
                        } label: {Image(systemName:chrome ? "eye.slash":"eye").frame(width:44,height:44)}
                            .buttonStyle(.glass).accessibilityLabel(chrome ? "隐藏助眠控件":"显示助眠控件")
                    }
                    Spacer(minLength:4)
                    SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,breathing:breathing && sound.sleepCompletedAt == nil,
                                   elaborate:elaborate,quiet:quiet,diameter:min(304,g.size.width*0.75,g.size.height*0.47))
                    Spacer(minLength:4)
                    if chrome {
                        ViewThatFits(in:.vertical) {
                            VStack(spacing:13) {SleepSessionControls(sound:sound,scene:scene,compact:true,elaborate:elaborate);soundRow}
                            ScrollView {VStack(spacing:10) {SleepSessionControls(sound:sound,scene:scene,compact:true,elaborate:elaborate);soundRow}}
                                .scrollIndicators(.hidden).frame(maxHeight:180)
                        }.frame(maxWidth:430)
                            .padding(12).modifier(Panel())
                            .transition(elaborate ? .opacity.combined(with:.offset(y:14)):.identity)
                        NowPlayingBar(immersive:true,quiet:quiet).frame(maxWidth:500)
                    }
                }.padding(.horizontal,18).padding(.vertical,12)
            }
        }.statusBarHidden(true)
            .overlay {
                if curtainVisible {
                    SleepCompletionCurtain {
                        withAnimation(elaborate ? .easeOut(duration:0.35):nil) {sound.dismissSleepCurtain()}
                    }.transition(.opacity)
                        .onAppear {
                            #if DEBUG
                            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                                let log=Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
                                log.notice("sleep curtain appeared")
                                // DEBUG only: keep the real, naturally completed curtain
                                // visible long enough for a loaded simulator to capture it.
                                Task { @MainActor in
                                    try? await Task.sleep(for:.seconds(30))
                                    guard !Task.isCancelled,curtainVisible else {return}
                                    sound.dismissSleepCurtain()
                                    if !curtainVisible {log.notice("sleep curtain dismissed")}
                                }
                            }
                            #endif
                        }
                }
            }
            .animation(elaborate ? .easeInOut(duration:0.8):nil,value:curtainVisible)
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),!windDownPreview {
                    windDownPreview=true
                    Task { @MainActor in
                        try? await Task.sleep(for:.seconds(2))
                        guard !Task.isCancelled else {return}
                        blankOnComplete=true
                        sound.previewWindDown(scene:scene)
                    }
                }
                #endif
            }
            .sheet(isPresented:$presetLibrary) {
                ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:.sleep)
            }
            .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) {_ in
                lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
            }
            .alert("环境音",isPresented:Binding(get:{sound.errorMessage != nil},set:{if !$0 {sound.errorMessage=nil}})) {
                Button("好",role:.cancel) {sound.errorMessage=nil}
            } message: {Text(sound.errorMessage ?? "")}
    }
    private var soundRow:some View {
        HStack {
            AmbientSourceControl(sound:sound,scene:scene)
            Spacer(minLength:4)
            Image(systemName:"moon.fill").font(.caption).foregroundStyle(.secondary)
            Slider(value:$dim,in:0...0.65).tint(scene.accent).accessibilityLabel("助眠背景暗度")
        }
    }
}
