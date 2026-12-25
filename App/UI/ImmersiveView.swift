import SwiftUI

/// A responsive, distraction-free timer. Online video remains an interactive official player;
/// controls never cover its playback chrome. Native and local backgrounds stay edge-to-edge.
struct ImmersiveView: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    @AppStorage("scene.v1") private var sceneKey = AmbientScene.rain.rawValue
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    private var scene: AmbientScene { AmbientScene(rawValue: sceneKey) ?? .rain }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("rain.useBilibili") private var useBilibili = false
    @AppStorage("rain.bilibiliURL") private var bilibiliURL = ""
    @AppStorage("rain.bundledVideo") private var bundledVideo=true
    @AppStorage("appearance.photoScenes") private var photoScenes=true
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion=true
    @AppStorage("appearance.economyRendering") private var economyMotion=false
    @State private var lowPowerMotion=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var revealed=false
    #if DEBUG
    @State private var showcaseStarted=false
    #endif
    private var elaborateMotion:Bool { MotionPolicy.allowsElaborate(enabled:cinematicMotion,reduceMotion:reduceMotion,economy:economyMotion,lowPower:lowPowerMotion) }
    @State private var showChrome = true
    @State private var showSceneGallery=false
    #if DEBUG
    @State private var galleryPreviewStarted=false
    #endif

    private var online: BilibiliVideoReference? {
        guard useBilibili, scene == .rain else { return nil }
        return BilibiliVideoReference(bilibiliURL)
    }

    var body: some View {
        GeometryReader { geometry in
            let size=geometry.size
            let landscape=size.width>size.height*1.15
            ZStack {
                SceneBackdrop(scene: scene)
                VStack(spacing:landscape ? 7:13) {
                    header.modifier(PanelReveal(visible:revealed,order:0,elaborate:elaborateMotion))
                    if let reference=online {
                        onlineLayout(reference,size:size,landscape:landscape)
                    } else {
                        nativeLayout(size:size,landscape:landscape)
                    }
                    if showChrome {
                        NowPlayingBar(immersive:true)
                            .frame(maxWidth:landscape ? 580:500)
                            .transition(elaborateMotion ? .opacity.combined(with:.offset(y:10)) : .identity)
                    }
                }
                .padding(.horizontal,landscape ? 21:18)
                .padding(.vertical,landscape ? 6:13)
                .frame(maxWidth:1400,maxHeight:.infinity)
            }
        }
        .statusBarHidden(true)
        .onAppear {
            if !revealed {
                Task { @MainActor in
                    await Task.yield()
                    revealed=true
                }
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-scene-gallery"), !galleryPreviewStarted {
                galleryPreviewStarted=true
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else { return }
                    showSceneGallery=true
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-motion-showcase"), !showcaseStarted {
                showcaseStarted=true
                Task { @MainActor in
                    // Actual UI scene selection and independent running timer, only in CI Debug.
                    try? await Task.sleep(for:.seconds(6))
                    guard !Task.isCancelled else { return };selectScene(.window)
                    try? await Task.sleep(for:.seconds(3))
                    guard !Task.isCancelled else { return };selectScene(.snow)
                    try? await Task.sleep(for:.seconds(3))
                    guard !Task.isCancelled else { return };selectScene(.fireplace)
                }
            }
            #endif
        }
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in
            lowPowerMotion=ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .task(id:scenePhase == .active && store.session.isRunning) {
            guard scenePhase == .active && store.session.isRunning else { return }
            while !Task.isCancelled && store.session.isRunning {
                store.tick(allowAutoAdvance:true)
                guard store.session.isRunning else { return }
                try? await Task.sleep(for:.milliseconds(250))
            }
        }
        .alert("环境音",isPresented:Binding(get:{sound.errorMessage != nil},set:{if !$0 {sound.errorMessage=nil}})) {
            Button("好",role:.cancel) {sound.errorMessage=nil}
        } message: {Text(sound.errorMessage ?? "")}
    }

    private var header: some View {
        ZStack {
            HStack(spacing:10) {
                Button { dismiss() } label: {
                    Image(systemName:"arrow.down.right.and.arrow.up.left").font(.headline).frame(width:42,height:42)
                }.buttonStyle(.glass).accessibilityLabel("退出沉浸模式")
                Spacer(minLength:2)
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0) : nil) {showChrome.toggle()}
                } label: {
                    Image(systemName:showChrome ? "eye.slash":"eye").font(.headline).frame(width:42,height:42)
                        .contentTransition(elaborateMotion ? .symbolEffect(.replace) : .identity)
                }.buttonStyle(.glass).accessibilityLabel(showChrome ? "开启纯净模式":"显示计时和声音控件")
                if showChrome {
                    Button {sound.toggle(scene:scene)} label: {
                        Image(systemName:sound.isAwaitingResume ? "speaker.badge.exclamationmark" :
                                (sound.isPlaying ? "speaker.wave.2.fill":"speaker.slash.fill"))
                            .font(.headline).frame(width:42,height:42)
                            .contentTransition(elaborateMotion ? .symbolEffect(.replace) : .identity)
                    }.buttonStyle(.glass).accessibilityLabel(sound.playbackLabel)
                        .transition(elaborateMotion ? .scale(scale:0.75).combined(with:.opacity) : .identity)
                }
            }
            Group {
                if showChrome { scenePicker }
                else { sceneTitle }
            }.frame(maxWidth:120)
        }.frame(height:48)
    }

    private var sceneTitle: some View {
        Label(online == nil ? scene.title : "B 站雨声",
              systemImage: online == nil ? scene.symbol:"play.rectangle")
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent).lineLimit(1)
    }
    private var scenePicker: some View {
        Button {
            showSceneGallery=true
        } label: {
            HStack(spacing: 4) {
                sceneTitle
                Image(systemName:"chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(scene.accent)
            }.padding(.horizontal,8).frame(minHeight:44)
        }.buttonStyle(.plain)
            .accessibilityLabel("切换沉浸背景")
            .accessibilityValue(online == nil ? scene.title : "B 站雨声")
            .popover(isPresented:$showSceneGallery,arrowEdge:.top) {
                SceneGalleryPicker(selected:scene,online:online != nil,
                    hasLocal:RainVideoStorage.url(for:rainVideoFilename) != nil,
                    hasBilibili:BilibiliVideoReference(bilibiliURL) != nil,motion:elaborateMotion,
                    select:selectScene,
                    offlineRain:{photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false;selectScene(.rain)},
                    localRain:{useBilibili=false;useRainVideo=true;selectScene(.rain)},
                    bilibiliRain:{useRainVideo=false;useBilibili=true;selectScene(.rain)})
                    .presentationCompactAdaptation(.sheet)
                    .presentationDetents([.medium,.large])
            }
    }
    private func selectScene(_ item: AmbientScene) {
        // Shared storage keeps the dashboard and cover in sync. Do not reset
        // either the focus timer or the sleep deadline when choosing a scene.
        guard item != scene else { return }
        withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0) : nil) {
            sceneKey = item.rawValue
        }
        sound.changeScene(item)
    }

    @ViewBuilder private func nativeLayout(size:CGSize,landscape:Bool) -> some View {
        if landscape && showChrome {
            HStack(alignment:.center,spacing:28) {
                timerFace(maxFont:min(146,size.width*0.13,size.height*0.32))
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                VStack(spacing:8) {
                    timerControls
                    soundControls
                    audioFooter
                }.frame(maxWidth:min(310,size.width*0.42))
            }.frame(maxHeight:.infinity)
        } else {
            Spacer(minLength:0)
            timerFace(maxFont:min(164,size.width*(showChrome ? 0.23:0.27),size.height*0.31))
            Spacer(minLength:0)
            if showChrome {
                ViewThatFits(in:.vertical) {
                    VStack(spacing:13) {
                        timerControls
                        soundControls
                        audioFooter
                    }
                    ScrollView { VStack(spacing:10) {
                        timerControls
                        soundControls
                        audioFooter
                    } }.frame(maxHeight:180).scrollIndicators(.hidden)
                }
            }
        }
    }

    @ViewBuilder private func onlineLayout(_ reference:BilibiliVideoReference,size:CGSize,landscape:Bool) -> some View {
        if landscape {
            HStack(alignment:.center,spacing:14) {
                VStack(spacing:6) {
                    BilibiliVideoPanel(reference:reference,active:scenePhase == .active)
                    if showChrome { offlineButton }
                }.frame(maxWidth:size.width*(showChrome ? 0.56:0.68),maxHeight:.infinity)
                VStack(spacing:7) {
                    Spacer(minLength:0)
                    timerFace(maxFont:min(100,size.width*0.105,size.height*0.30))
                    Spacer(minLength:0)
                    if showChrome {
                        timerControls
                        if sound.isPlaying { soundControls }
                        audioFooter
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        } else {
            ScrollView {
                VStack(spacing:14) {
                    BilibiliVideoPanel(reference:reference,active:scenePhase == .active)
                        .frame(maxWidth:950)
                    if showChrome { offlineButton }
                    timerFace(maxFont:min(112,size.width*0.22,size.height*0.18))
                        .padding(.vertical,8)
                    if showChrome {
                        timerControls
                        soundControls
                        audioFooter
                    }
                }.frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden).defaultScrollAnchor(.center)
        }
    }
    private var audioFooter:some View {
        HStack(spacing:8) {
            AmbientSourceControl(sound:sound,scene:scene)
            SleepTimerControl(sound:sound,scene:scene)
        }
    }
    private var offlineButton: some View {
        Button {photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false} label: {
            Label("切回离线雨林",systemImage:"leaf").font(.caption.weight(.medium))
        }.buttonStyle(.glass)
    }

    private func timerFace(maxFont:CGFloat) -> some View {
        TimelineView(.animation(minimumInterval:elaborateMotion ? 1.0/30.0 : 0.20,paused:!store.session.isRunning || scenePhase != .active)) { timeline in
            let seconds=store.session.displaySeconds(at:timeline.date)
            VStack(spacing:9) {
                if let task=store.selectedTask, showChrome {
                    Label(task.title, systemImage:"scope").font(.caption.weight(.medium)).foregroundStyle(scene.accent)
                        .lineLimit(1)
                }
                Text(store.session.mode == .pomodoro ? (store.session.phase == .focus ? "专注此刻":store.session.phase.title):store.session.mode.title)
                    .font(.system(.headline,design:.rounded).weight(.semibold)).tracking(2.6).foregroundStyle(.white)
                    .shadow(color:.black.opacity(0.8),radius:4)
                Text(format(seconds))
                    .font(.system(size:max(35,maxFont),weight:.light,design:.rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.50)
                    .contentTransition(.numericText())
                    .animation(elaborateMotion ? .easeOut(duration:0.20):nil,value:seconds)
                    .shadow(color:.black.opacity(0.4),radius:12)
                if store.session.mode != .stopwatch {
                    Capsule().fill(.white.opacity(0.13))
                        .overlay(alignment:.leading) {
                            GeometryReader { bar in
                                Capsule().fill(LinearGradient(colors:[scene.accent.opacity(0.66),scene.accent,.white.opacity(0.92)],startPoint:.leading,endPoint:.trailing))
                                    .frame(width:bar.size.width*store.session.progress(at:timeline.date))
                                    .shadow(color:elaborateMotion && store.session.isRunning ? scene.accent.opacity(0.48):.clear,radius:4)
                            }
                        }.frame(maxWidth:260).frame(height:elaborateMotion ? 5:4)
                        .accessibilityHidden(true)
                }
                if showChrome {
                    Text(store.completionMessage ?? (store.session.isRunning ? "保持平静，慢慢向前":"准备好时再开始"))
                        .font(.caption).foregroundStyle(.white.opacity(0.74)).lineLimit(2)
                }
            }.frame(maxWidth:.infinity)
                .padding(.horizontal,8).padding(.vertical,13)
                .background {
                    ZStack {
                        RadialGradient(colors:[.black.opacity(0.22),.black.opacity(0.11),.clear],center:.center,startRadius:8,endRadius:max(150,maxFont*1.60))
                        if elaborateMotion && store.session.isRunning {
                            // Static active-state glow; only time/progress moves repeatedly.
                            RadialGradient(colors:[scene.accent.opacity(0.11),.clear],center:.center,startRadius:0,endRadius:max(150,maxFont*1.38))
                        }
                    }.modifier(PanelReveal(visible:revealed,order:1,elaborate:elaborateMotion))
                        .allowsHitTesting(false)
                }
                .accessibilityElement(children:.combine)
        }.overlay {
            CompletionHalo(token:store.completionPulseID,accent:scene.accent,enabled:elaborateMotion)
                .frame(width:min(260,maxFont*2.3),height:min(260,maxFont*2.3))
        }
    }

    private var timerControls: some View {
        GlassEffectContainer(spacing:10) {
            HStack(spacing:10) {
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.28,dampingFraction:1.0) : nil) {store.toggleTimer()}
                } label: {
                    PolishedTimerButtonLabel(running:store.session.isRunning,elaborate:elaborateMotion)
                        .font(.headline).frame(maxWidth:168).frame(height:44)
                }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                Button {store.resetTimer()} label: {
                    Image(systemName:"arrow.counterclockwise").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("重置计时")
                if store.session.mode == .pomodoro && store.session.phase != .focus {
                    Button {store.skipRest()} label: {
                        Image(systemName:"forward.end.fill").frame(width:44,height:44)
                    }.buttonStyle(.glass).accessibilityLabel("跳过休息")
                }
            }.frame(maxWidth:320)
        }
    }
    @ViewBuilder private var soundControls: some View {
        if sound.isAwaitingResume {
            Text("环境音暂停 · 点击扬声器可取消恢复").font(.caption).foregroundStyle(.secondary)
        } else if sound.isPlaying {
            HStack {
                Image(systemName:"speaker.fill").font(.caption)
                Slider(value:$sound.volume).tint(scene.accent).accessibilityLabel("环境音音量")
                Image(systemName:"speaker.wave.3.fill").font(.caption)
            }.foregroundStyle(.white.opacity(0.72)).frame(maxWidth:260)
        }
    }
    private func format(_ seconds:Int)->String {
        seconds>=3600 ? String(format:"%d:%02d:%02d",seconds/3600,seconds/60%60,seconds%60):
            String(format:"%02d:%02d",seconds/60,seconds%60)
    }
}
