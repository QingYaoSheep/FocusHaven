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
    var short=false
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    var body:some View {
        VStack(spacing:short ? 5:(compact ? 15:20)) {
            Text(sound.sleepTimer.isActive ? "静夜旅程":"准备入夜")
                .font(.caption.weight(.semibold)).tracking(2).foregroundStyle(scene.accent)
                .accessibilityAddTraits(short ? .isHeader:[])
            if !short {
                Text("让声音陪你慢慢入夜")
                    .font(.system(size:compact ? 24:30,weight:.medium,design:.rounded))
                    .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader)
            }
            SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,
                           breathing:breathing && sound.sleepCompletedAt == nil,elaborate:elaborate,
                           quiet:quiet,diameter:short ? 152:(compact ? 226:338),windowline:true)
                .frame(maxWidth:.infinity)
            if sound.isSleepNightWindowVisible && !manualQuiet {
                Button("本次恢复背景",systemImage:"photo") {sound.restoreSleepNightWindow()}
                    .font(.caption.weight(.medium)).buttonStyle(.glass).tint(scene.accent)
            }
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate,showsOptions:false)
                .frame(maxWidth:340)
        }.padding(.vertical,short ? 2:16).frame(maxWidth:700)
    }
}

/// The expanded night preparation lane is intentionally separate from the clock.
struct SleepSetupPanel:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    @AppStorage("appearance.sleepDim") private var sleepDim=0.24
    @State private var exactPanel=false
    var body:some View {
        VStack(spacing:14) {
            SleepSessionControls(sound:sound,scene:scene,compact:compact,elaborate:elaborate,showsPrimary:false)
            if !sound.sleepTimer.isActive {
                Button {exactPanel=true} label: {
                    Label("按时刻停止…",systemImage:"clock")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
                }.buttonStyle(.plain).foregroundStyle(scene.accent)
                    .accessibilityHint("选择具体日期与时间，然后明确开始环境音助眠")
            }
            HStack {
                Image(systemName:"sun.min").foregroundStyle(.secondary)
                Slider(value:$sleepDim,in:0...0.65).tint(scene.accent).accessibilityLabel("助眠背景暗度")
                Image(systemName:"moon.fill").foregroundStyle(.secondary)
            }
            SleepWindDownSettings(sound:sound,accent:scene.accent)
            AmbientOutputStatusLine(status:sound.outputPresentation)
            if let deadline=sound.sleepTimer.deadline {
                SleepCancellationControl(sound:sound,deadline:deadline,accent:scene.accent)
            }
            Text("仅调暗应用内背景，到时停止环境音，不影响 Apple Music 或专注计时。")
                .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }.sheet(isPresented:$exactPanel) {SleepExactCutoffSheet(sound:sound,scene:scene)}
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
    var windowline=false
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimLead") private var lead=10
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    @Environment(\.dynamicTypeSize) private var dynamicType
    var body:some View {
        ZStack {
            if !quiet && (!windowline || breathing) {
                RestOrbit(accent:scene.accent,enabled:breathing,elaborate:elaborate)
                    .frame(width:diameter,height:diameter)
            }
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,
                                                           needsTime:sound.sleepTimer.isActive) {
                TimelineView(.periodic(from:.now,by:1)) {time in
                    face(seconds:sound.sleepTimer.remaining(at:time.date),
                         remaining:sound.sleepTimer.remainingFraction(at:time.date))
                }
            } else if sound.sleepTimer.isActive {
                face(seconds:sound.sleepTimer.remaining(at:.now),
                     remaining:sound.sleepTimer.remainingFraction(at:.now))
            } else {
                face(seconds:sound.sleepCompletedAt != nil ? 0:Double(minutes*60),
                     remaining:sound.sleepCompletedAt != nil ? 0:1)
            }
        }.frame(width:diameter,height:dynamicType.isAccessibilitySize ? nil:diameter)
            .frame(minHeight:diameter)
    }
    private func face(seconds:Double,remaining:Double)->some View {
        let stage = SleepNightJourneyStage.resolve(active:sound.sleepTimer.isActive,
                                                   completed:sound.sleepCompletedAt != nil,
                                                   remaining:seconds,quiet:quiet,
                                                   dimming:autoDim && seconds <= SleepWindDownPolicy.fadeDuration(lead),
                                                   fadeSeconds:SleepRoutine.normalizedFade(sound.sleepFadeSeconds))
        let status:String
        if !sound.sleepTimer.isActive && sound.sleepCompletedAt == nil && sound.hasPlaybackRequest {
            status=sound.isAwaitingResume ? "等待声音恢复 · 无定时":"环境音播放中 · 无定时"
        } else {
            status=stage.readoutStatus(quiet:quiet,awaitingResume:sound.isAwaitingResume)
        }
        let endpoint=JourneyEndpoint.sleep(sound.sleepTimer)
        return ZStack {
            if !quiet && !windowline {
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
                    .font(JourneyClockStyle.font(size:diameter*(windowline ? 0.33:0.22),compact:!windowline))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                    .contentTransition(elaborate && !quiet ? .numericText(countsDown:true):.identity)
                    .animation(elaborate && !quiet ? .easeOut(duration:0.14):nil,value:SleepRoutine.displaySeconds(seconds))
                // Very short landscape windows have room for one secondary
                // line. Keep interruption status there; the spoken value still
                // includes both status and the absolute cutoff.
                let roomForBoth=diameter>=160 || dynamicType.isAccessibilitySize
                if roomForBoth || endpoint == nil || sound.isAwaitingResume {
                    Text(status)
                        .font(.caption).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                }
                if let endpoint,roomForBoth || !sound.isAwaitingResume {
                    JourneyDeadlineLabel(endpoint:endpoint,accent:scene.accent)
                }
            }.padding(18)
        }.frame(width:diameter-24,height:dynamicType.isAccessibilitySize ? nil:diameter-24)
            .frame(minHeight:diameter-24)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("助眠计时器")
            .accessibilityValue([TimerAccessibilityText.duration(seconds:SleepRoutine.displaySeconds(seconds)),status,
                                 endpoint?.label(relativeTo:.now)].compactMap{$0}.joined(separator:"，"))
    }
}

/// Rest motion is optional and isolated: animate only scale and opacity of
/// a few circles, with no video decoder, blur animation or layout invalidation.
private struct RestOrbit:View {
    let accent:Color
    let enabled:Bool
    let elaborate:Bool
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    var body:some View {
        ZStack {
            Circle().fill(RadialGradient(colors:[accent.opacity(0.15),accent.opacity(0.03),.clear],
                                         center:.center,startRadius:4,endRadius:132))
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,needsTime:enabled && elaborate) {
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

/// Both menu and studio use the same two explicit actions. The immediate
/// stop is always available without a confirmation or new playback request.
@MainActor enum SleepControlActions {
    static func stopNow(_ sound:AmbientSound) {sound.stop()}
    @discardableResult static func cancelOnly(_ sound:AmbientSound,deadline:Date)->Bool {
        sound.cancelSleepTimerKeepingSound(expectedDeadline:deadline)
    }
}

/// A secondary control in the already expanded night settings, not another
/// persistent control on the main stage. Explain the existing gain and quiet
/// behavior before the user chooses to remove the cutoff.
private struct SleepCancellationControl:View {
    let sound:AmbientSound
    let deadline:Date
    let accent:Color
    #if DEBUG && targetEnvironment(simulator)
    @State private var didRunControlPreview=false
    #endif

    private var explanation:String {
        if sound.isAwaitingResume {
            return "保留原恢复意图，不会立即播放；自动静听结束，手动静听不变。"
        }
        if sound.isPlaying {
            return "环境音继续，回到设定音量；自动静听结束，手动静听不变。"
        }
        return "不启动环境音；自动静听结束，手动静听不变。"
    }
    var body:some View {
        VStack(alignment:.leading,spacing:4) {
            Button {SleepControlActions.cancelOnly(sound,deadline:deadline)} label: {
                Label("仅取消定时",systemImage:"timer")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth:.infinity,minHeight:44,alignment:.leading)
            }.buttonStyle(.plain).foregroundStyle(accent)
                .accessibilityHint(explanation)
            Text(explanation).font(.caption2).foregroundStyle(.secondary)
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            guard ProcessInfo.processInfo.arguments.contains("--preview-night-timeline"),!didRunControlPreview else {return}
            didRunControlPreview=true
            await verifyControlsAfterCapture()
        }
        #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyControlsAfterCapture() async {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:"--night-controls-token"),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return}
        let token=args[i+1],pid=ProcessInfo.processInfo.processIdentifier
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("night-controls-"+token,isDirectory:true)
        let ack=folder.appendingPathComponent("captured")
        let log=Logger(subsystem:"com.focushaven.study",category:"SleepTimelineSmoke")
        do {try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)}
        catch {log.error("night controls capture directory unavailable");return}
        // Existing active timeline screenshot is captured and checked first.
        // Use the same PID/token, then invoke both visible action handlers.
        for _ in 0..<720 {
            guard !Task.isCancelled,sound.sleepTimer.deadline == deadline else {return}
            if (try? String(contentsOf:ack,encoding:.utf8)) == "\(pid) \(token) captured\n" {
                guard let before=sound.previewSleepControlAudio(),
                      SleepControlActions.cancelOnly(sound,deadline:deadline),
                      !sound.sleepTimer.isActive,sound.sleepCompletedAt == nil,!sound.isSleepNightWindowVisible,
                      sound.previewSleepControlAudio() == before else {
                    log.error("cancel-only changed real sound or fabricated completion");return
                }
                log.notice("night controls cancel-only removed cutoff and retained both original playing sources")
                SleepControlActions.stopNow(sound)
                guard sound.previewSleepControlStopped() else {
                    log.error("immediate stop retained sound, intent or timer");return
                }
                log.notice("night controls immediate stop released both players without false completion")
                return
            }
            try? await Task.sleep(for:.milliseconds(250))
        }
        log.error("night controls host capture was not acknowledged")
    }
    #endif
}

/// Used by both the home sleep space and the full-screen sleep sanctuary.
/// Preferences are local; changing the duration does not start or reset audio.
struct SleepSessionControls:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let compact:Bool
    let elaborate:Bool
    var showsOptions=true
    var showsPrimary=true
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @Namespace private var durationSelection
    @State private var custom=false
    @Environment(\.dynamicTypeSize) private var dynamicType
    var body:some View {
        VStack(spacing:11) {
            if showsOptions {
            if dynamicType.isAccessibilitySize {
                Menu {
                    ForEach(SleepRoutine.presets,id:\.self) {value in
                        Button("\(value) 分钟") {minutes=value}
                    }
                    Button("自定义助眠时长…") {custom=true}
                } label: {
                    Label("\(SleepRoutine.clampedMinutes(minutes)) 分钟",systemImage:"timer")
                        .font(.body).frame(maxWidth:.infinity,minHeight:44)
                }.buttonStyle(.glass).disabled(sound.sleepTimer.isActive)
                    .accessibilityLabel("助眠时长")
                    .accessibilityValue("\(SleepRoutine.clampedMinutes(minutes)) 分钟")
            } else {
            HStack(spacing:5) {
                ForEach(SleepRoutine.presets,id:\.self) {value in
                    Button {
                        withAnimation(elaborate ? .spring(response:0.30,dampingFraction:0.92):nil) {minutes=value}
                    } label: {
                        Text("\(value)m").font(.caption.weight(.medium)).monospacedDigit()
                            .frame(maxWidth:.infinity,minHeight:44).contentShape(Rectangle())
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
                    Image(systemName:"ellipsis").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("自定义助眠时长")
            }.padding(4).background(.white.opacity(0.055),in:Capsule())
                .disabled(sound.sleepTimer.isActive)
            }
            let arrangement = dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:8)):AnyLayout(HStackLayout(spacing:3))
            arrangement {
                Menu {
                    Picker("结束渐弱",selection:$sound.sleepFadeSeconds) {
                        ForEach(AmbientSound.supportedSleepFades,id:\.self) {v in
                            Text(v==0 ? "立即停止":"\(v) 秒").tag(v)
                        }
                    }
                } label: {
                    Label(sound.sleepFadeSeconds==0 ? "立即停止":"渐弱 \(sound.sleepFadeSeconds)s",systemImage:"waveform.path")
                        .font(.caption).padding(.horizontal,9).frame(minHeight:44)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                if !dynamicType.isAccessibilitySize {Spacer(minLength:3)}
                Button {
                    withAnimation(elaborate ? .spring(response:0.32,dampingFraction:0.9):nil) {breathing.toggle()}
                } label: {
                    Label(breathing ? "呼吸光环开启":"呼吸光环",systemImage:"wind")
                        .font(.caption).foregroundStyle(breathing ? scene.accent:.white.opacity(0.8))
                        .padding(.horizontal,9).frame(minHeight:44)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                    .accessibilityLabel("呼吸光环")
                    .accessibilityValue(breathing ? "开启":"关闭")
            }
            }
            if showsPrimary {
                let layout=dynamicType.isAccessibilitySize
                    ? AnyLayout(VStackLayout(spacing:7)):AnyLayout(HStackLayout(spacing:7))
                layout {
                    Button {
                        if sound.sleepTimer.isActive {SleepControlActions.stopNow(sound)}
                        else {sound.startSleepTimer(minutes:SleepRoutine.clampedMinutes(minutes),scene:scene)}
                    } label: {
                        FocusMomentLabel(title:sound.sleepTimer.isActive ? "立即停止环境音":(sound.sleepCompletedAt != nil ? "开始下一次":"开始助眠"),
                            symbol:sound.sleepTimer.isActive ? "stop.fill":"moon.stars.fill",elaborate:elaborate)
                            .font(.headline).frame(maxWidth:.infinity).padding(.vertical,8)
                    }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                        .accessibilityHint(sound.sleepTimer.isActive ? "同时结束本次定时，取消等待恢复的环境音，不影响 Apple Music 或专注计时":"明确开始新的助眠定时")
                    // Undated ambient audio must remain immediately stoppable,
                    // even after the user deliberately removes its cutoff.
                    if !sound.sleepTimer.isActive && sound.hasPlaybackRequest {
                        Button {SleepControlActions.stopNow(sound)} label: {
                            Label("停声",systemImage:"stop.fill")
                                .font(.caption.weight(.medium)).frame(minHeight:44)
                                .padding(.horizontal,6)
                        }.buttonStyle(.glass)
                            .accessibilityLabel("立即停止环境音")
                            .accessibilityHint("停止静屿环境音，不影响 Apple Music 或专注计时")
                    }
                }
            }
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

#if DEBUG && targetEnvironment(simulator)
/// A per-launch token and actual process ID bind host acknowledgements to the
/// real simulator UI session. These files never exist in a Release build.
@MainActor private struct WindDownCaptureBridge {
    let token:String
    let directory:URL
    let pid:Int32
    init?() {
        let args=ProcessInfo.processInfo.arguments
        guard let i=args.firstIndex(of:"--wind-down-token"),args.indices.contains(i+1),
              let uuid=UUID(uuidString:args[i+1]),uuid.uuidString.lowercased()==args[i+1] else {return nil}
        token=args[i+1]
        pid=ProcessInfo.processInfo.processIdentifier
        directory=FileManager.default.temporaryDirectory.appendingPathComponent("wind-down-\(token)",isDirectory:true)
        do {try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)}
        catch {return nil}
    }
    private func payload(_ phase:String)->String {"\(pid) \(token) \(phase)\n"}
    func publish(_ phase:String)->Bool {
        do {
            try Data(payload(phase).utf8).write(to:directory.appendingPathComponent(phase),options:.atomic)
            return true
        } catch {return false}
    }
    func received(_ phase:String)->Bool {
        (try? String(contentsOf:directory.appendingPathComponent(phase),encoding:.utf8)) == payload(phase)
    }
    func wait(seconds:TimeInterval,condition:()->Bool) async -> Bool {
        let end=Date.now.addingTimeInterval(seconds)
        while !Task.isCancelled && Date.now < end {
            if condition() {return true}
            do {try await Task.sleep(for:.milliseconds(200))} catch {return false}
        }
        return false
    }
    func fail(_ message:String) {
        Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke").error("capture handshake failed: \(message,privacy:.public)")
        _ = publish("failure")
    }
}
#endif

/// The full-screen sleep sanctuary shows only sleep state and optional controls.
/// No changes to system brightness, device settings or the focus timer.
struct SleepImmersiveView:View {
    @Bindable var sound:AmbientSound
    let presets:ScenePresetStore
    @State private var presetLibrary=false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("scene.v1") private var sceneKey=AmbientScene.rain.rawValue
    @AppStorage("sleep.durationMinutes") private var minutes=30
    @AppStorage("sleep.breathing") private var breathing=false
    @AppStorage("appearance.sleepDim") private var dim=0.24
    @AppStorage("sleep.blankOnComplete") private var blankOnComplete=false
    @AppStorage("sleep.quietWindow") private var manualQuiet=false
    @AppStorage("sleep.stillScene") private var still=false
    private var automaticNightWindow:Bool {sound.isSleepNightWindowVisible}
    private var quiet:Bool {manualQuiet || automaticNightWindow}
    private var curtainVisible:Bool {
        SleepWindDownPolicy.curtainVisible(enabled:blankOnComplete,completedAt:sound.sleepCompletedAt,dismissedAt:sound.dismissedSleepCurtainAt)
    }
    @AppStorage("appearance.economyRendering") private var economy=false
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    @State private var lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var chrome=true
    @State private var nightDetails=false
    #if DEBUG && targetEnvironment(simulator)
    @State private var windDownCurtainMounted=false
    @State private var windDownActiveReadoutMounted=false
    #endif
    private var scene:AmbientScene {AmbientScene(rawValue:sceneKey) ?? .rain}
    private var elaborate:Bool {!quiet && MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,lowPower:lowPower)}
    var body:some View {
        GeometryReader {geometry in
            let size=geometry.size
            let short=size.height<510
            let horizontal=size.width>size.height*1.15
            ZStack {
                SceneBackdrop(scene:scene,animate:sound.sleepCompletedAt == nil,quiet:quiet,still:still)
                if !quiet {
                    WindowlineSceneScrim(sleeping:true)
                    SleepDimmingLayer(sound:sound)
                }
                VStack(spacing:short ? 5:10) {
                    sleepToolbar
                    sleepContent(size:size,wideAndShort:horizontal && short)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),sound.sleepTimer.isActive {
                                Color.clear.allowsHitTesting(false).accessibilityHidden(true)
                                    .onAppear {windDownActiveReadoutMounted=true}
                                    .onDisappear {windDownActiveReadoutMounted=false}
                            }
                        }
                        #endif
                    NowPlayingBar(immersive:true,quiet:quiet,summaryOnly:!chrome)
                        .frame(maxWidth:500)
                }.padding(.horizontal,short ? 12:18).padding(.vertical,short ? 4:11)
                    .frame(maxWidth:1100,maxHeight:.infinity)
            }
        }.statusBarHidden(true)
            // The actual black curtain is modal to touch and assistive navigation.
            // Underlying sleep/music controls must not be activated through it.
            .accessibilityHidden(curtainVisible).allowsHitTesting(!curtainVisible)
            .overlay {
                if curtainVisible {
                    SleepCompletionCurtain {
                        withAnimation(elaborate ? .easeOut(duration:0.35):nil) {sound.dismissSleepCurtain()}
                    }.transition(.opacity)
                        .onAppear {
                            #if DEBUG && targetEnvironment(simulator)
                            if ProcessInfo.processInfo.arguments.contains("--preview-wind-down") {
                                windDownCurtainMounted=true
                                Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke").notice("sleep curtain appeared")
                            }
                            #endif
                        }
                        .onDisappear {
                            #if DEBUG && targetEnvironment(simulator)
                            windDownCurtainMounted=false
                            #endif
                        }
                }
            }
            .animation(elaborate ? .easeInOut(duration:0.8):nil,value:curtainVisible)
            #if DEBUG && targetEnvironment(simulator)
            .task {await runWindDownCapture()}
            #endif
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
    #if DEBUG && targetEnvironment(simulator)
    /// The fixture changes only when the host confirms a verified capture.
    /// Time and audio still finish naturally on the existing SleepTimer.
    @MainActor private func runWindDownCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-wind-down"),
              let bridge=WindDownCaptureBridge() else {return}
        let log=Logger(subsystem:"com.focushaven.study",category:"WindDownSmoke")
        guard bridge.publish("ready"),
              await bridge.wait(seconds:90,condition:{bridge.received("start")}) else {
            bridge.fail("harness start missing");return
        }
        blankOnComplete=true
        guard let deadline=sound.previewWindDown(scene:scene),
              await bridge.wait(seconds:15,condition:{
                  windDownActiveReadoutMounted && sound.previewWindDownActive(deadline:deadline)
              }),
              bridge.publish("active-ready"),
              await bridge.wait(seconds:65,condition:{bridge.received("active-ack")}),
              windDownActiveReadoutMounted,sound.previewWindDownActive(deadline:deadline),!curtainVisible else {
            bridge.fail("active capture not acknowledged before real deadline");return
        }
        log.notice("active screenshot acknowledged while both players and original deadline active")
        guard bridge.publish("active-accepted"),
              await bridge.wait(seconds:90,condition:{
                  curtainVisible && windDownCurtainMounted && sound.previewWindDownCompleted(deadline:deadline)
              }),
              bridge.publish("curtain-ready") else {
            bridge.fail("real deadline or curtain state missing");return
        }
        guard await bridge.wait(seconds:120,condition:{bridge.received("curtain-ack")}),
              curtainVisible,windDownCurtainMounted,sound.previewWindDownCompleted(deadline:deadline) else {
            // A bounded failed fixture can still be dismissed, never accepted.
            bridge.fail("curtain capture not acknowledged in real completed state")
            if curtainVisible {sound.dismissSleepCurtain()}
            return
        }
        log.notice("curtain screenshot acknowledged while original deadline completed")
        sound.dismissSleepCurtain()
        guard await bridge.wait(seconds:30,condition:{
            !curtainVisible && !windDownCurtainMounted && sound.dismissedSleepCurtainAt == deadline
                && sound.previewWindDownCompleted(deadline:deadline)
        }),bridge.publish("dismissed-ready") else {
            bridge.fail("real curtain dismissal missing");return
        }
        log.notice("sleep curtain dismissed")
        guard await bridge.wait(seconds:120,condition:{bridge.received("dismissed-ack")}),
              !curtainVisible,sound.dismissedSleepCurtainAt == deadline,
              sound.previewWindDownCompleted(deadline:deadline) else {
            bridge.fail("restored screen capture not acknowledged");return
        }
        log.notice("dismissed screenshot acknowledged with completed timer and stopped players")
        _ = bridge.publish("complete")
    }
    #endif

    private var sleepToolbar:some View {
        WindowlineImmersiveToolbar {
            Button {dismiss()} label: {
                Image(systemName:"arrow.down.right.and.arrow.up.left").frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel("退出助眠全屏")
        } center: {
            if automaticNightWindow {
                Button {sound.restoreSleepNightWindow()} label: {
                    Label(manualQuiet ? "结束自动静听":"本次恢复背景",systemImage:"photo")
                        .font(.caption.weight(.medium)).lineLimit(1).frame(minHeight:44)
                }.buttonStyle(.glass).tint(scene.accent)
                    .accessibilityHint(manualQuiet ? "手动静听仍会保留":"只恢复本次背景，不改变音量或计时")
            } else if chrome {
                sleepSceneMenu
            } else {
                sleepSceneTitle
            }
        } trailing: {
            HStack(spacing:5) {
                if manualQuiet {
                    QuietWindowButton(enabled:$manualQuiet,accent:scene.accent)
                }
                Button {
                    withAnimation(elaborate ? .spring(response:0.36,dampingFraction:0.9):nil) {chrome.toggle()}
                } label: {
                    Image(systemName:chrome ? "eye.slash":"eye").frame(width:44,height:44)
                        .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel(chrome ? "隐藏助眠控件":"显示助眠控件")
            }
        }
    }

    private var sleepSceneTitle:some View {
        Label(quiet ? "静听模式":(still ? "静景":scene.title),systemImage:quiet ? "headphones":(still ? "photo":scene.symbol))
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent).lineLimit(1)
    }

    private var sleepSceneMenu:some View {
        Menu {
            Button(manualQuiet ? "关闭手动静听":"开启手动静听",systemImage:"headphones") {manualQuiet.toggle()}
            if !quiet {
                Button(still ? "恢复动态背景":"静景 · 只保留照片",systemImage:"photo") {still.toggle()}
            }
            SleepNightWindowPicker(sound:sound)
            ForEach(AmbientScene.allCases) {item in
                Button(item.title,systemImage:item.symbol) {sceneKey=item.rawValue;sound.changeScene(item)}
            }
        } label: {
            HStack(spacing:4) {
                sleepSceneTitle
                Image(systemName:"chevron.down").font(.caption2).foregroundStyle(scene.accent)
            }.frame(minHeight:44)
        }.accessibilityLabel("助眠场景与静听")
    }

    @ViewBuilder private func sleepContent(size:CGSize,wideAndShort:Bool)->some View {
        if wideAndShort && chrome && !dynamicType.isAccessibilitySize {
            HStack(spacing:12) {
                sleepReadout(diameter:min(248,size.height*0.52,size.width*0.48))
                    .frame(maxWidth:.infinity)
                sleepDock(maxHeight:size.height*0.67).frame(width:min(400,size.width*0.54))
            }
        } else if chrome {
            let diameter=dynamicType.isAccessibilitySize ? min(308,size.width*0.79):min(308,size.width*0.79,size.height*0.40)
            ViewThatFits(in:.vertical) {
                VStack(spacing:8) {
                    sleepReadout(diameter:diameter)
                    sleepDock(maxHeight:nil).frame(maxWidth:430)
                }
                ScrollView {
                    VStack(spacing:6) {
                        sleepReadout(diameter:diameter)
                        sleepDock(maxHeight:nil).frame(maxWidth:430)
                    }.frame(maxWidth:.infinity)
                }.scrollIndicators(.hidden)
            }
        } else if dynamicType.isAccessibilitySize {
            ScrollView {
                sleepReadout(diameter:min(364,size.width*0.84))
            }.scrollIndicators(.hidden)
        } else {
            sleepReadout(diameter:min(364,size.width*0.84,size.height*0.64))
        }
    }

    private func sleepReadout(diameter:CGFloat)->some View {
        VStack(spacing:0) {
            WindowlineEyebrow(title:"静夜旅程",symbol:"moon.stars")
            SleepClockFace(sound:sound,minutes:SleepRoutine.clampedMinutes(minutes),scene:scene,
                breathing:breathing && sound.sleepCompletedAt == nil,
                elaborate:elaborate,quiet:quiet,diameter:max(112,diameter),windowline:true)
        }.frame(maxWidth:.infinity)
    }

    private func sleepDock(maxHeight:CGFloat?)->some View {
        Group {
            if let maxHeight {
                ScrollView {sleepDockContents}
                    .scrollIndicators(.hidden).frame(maxHeight:maxHeight)
            } else {
                sleepDockContents
            }
        }
    }

    private var sleepDockContents:some View {
        VStack(spacing:8) {
            SleepSessionControls(sound:sound,scene:scene,compact:true,elaborate:elaborate,showsOptions:false)
                .frame(maxWidth:340)
            Button {
                withAnimation(elaborate ? .spring(response:0.30,dampingFraction:0.94):nil) {nightDetails.toggle()}
            } label: {
                Label("夜旅与音景",systemImage:nightDetails ? "chevron.up":"moon.haze.fill")
                    .font(.caption.weight(.medium)).frame(minHeight:44)
            }.buttonStyle(.glass).accessibilityValue(nightDetails ? "已展开":"已折叠")
            if nightDetails {
                VStack(spacing:12) {
                    SleepSetupPanel(sound:sound,scene:scene,compact:true,elaborate:elaborate)
                    HStack(spacing:8) {
                        AmbientSourceControl(sound:sound,scene:scene)
                        Spacer(minLength:0)
                        Button {presetLibrary=true} label: {
                            Image(systemName:"bookmark").frame(width:44,height:44)
                        }.buttonStyle(.glass).accessibilityLabel("助眠音景收藏")
                    }
                    HStack(spacing:10) {
                        Image(systemName:"speaker.wave.2.fill").font(.caption).accessibilityHidden(true)
                        Slider(value:$sound.volume).tint(scene.accent).accessibilityLabel("助眠环境音音量")
                    }.foregroundStyle(.white.opacity(0.72))
                }
                .padding(10).background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:18))
            }
        }
    }
}
