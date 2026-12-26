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
    let onPrepareSleep:(FocusArrivalSnapshot)->Void
    @State private var presetLibrary=false
    @AppStorage("scene.v1") private var sceneKey = AmbientScene.rain.rawValue
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    private var scene: AmbientScene { AmbientScene(rawValue: sceneKey) ?? .rain }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @AppStorage("focus.quietWindow") private var quiet=false
    @AppStorage("focus.stillScene") private var still=false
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
    @AppStorage("appearance.immersivePlan") private var widePlanVisible=false
    @State private var soundDetails=false
    @State private var compactPlanVisible=false
    #if DEBUG
    @State private var galleryPreviewStarted=false
    @State private var planPreviewStarted=false
    #endif

    private var online: BilibiliVideoReference? {
        guard BackgroundRenderBudget.sceneMode(quiet:quiet,still:still) == .dynamic,useBilibili, scene == .rain else { return nil }
        return BilibiliVideoReference(bilibiliURL)
    }

    var body: some View {
        GeometryReader { geometry in
            let size=geometry.size
            let landscape=size.width>size.height*1.15
            let wide=size.width>=700
            let short=size.height<510
            let planVisible=showChrome && (wide ? widePlanVisible:compactPlanVisible)
            ZStack {
                FocusJourneyBackdrop(scene:scene,quiet:quiet,immersiveSurface:true,still:still)
                if !quiet { WindowlineSceneScrim(sleeping:false) }
                VStack(spacing:short ? 5:10) {
                    header(wide:wide)
                        .modifier(PanelReveal(visible:revealed,order:0,elaborate:elaborateMotion))
                    if planVisible && (wide || landscape) {
                        HStack(spacing:12) {
                            immersiveContent
                            planPanel(compact:short)
                                .frame(width:wide ? min(310,size.width*0.30):min(248,size.width*0.38))
                                .frame(maxHeight:min(480,size.height*0.64))
                        }.frame(maxHeight:.infinity)
                    } else if planVisible {
                        VStack(spacing:8) {
                            immersiveContent
                            planPanel(compact:true).frame(height:min(242,max(142,size.height*0.30)))
                        }.frame(maxHeight:.infinity)
                    } else {
                        immersiveContent
                    }
                    NowPlayingBar(immersive:true,quiet:quiet,summaryOnly:!showChrome)
                        .frame(maxWidth:500)
                }
                .padding(.horizontal,short ? 12:18)
                .padding(.vertical,short ? 4:11)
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
            if ProcessInfo.processInfo.arguments.contains("--preview-clean-stage"),!widePlanVisible,!compactPlanVisible {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke").notice("clean immersive stage mounted")
            }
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
        WindowlineImmersiveToolbar {
            Button {dismiss()} label: {
                Image(systemName:"arrow.down.right.and.arrow.up.left").frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel("退出沉浸模式")
        } center: {
            if showChrome {scenePicker} else {sceneTitle}
        } trailing: {
            HStack(spacing:5) {
                if showChrome {
                    Button {togglePlan(wide:wide)} label: {
                        Image(systemName:"list.bullet.clipboard").frame(width:44,height:44)
                            .foregroundStyle((wide ? widePlanVisible:compactPlanVisible) ? scene.accent:.white)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                        .accessibilityLabel((wide ? widePlanVisible:compactPlanVisible) ? "隐藏学习计划":"显示学习计划")
                }
                if showChrome || quiet {QuietWindowButton(enabled:$quiet,accent:scene.accent)}
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0):nil) {showChrome.toggle()}
                } label: {
                    Image(systemName:showChrome ? "eye.slash":"eye").frame(width:44,height:44)
                        .contentTransition(elaborateMotion ? .symbolEffect(.replace):.identity)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel(showChrome ? "开启纯净模式":"显示计时和声音控件")
            }
        }
    }

    private func togglePlan(wide:Bool) {
        withAnimation(elaborateMotion ? .spring(response:0.38,dampingFraction:0.92):nil) {
            if wide {widePlanVisible.toggle()} else {compactPlanVisible.toggle()}
        }
    }
    private func planPanel(compact:Bool)->some View {
        ImmersivePlanPanel(store:store,accent:scene.accent,elaborate:elaborateMotion,compact:compact)
    }
    private var immersiveContent:some View {
        GeometryReader { geometry in
            let size=geometry.size
            let horizontal=size.width>size.height*1.15
            let tight=size.height<415
            Group {
                if let reference=online {onlineLayout(reference,size:size,landscape:horizontal)}
                else {nativeLayout(size:size,landscape:horizontal,tight:tight)}
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }
    private var sceneTitle: some View {
        Label(quiet ? "静听":(still ? "静景":(online == nil ? scene.title : "B 站雨声")),
              systemImage: quiet ? "headphones":(still ? "photo":(online == nil ? scene.symbol:"play.rectangle")))
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent).lineLimit(1).minimumScaleFactor(0.8)
    }
    private var scenePicker: some View {
        Button {
            showSceneGallery=true
        } label: {
            HStack(spacing: 4) {
                sceneTitle
                Image(systemName:"chevron.down").font(.caption2.weight(.semibold)).foregroundStyle(scene.accent)
            }.padding(.horizontal,4).frame(minHeight:44)
        }.buttonStyle(.plain)
            .accessibilityLabel("切换沉浸背景")
            .accessibilityValue(quiet ? "静听模式":(still ? "静态照片":(online == nil ? scene.title : "B 站雨声")))
            .popover(isPresented:$showSceneGallery,arrowEdge:.top) {
                SceneGalleryPicker(selected:scene,online:online != nil,
                    hasLocal:RainVideoStorage.url(for:rainVideoFilename) != nil,
                    hasBilibili:BilibiliVideoReference(bilibiliURL) != nil,motion:elaborateMotion,quiet:$quiet,still:$still,
                    select:selectScene,
                    offlineRain:{photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false;selectScene(.rain)},
                    highQualityRain:{hdScenes=true;photoScenes=true;bundledVideo=false;useBilibili=false;useRainVideo=false;selectScene(.rain)},
                    localRain:{useBilibili=false;useRainVideo=true;selectScene(.rain)},
                    bilibiliRain:{useRainVideo=false;useBilibili=true;selectScene(.rain)},showsTrainChoice:true)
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

    @ViewBuilder private func nativeLayout(size:CGSize,landscape:Bool,tight:Bool)->some View {
        if landscape && tight && showChrome && !dynamicType.isAccessibilitySize {
            HStack(spacing:12) {
                readout(size:CGSize(width:size.width*0.54,height:size.height),tight:true)
                    .frame(maxWidth:.infinity)
                focusDock(maxHeight:size.height).frame(width:min(325,max(168,size.width*0.45)))
            }
        } else if showChrome {
            ViewThatFits(in:.vertical) {
                VStack(spacing:tight ? 8:16) {
                    readout(size:size,tight:tight)
                    focusDock(maxHeight:nil).frame(maxWidth:440)
                }.frame(maxWidth:.infinity)
                ScrollView {
                    VStack(spacing:8) {
                        readout(size:size,tight:true)
                        focusDock(maxHeight:nil).frame(maxWidth:440)
                    }.frame(maxWidth:.infinity)
                }.scrollIndicators(.hidden)
            }
        } else if dynamicType.isAccessibilitySize {
            ScrollView {
                readout(size:size,tight:tight)
            }.scrollIndicators(.hidden)
        } else {
            readout(size:size,tight:tight)
        }
    }

    // The official, interactive player lives in its own layout slot. Neither
    // timer controls, planning nor the music summary overlap its chrome.
    @ViewBuilder private func onlineLayout(_ reference:BilibiliVideoReference,size:CGSize,landscape:Bool)->some View {
        if landscape && size.width>=450 {
            HStack(spacing:10) {
                VStack(spacing:6) {
                    BilibiliVideoPanel(reference:reference,active:scenePhase == .active)
                    offlineButton
                }.frame(width:size.width*0.53)
                ScrollView {
                    VStack(spacing:8) {
                        readout(size:CGSize(width:size.width*0.43,height:size.height),tight:true)
                        if showChrome {focusDock(maxHeight:nil)}
                    }
                }.scrollIndicators(.hidden)
            }.frame(maxHeight:.infinity)
        } else {
            ScrollView {
                VStack(spacing:10) {
                    BilibiliVideoPanel(reference:reference,active:scenePhase == .active)
                        .frame(maxWidth:800)
                    offlineButton
                    readout(size:size,tight:size.height<440)
                    if showChrome {focusDock(maxHeight:nil).frame(maxWidth:440)}
                }.frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden)
        }
    }

    private func readout(size:CGSize,tight:Bool)->some View {
        WindowlineFocusReadout(session:store.session,intention:store.focusIntention,
            taskTitle:store.selectedTask?.title,accent:scene.accent,quiet:quiet,elaborate:elaborateMotion,
            style:dialStyle,completion:store.completionMessage,arrival:store.arrivalSnapshot,
            sleepActive:sound.sleepTimer.isActive,onPrepareSleep:onPrepareSleep,pulseID:store.completionPulseID,
            pulseAt:store.completionPulseAt,
            clockSize:max(39,min(146,size.width*(showChrome ? 0.23:0.28),size.height*0.35)),
            tight:tight,contextVisible:showChrome,immersiveSurface:true)
        .modifier(PanelReveal(visible:revealed,order:1,elaborate:elaborateMotion))
    }

    private func focusDock(maxHeight:CGFloat?)->some View {
        Group {
            if let maxHeight {
                ScrollView {focusDockContents}
                    .scrollIndicators(.hidden).frame(maxHeight:maxHeight)
            } else {
                focusDockContents
            }
        }
    }

    private var focusDockContents:some View {
        VStack(spacing:8) {
            WindowlineFocusActions(session:store.session,accent:scene.accent,elaborate:elaborateMotion,
                onToggle:{store.toggleTimer()},onReset:{store.resetTimer(ifUnchanged:$0,confirmed:$1)},onSkipRest:{store.skipRest()},
                onAdvanceStop:{store.endStopoverEarly(ifUnchanged:$0,confirmed:$1)},
                onSaveContinuation:{store.updateContinuationCue($0,ifUnchanged:$1)},
                onContinuationMounted:{ displayed in
                    #if DEBUG
                    store.reportPreviewContinuationMounted(displayed)
                    #endif
                })
            HStack(spacing:8) {
                Button {sound.toggle(scene:scene)} label: {
                    Image(systemName:sound.isAwaitingResume ? "speaker.badge.exclamationmark" :
                            (sound.isPlaying ? "speaker.wave.2.fill":"speaker.slash.fill"))
                        .frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel(sound.playbackLabel)
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.30,dampingFraction:0.94):nil) {soundDetails.toggle()}
                } label: {
                    Label("音景",systemImage:soundDetails ? "chevron.up":"waveform")
                        .font(.caption.weight(.semibold)).frame(minHeight:44)
                }.buttonStyle(.glass).accessibilityValue(soundDetails ? "已展开":"已折叠")
                Button {presetLibrary=true} label: {
                    Image(systemName:"bookmark").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("音景收藏")
            }
            if soundDetails {
                VStack(spacing:8) {
                    Slider(value:$sound.volume).tint(scene.accent).accessibilityLabel("环境音音量")
                    ScrollView(.horizontal) {
                        HStack(spacing:7) {
                            AmbientSourceControl(sound:sound,scene:scene)
                            SleepTimerControl(sound:sound,scene:scene)
                            Menu {
                                Picker("计时盘样式",selection:$dialStyleKey) {
                                    ForEach(ImmersiveDialStyle.allCases) {style in
                                        Label(style.title,systemImage:style.symbol).tag(style.rawValue)
                                    }
                                }
                            } label: {
                                Image(systemName:dialStyle.symbol).frame(width:44,height:44)
                                    .glassEffect(.regular.interactive(),in:Capsule())
                            }.buttonStyle(.plain)
                                .accessibilityLabel("全屏计时盘样式").accessibilityValue(dialStyle.title)
                        }
                    }.scrollIndicators(.hidden)
                }.padding(10).background(.black.opacity(0.34),in:RoundedRectangle(cornerRadius:18))
            }
            if sound.isAwaitingResume {
                Text("环境音暂停 · 点击扬声器可取消恢复").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var offlineButton: some View {
        Button {photoScenes=true;bundledVideo=true;useBilibili=false;useRainVideo=false} label: {
            Label("切回离线雨林",systemImage:"leaf").font(.caption.weight(.medium))
        }.buttonStyle(.glass)
    }

}

/// Shares the exact planner data with the dashboard; no duplicate task state.
private struct ImmersivePlanPanel:View {
    @Bindable var store:StudyStore
    let accent:Color
    let elaborate:Bool
    let compact:Bool
    @State private var filter:TaskFilter = .today
    @AppStorage("tasks.sort") private var taskSortKey=StudyTaskSort.manual.rawValue
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var tasks:[StudyTask] {
        (StudyTaskSort(rawValue:taskSortKey) ?? .manual).ordered(store.visibleTasks(filter))
    }
    var body:some View {
        let tasks=self.tasks
        let checked=tasks.filter(\.isDone).count
        VStack(alignment:.leading,spacing:compact ? 6:10) {
            HStack(spacing:8) {
                Image(systemName:"list.bullet.clipboard").foregroundStyle(accent)
                Text("学习计划").font(.headline)
                Spacer(minLength:0)
                Text("\(checked)/\(tasks.count)").font(.caption.monospacedDigit().weight(.medium)).foregroundStyle(accent)
            }
            if !compact {
                ProgressView(value:tasks.isEmpty ? 0:Double(checked)/Double(tasks.count))
                    .tint(accent).accessibilityLabel("学习任务完成进度")
                    .accessibilityValue("\(checked)项，共\(tasks.count)项")
            }
            Picker("学习计划范围",selection:$filter) {
                Text("今日").tag(TaskFilter.today)
                Text("未来").tag(TaskFilter.upcoming)
                Text("全部").tag(TaskFilter.all)
            }.pickerStyle(.segmented)
            if tasks.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"checklist").font(.title2).foregroundStyle(accent)
                    Text("暂无\(filter.rawValue)任务").font(.subheadline.weight(.medium))
                    if !compact {
                        Text("在首页添加作业，沉浸模式中即可快速完成。")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }
                    if filter != .all {
                        Button("查看全部") { filter = .all }
                            .font(.caption.weight(.medium)).buttonStyle(.glass)
                    }
                }.frame(maxWidth:.infinity).padding(.vertical,10)
            } else {
                ScrollView {
                    LazyVStack(spacing:4) {
                        ForEach(tasks) {task in row(task)}
                    }
                }.scrollIndicators(.hidden)
                    .frame(height:min(compact ? 142:310,CGFloat(tasks.count)*52))
            }
        }.padding(compact ? 8:14)
            .frame(maxWidth:.infinity,alignment:.topLeading)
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
