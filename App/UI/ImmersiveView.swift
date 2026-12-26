import SwiftUI
#if DEBUG
import OSLog
#endif

/// A responsive, distraction-free timer. Online video remains an interactive official player;
/// controls never cover its playback chrome. Native and local backgrounds stay edge-to-edge.
struct ImmersiveView: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    let presets:ScenePresetStore
    @State private var presetLibrary=false
    @AppStorage("scene.v1") private var sceneKey = AmbientScene.rain.rawValue
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    private var scene: AmbientScene { AmbientScene(rawValue: sceneKey) ?? .rain }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @AppStorage("focus.quietWindow") private var quiet=false
    @AppStorage("appearance.immersiveDial") private var dialStyleKey=ImmersiveDialStyle.journey.rawValue
    private var dialStyle:ImmersiveDialStyle {ImmersiveDialStyle(rawValue:dialStyleKey) ?? .journey}
    @AppStorage("rain.useBilibili") private var useBilibili = false
    @AppStorage("rain.bilibiliURL") private var bilibiliURL = ""
    @AppStorage("rain.bundledVideo") private var bundledVideo=true
    @AppStorage("appearance.hdScenes") private var hdScenes=true
    @AppStorage("appearance.photoScenes") private var photoScenes=true
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion=true
    @AppStorage("appearance.economyRendering") private var economyMotion=false
    @State private var lowPowerMotion=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var revealed=false
    #if DEBUG
    @State private var showcaseStarted=false
    #endif
    private var elaborateMotion:Bool { !quiet && MotionPolicy.allowsElaborate(enabled:cinematicMotion,reduceMotion:reduceMotion,economy:economyMotion,lowPower:lowPowerMotion) }
    @State private var showChrome = true
    @State private var showSceneGallery=false
    @AppStorage("appearance.immersivePlan") private var widePlanVisible=true
    @State private var compactPlanVisible=false
    #if DEBUG
    @State private var galleryPreviewStarted=false
    @State private var planPreviewStarted=false
    #endif

    private var online: BilibiliVideoReference? {
        guard BackgroundRenderBudget.sceneLayersAllowed(quiet:quiet),useBilibili, scene == .rain else { return nil }
        return BilibiliVideoReference(bilibiliURL)
    }

    var body: some View {
        GeometryReader { geometry in
            let size=geometry.size
            let landscape=size.width>size.height*1.15
            let wide=size.width>=700
            let panelWidth=min(320,max(230,size.width*0.29))
            ZStack {
                SceneBackdrop(scene: scene,quiet:quiet)
                VStack(spacing:landscape ? 7:13) {
                    header(wide:wide).modifier(PanelReveal(visible:revealed,order:0,elaborate:elaborateMotion))
                    if wide && showChrome && widePlanVisible {
                        HStack(spacing:16) {
                            immersiveContent(size:CGSize(width:max(300,size.width-panelWidth-62),height:size.height))
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                            planPanel
                                .frame(width:panelWidth).frame(maxHeight:.infinity)
                                .transition(elaborateMotion ? .move(edge:.trailing).combined(with:.opacity):.identity)
                        }.frame(maxHeight:.infinity)
                    } else if !wide && !landscape && showChrome && compactPlanVisible {
                        // On a phone, reserve space instead of masking the digits.
                        let height=min(275,max(190,size.height*0.31))
                        VStack(spacing:10) {
                            planPanel
                                .frame(width:min(340,max(220,size.width*0.84)),height:height)
                                .frame(maxWidth:.infinity,alignment:.trailing)
                                .transition(elaborateMotion ? .move(edge:.trailing).combined(with:.opacity):.identity)
                            immersiveContent(size:CGSize(width:size.width,height:max(280,size.height-height-90)))
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                        }.frame(maxHeight:.infinity)
                    } else {
                        ZStack(alignment:.trailing) {
                            immersiveContent(size:size)
                                .frame(maxWidth:.infinity,maxHeight:.infinity)
                            if !wide && showChrome && compactPlanVisible {
                                Color.black.opacity(0.28).contentShape(Rectangle())
                                    .onTapGesture {togglePlan(wide:false)}
                                    .accessibilityHidden(true)
                                    .transition(.opacity)
                                planPanel
                                    .frame(width:min(320,max(220,size.width*0.78)))
                                    .frame(maxHeight:.infinity)
                                    .transition(elaborateMotion ? .move(edge:.trailing).combined(with:.opacity):.identity)
                            }
                        }.frame(maxHeight:.infinity)
                    }
                    if showChrome {
                        NowPlayingBar(immersive:true,quiet:quiet)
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
        .sheet(isPresented:$presetLibrary) {
            ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:.focus)
        }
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
            if ProcessInfo.processInfo.arguments.contains("--preview-immersive-plan"), !planPreviewStarted {
                planPreviewStarted=true
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    widePlanVisible=true;compactPlanVisible=true
                    if store.tasks.isEmpty {
                        var math=StudyTask(title:"数学课后作业"); math.subject = .math; math.dueDate = .now
                        var physics=StudyTask(title:"物理练习册"); physics.subject = .physics; physics.dueDate = .now
                        var english=StudyTask(title:"复习英语单词");english.subject = .english
                        store.addTask(math);store.addTask(physics);store.addTask(english)
                        try? await Task.sleep(for:.milliseconds(500))
                        guard !Task.isCancelled else {return}
                        store.toggle(physics.id)
                        if store.tasks.first(where:{$0.id==physics.id})?.isDone == true {
                            Logger(subsystem:"com.focushaven.study",category:"ImmersivePlanSmoke").notice("plan shared task checked")
                        }
                    }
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
        .alert("环境音",isPresented:Binding(get:{sound.errorMessage != nil},set:{if !$0 {sound.errorMessage=nil}})) {
            Button("好",role:.cancel) {sound.errorMessage=nil}
        } message: {Text(sound.errorMessage ?? "")}
    }

    private func header(wide:Bool) -> some View {
        ZStack {
            HStack(spacing:10) {
                Button { dismiss() } label: {
                    Image(systemName:"arrow.down.right.and.arrow.up.left").font(.headline).frame(width:42,height:42)
                }.buttonStyle(.glass).accessibilityLabel("退出沉浸模式")
                if showChrome {
                    Button {togglePlan(wide:wide)} label: {
                        Image(systemName:"list.bullet.clipboard")
                            .font(.headline).frame(width:42,height:42)
                            .foregroundStyle((wide ? widePlanVisible:compactPlanVisible) ? scene.accent:.white)
                    }.buttonStyle(.glass).accessibilityLabel((wide ? widePlanVisible:compactPlanVisible) ? "隐藏学习计划":"显示学习计划")
                }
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

    private func togglePlan(wide:Bool) {
        withAnimation(elaborateMotion ? .spring(response:0.38,dampingFraction:0.92):nil) {
            if wide {widePlanVisible.toggle()} else {compactPlanVisible.toggle()}
        }
    }
    private var planPanel:some View {
        ImmersivePlanPanel(store:store,accent:scene.accent,elaborate:elaborateMotion)
    }
    @ViewBuilder private func immersiveContent(size:CGSize)->some View {
        let landscape=size.width>size.height*1.15
        VStack(spacing:landscape ? 7:13) {
            if let reference=online {onlineLayout(reference,size:size,landscape:landscape)}
            else {nativeLayout(size:size,landscape:landscape)}
        }
    }
    private var sceneTitle: some View {
        Label(quiet ? "静听模式":(online == nil ? scene.title : "B 站雨声"),
              systemImage: quiet ? "headphones":(online == nil ? scene.symbol:"play.rectangle"))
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
                    hasBilibili:BilibiliVideoReference(bilibiliURL) != nil,motion:elaborateMotion,quiet:$quiet,
                    select:selectScene,
                    offlineRain:{photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false;selectScene(.rain)},
                    highQualityRain:{hdScenes=true;photoScenes=true;bundledVideo=false;useBilibili=false;useRainVideo=false;selectScene(.rain)},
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
            Button {presetLibrary=true} label: {
                Image(systemName:"bookmark").font(.caption).padding(10)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule()).accessibilityLabel("音景收藏")
            Menu {
                Picker("计时盘样式",selection:$dialStyleKey) {
                    ForEach(ImmersiveDialStyle.allCases) {style in Label(style.title,systemImage:style.symbol).tag(style.rawValue)}
                }
            } label: {
                Image(systemName:dialStyle.symbol).font(.caption).padding(10)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
                .accessibilityLabel("全屏计时盘样式").accessibilityValue(dialStyle.title)
        }
    }
    private var offlineButton: some View {
        Button {photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false} label: {
            Label("切回离线雨林",systemImage:"leaf").font(.caption.weight(.medium))
        }.buttonStyle(.glass)
    }

    private func timerFace(maxFont:CGFloat) -> some View {
        let style=(quiet || store.session.activeRoute != nil) ? ImmersiveDialStyle.journey:dialStyle
        return TimelineView(.animation(minimumInterval:quiet ? 1:(style == .journey ? 0.5:(elaborateMotion ? 1.0/30.0 : 0.20)),paused:!store.session.isRunning || scenePhase != .active)) { timeline in
            let seconds=store.session.displaySeconds(at:timeline.date)
            let orbit=showChrome && !quiet && style == .orbit
            let journey=FocusJourney(session:store.session,intention:store.focusIntention,
                                     taskTitle:store.selectedTask?.title,at:timeline.date)
            let diameter=min(verticalSizeClass == .compact ? 175:345,max(134,maxFont*2.84))
            let dialProgress=store.session.mode == .stopwatch
                ? store.session.elapsedAt(timeline.date).truncatingRemainder(dividingBy:60)/60
                : store.session.progress(at:timeline.date)
            VStack(spacing:9) {
                if let intention=store.focusIntention,showChrome,style != .journey {
                    Label(intention,systemImage:"sparkles").font(.caption.weight(.medium)).foregroundStyle(scene.accent)
                        .lineLimit(1)
                } else if let task=store.selectedTask, showChrome,style != .journey {
                    Label(task.title, systemImage:"scope").font(.caption.weight(.medium)).foregroundStyle(scene.accent)
                        .lineLimit(1)
                }
                Text(style == .journey ? "静 屿 旅 途" : (store.session.mode == .pomodoro ? (store.session.phase == .focus ? "专注此刻":store.session.phase.title):store.session.mode.title))
                    .font(.system(.headline,design:.rounded).weight(.semibold)).tracking(2.6).foregroundStyle(.white)
                    .shadow(color:.black.opacity(0.8),radius:4)
                if let route = store.session.activeRoute {
                    Text(route.stationLabel).font(.caption.weight(.medium))
                        .foregroundStyle(scene.accent)
                }
                Text(format(seconds))
                    .font(.system(size:max(35,orbit ? min(maxFont,diameter*0.32):maxFont),weight:.light,design:.rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.50)
                    .contentTransition(.numericText())
                    .animation(elaborateMotion ? .easeOut(duration:0.20):nil,value:seconds)
                    .shadow(color:.black.opacity(0.4),radius:12)
                if style == .journey {
                    JourneyRoute(journey:journey,accent:scene.accent,compact:verticalSizeClass == .compact)
                        .padding(.horizontal,12)
                }
                if store.session.mode != .stopwatch && style == .line {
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
                if showChrome,style != .journey {
                    Text(store.completionMessage ?? (store.session.isRunning ? "保持平静，慢慢向前":"准备好时再开始"))
                        .font(.caption).foregroundStyle(.white.opacity(0.74)).lineLimit(2)
                }
            }.frame(maxWidth:orbit ? diameter*0.82:.infinity,minHeight:orbit ? diameter:0)
                .padding(.horizontal,8).padding(.vertical,orbit ? 0:13)
                .background {
                    ZStack {
                        RadialGradient(colors:[.black.opacity(0.22),.black.opacity(0.11),.clear],center:.center,startRadius:8,endRadius:max(150,maxFont*1.60))
                        if orbit {
                            FocusDial(progress:dialProgress,accent:scene.accent,active:store.session.isRunning,elaborate:elaborateMotion)
                                .frame(width:diameter,height:diameter)
                        }
                        if elaborateMotion && store.session.isRunning && style != .journey {
                            // Static active-state glow; only time/progress moves repeatedly.
                            RadialGradient(colors:[scene.accent.opacity(0.11),.clear],center:.center,startRadius:0,endRadius:max(150,maxFont*1.38))
                        }
                    }.modifier(PanelReveal(visible:revealed,order:1,elaborate:elaborateMotion))
                        .allowsHitTesting(false)
                }
                .frame(maxWidth:.infinity)
                .accessibilityElement(children:.combine)
        }.overlay {
            CompletionHalo(token:store.completionPulseID,occurredAt:store.completionPulseAt,accent:scene.accent,enabled:elaborateMotion)
                .frame(width:min(260,maxFont*2.3),height:min(260,maxFont*2.3))
        }
    }

    private var timerControls: some View {
        GlassEffectContainer(spacing:10) {
            HStack(spacing:10) {
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.28,dampingFraction:1.0) : nil) {store.toggleTimer()}
                } label: {
                    Group {
                        if let action = store.session.routeActionTitle {
                            Label(action, systemImage: "tram.fill")
                        } else {
                            PolishedTimerButtonLabel(running:store.session.isRunning,elaborate:elaborateMotion)
                        }
                    }.font(.headline).frame(maxWidth:168).frame(height:44)
                }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                Button {store.resetTimer()} label: {
                    Image(systemName:"arrow.counterclockwise").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel(store.session.activeRoute != nil ? "结束当前旅途" : "重置计时")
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

/// Shares the exact planner data with the dashboard; no duplicate task state.
private struct ImmersivePlanPanel:View {
    @Bindable var store:StudyStore
    let accent:Color
    let elaborate:Bool
    @State private var filter:TaskFilter = .today
    @AppStorage("tasks.sort") private var taskSortKey=StudyTaskSort.manual.rawValue
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var tasks:[StudyTask] {
        (StudyTaskSort(rawValue:taskSortKey) ?? .manual).ordered(store.visibleTasks(filter))
    }
    private var checked:Int {tasks.filter(\.isDone).count}
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack(spacing:8) {
                Image(systemName:"list.bullet.clipboard").foregroundStyle(accent)
                Text("学习计划").font(.headline)
                Spacer(minLength:0)
                Text("\(checked)/\(tasks.count)").font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(accent)
            }
            ProgressView(value:tasks.isEmpty ? 0:Double(checked)/Double(tasks.count))
                .tint(accent).accessibilityLabel("学习任务完成进度")
                .accessibilityValue("\(checked)项，共\(tasks.count)项")
            Picker("学习计划范围",selection:$filter) {
                Text("今日").tag(TaskFilter.today)
                Text("未来").tag(TaskFilter.upcoming)
                Text("全部").tag(TaskFilter.all)
            }.pickerStyle(.segmented)
            if tasks.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"checklist").font(.title2).foregroundStyle(accent)
                    Text("暂无\(filter.rawValue)任务").font(.subheadline.weight(.medium))
                    Text("在首页添加作业，沉浸模式中即可快速完成。")
                        .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    if filter != .all {
                        Button("查看全部") { filter = .all }
                            .font(.caption.weight(.medium)).buttonStyle(.glass)
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:4) {
                        ForEach(tasks) {task in row(task)}
                    }
                }.scrollIndicators(.hidden)
            }
        }.padding(14)
            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            .foregroundStyle(.white)
            .background {
                RoundedRectangle(cornerRadius:26)
                    .fill(reduceTransparency ? Color(white:0.10):Color.black.opacity(0.32))
                    .background(.ultraThinMaterial,in:RoundedRectangle(cornerRadius:26))
            }
            .overlay {RoundedRectangle(cornerRadius:26).strokeBorder(.white.opacity(0.13),lineWidth:0.7)}
            .clipShape(RoundedRectangle(cornerRadius:26))
            .accessibilityElement(children:.contain)
    }
    private func row(_ task:StudyTask)->some View {
        Button {
            withAnimation(elaborate ? .snappy(duration:0.26):nil) {
                store.toggle(task.id)
            }
        } label: {
            HStack(alignment:.center,spacing:8) {
                Image(systemName:task.isDone ? "checkmark.circle.fill":"circle")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(task.isDone ? accent:.white.opacity(0.64))
                    .contentTransition(elaborate ? .symbolEffect(.replace):.identity)
                    .frame(width:32,height:44)
                VStack(alignment:.leading,spacing:3) {
                    Text(task.title).font(.subheadline.weight(.medium))
                        .strikethrough(task.isDone)
                        .foregroundStyle(task.isDone ? .secondary:.primary).lineLimit(2)
                    HStack(spacing:5) {
                        if let subject=task.subject {Text(subject.rawValue)}
                        if task.important == true && !task.isDone {
                            Image(systemName:"flag.fill").foregroundStyle(.orange)
                        }
                        if task.id==store.session.selectedTaskID && !task.isDone {
                            Image(systemName:"scope").foregroundStyle(accent)
                        }
                    }.font(.caption2).foregroundStyle(.secondary)
                }.frame(maxWidth:.infinity,alignment:.leading)
                Spacer(minLength:0)
            }.padding(.horizontal,5)
                .frame(minHeight:44)
                .background(.white.opacity(task.isDone ? 0.025:0.055),in:RoundedRectangle(cornerRadius:12))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityLabel(task.title)
            .accessibilityValue(task.isDone ? "已完成":"未完成")
            .accessibilityHint(task.isDone ? "轻点撤销完成":"轻点标记完成")
    }
}
