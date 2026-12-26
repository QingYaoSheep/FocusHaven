import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import UIKit
#if DEBUG
import OSLog
#endif

private enum PendingTimerConfiguration {
    case mode(TimerMode), duration(Int)
}

struct Dashboard: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    let presets:ScenePresetStore
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    @AppStorage("rain.useBilibili") private var useBilibili = false
    @AppStorage("rain.bundledVideo") private var bundledVideo = true
    @AppStorage("appearance.photoScenes") private var photoScenes = true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos = true
    @AppStorage("appearance.hdScenes") private var hdScenes = true
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion = true
    @AppStorage("appearance.economyRendering") private var economyMotion = false
    @AppStorage("appearance.immersiveDial") private var focusDialKey=ImmersiveDialStyle.journey.rawValue
    private var journeyDial:Bool { quietWindow || store.session.activeRoute != nil || (ImmersiveDialStyle(rawValue:focusDialKey) ?? .journey) == .journey }
    @State private var lowPowerMotion = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var dashboardRevealed = false
    @Namespace private var presetGlass
    @Namespace private var sceneGlass
    @AppStorage("rain.bilibiliURL") private var bilibiliURL = ""
    @State private var showBilibiliPicker = false
    @State private var showVideoImporter = false
    @State private var importingVideo = false
    @State private var videoImportError: String?
    @AppStorage("rain.intensity") private var rainIntensity = 1
    @AppStorage("appearance.rainLighting") private var rainLighting=PhotographicRainLight.overcast.rawValue
    @AppStorage("focus.dailyGoalMinutes") private var goalMinutes = 120
    @AppStorage("scene.v1") private var sceneKey = AmbientScene.rain.rawValue
    @AppStorage("workspace.mode") private var workspaceKey=FocusWorkspaceMode.focus.rawValue
    @AppStorage("focus.quietWindow") private var focusQuiet=false
    @AppStorage("sleep.quietWindow") private var sleepQuiet=false
    private var quietWindow:Bool {workspace == .focus ? focusQuiet:sleepQuiet}
    private var quietBinding:Binding<Bool> {
        Binding(get:{quietWindow},set:{value in
            if workspace == .focus {focusQuiet=value} else {sleepQuiet=value}
        })
    }
    private var workspace:FocusWorkspaceMode {FocusWorkspaceMode(rawValue:workspaceKey) ?? .focus}
    private var workspaceBinding:Binding<FocusWorkspaceMode> {
        Binding(get:{workspace},set:{workspaceKey=$0.rawValue})
    }
    @State private var settings = false
    @State private var presetLibrary=false
    @State private var focusRoutine=false
    @State private var shortcutBridge = FocusShortcutBridge.shared
    @State private var shortcutNotice: String?

    @State private var enterFocusAfterRoutine=false
    @State private var customDurationPanel = false
    #if DEBUG
    @State private var didPrepareTimerPreview = false
    @State private var didPrepareCompletionPreview = false
    @State private var didPrepareSleepWorkspacePreview = false
    @State private var didPreparePresetPreview = false
    @State private var didPrepareFocusRoutinePreview = false
    @State private var didPrepareFocusRoutineRun = false
    @State private var didPrepareFocusTicketPreview = false
    @State private var didPrepareMultiRoutePreview = false
    @State private var didPrepareShortcutPreview = false
    @State private var didPrepareQuietPreview = false
    #endif
    @State private var pendingCustomMinutes: Int?
    @State private var pendingTimerConfiguration: PendingTimerConfiguration?
    @State private var immersive = false
    @State private var newTask = ""
    @State private var editedTask: StudyTask?
    @State private var creatingTask = false
    @AppStorage("tasks.sort") private var taskSortKey = StudyTaskSort.manual.rawValue
    private var taskSort: StudyTaskSort { StudyTaskSort(rawValue: taskSortKey) ?? .manual }
    @State private var taskFilter: TaskFilter = .today
    @State private var confirmClear = false
    @FocusState private var taskInputFocused: Bool
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var compact: Bool { horizontalSizeClass == .compact }
    private var elaborateMotion: Bool { !quietWindow && MotionPolicy.allowsElaborate(enabled:cinematicMotion,reduceMotion:reduceMotion,economy:economyMotion,lowPower:lowPowerMotion) }
    private var scene: AmbientScene { AmbientScene(rawValue: sceneKey) ?? .rain }
    private var bilibiliReference: BilibiliVideoReference? { BilibiliVideoReference(bilibiliURL) }
    private var showingBilibili: Bool { scene == .rain && useBilibili && bilibiliReference != nil }
    private var visibleTasks: [StudyTask] { taskSort.ordered(store.visibleTasks(taskFilter)) }
    private var doneCount: Int { visibleTasks.filter(\.isDone).count }

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760
            ZStack {
                if !immersive {
                    SceneBackdrop(scene:scene,animate:workspace != .sleep || sound.sleepCompletedAt == nil,quiet:quietWindow)
                    if workspace == .sleep && !quietWindow {SleepDimmingLayer(sound:sound)}
                } else { Color.black.ignoresSafeArea() }
                VStack(spacing: 7) {
                ScrollView {
                    VStack(spacing: wide ? 24 : 12) {
                        header.modifier(PanelReveal(visible:dashboardRevealed,order:0,elaborate:elaborateMotion))
                        WorkspaceSwitcher(mode:workspaceBinding,accent:scene.accent,elaborate:elaborateMotion,
                                          focusRunning:store.session.isRunning,sleepRunning:sound.sleepTimer.isActive)
                            .modifier(PanelReveal(visible:dashboardRevealed,order:1,elaborate:elaborateMotion))
                        if workspace == .focus {
                            WorkspaceColumns(width:geometry.size.width,wide:wide) {
                                VStack(spacing:wide ? 16:12) {
                                    timerCard.modifier(PanelReveal(visible:dashboardRevealed,order:2,elaborate:elaborateMotion))
                                    environmentCard.modifier(PanelReveal(visible:dashboardRevealed,order:3,elaborate:elaborateMotion))
                                }
                            } secondary: {
                                VStack(spacing:wide ? 16:12) {
                                    taskCard.modifier(PanelReveal(visible:dashboardRevealed,order:3,elaborate:elaborateMotion))
                                    FocusStatsCard(session:store.session,tasks:store.tasks,goal:goalMinutes,accent:scene.accent)
                                        .modifier(PanelReveal(visible:dashboardRevealed,order:4,elaborate:elaborateMotion))
                                }
                            }
                            .transition(elaborateMotion ? .asymmetric(insertion:.opacity.combined(with:.offset(x:-16)),removal:.opacity):.identity)
                        } else {
                            WorkspaceColumns(width:geometry.size.width,wide:wide) {
                                SleepStudioView(sound:sound,scene:scene,elaborate:elaborateMotion,compact:!wide,quiet:quietWindow,onPresets:{presetLibrary=true})
                                    .modifier(PanelReveal(visible:dashboardRevealed,order:2,elaborate:elaborateMotion))
                            } secondary: {
                                environmentCard.modifier(PanelReveal(visible:dashboardRevealed,order:3,elaborate:elaborateMotion))
                            }
                            .transition(elaborateMotion ? .asymmetric(insertion:.opacity.combined(with:.offset(x:16)),removal:.opacity):.identity)
                        }
                    }
                    .padding(.horizontal, wide ? 34 : 16)
                    .padding(.top, compact ? 9 : 18)
                    .padding(.bottom, 12)
                    .frame(maxWidth: 1240)
                    .frame(maxWidth: .infinity)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
                .clipped()
                if !immersive {
                    NowPlayingBar(quiet:quietWindow)
                        .padding(.horizontal, wide ? 34 : 16)
                        .padding(.bottom, 4)
                        .frame(maxWidth: 1240)
                        .frame(maxWidth: .infinity)
                }
                }
            }
        }
        .onAppear {
            if !dashboardRevealed {
                Task { @MainActor in
                    await Task.yield()
                    dashboardRevealed = true
                }
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-workspace") {
                workspaceKey=FocusWorkspaceMode.sleep.rawValue
            } else if ProcessInfo.processInfo.arguments.contains("--preview-immersive") {
                workspaceKey=FocusWorkspaceMode.focus.rawValue
                immersive = true
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-immersive") {
                workspaceKey=FocusWorkspaceMode.sleep.rawValue
                immersive=true
            }
            if (ProcessInfo.processInfo.arguments.contains("--preview-quiet-focus") || ProcessInfo.processInfo.arguments.contains("--preview-quiet-sleep")), !didPrepareQuietPreview {
                didPrepareQuietPreview=true
                let sleeping=ProcessInfo.processInfo.arguments.contains("--preview-quiet-sleep")
                workspaceKey=sleeping ? FocusWorkspaceMode.sleep.rawValue:FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    let log=Logger(subsystem:"com.focushaven.study",category:"QuietWindowSmoke")
                    log.notice("quiet preview preparing")
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else { return }
                    if sleeping {sound.startSleepTimer(minutes:30,scene:scene)}
                    else {
                        // Keep an existing running journey, including its goal and deadline.
                        // Only seed a real countdown when there is no running focus.
                        if !store.session.isRunning {
                            store.resetTimer()
                            guard store.startProgram(.sprint,intention:"安静阅读") else {
                                log.error("quiet focus preview could not start timer")
                                return
                            }
                        }
                        if !sound.hasPlaybackRequest {sound.toggle(scene:scene)}
                    }
                    let before=store.session
                    let deadline=sound.sleepTimer.deadline
                    let selection=sceneKey
                    if sleeping {sleepQuiet=true} else {focusQuiet=true}
                    if quietWindow && sound.hasPlaybackRequest && before == store.session &&
                        deadline == sound.sleepTimer.deadline && selection == sceneKey &&
                        (sleeping ? sound.sleepTimer.isActive : store.session.isRunning) {
                        if sleeping {log.notice("sleep quiet window preserves timer, audio and selection")}
                        else {log.notice("focus quiet window preserves timer, audio and selection")}
                    } else {log.error("quiet preview failed to preserve active timer, selection or audio")}
                    immersive=true
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-focus-routine-run"),!didPrepareFocusRoutineRun {
                didPrepareFocusRoutineRun=true
                workspaceKey=FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    if store.startProgram(.deep,intention:"专注阅读") {
                        focusDialKey=ImmersiveDialStyle.journey.rawValue
                        let journey=FocusJourney(session:store.session,intention:store.focusIntention,taskTitle:nil,at:.now)
                        if journey.stage == .traveling && journey.destination == "专注阅读" {
                            Logger(subsystem:"com.focushaven.study",category:"FocusRoutineSmoke").notice("deep focus routine started; journey goal verified")
                        }
                        immersive=true
                    }
                }
            }
            if (ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket") ||
                ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket-run")), !didPrepareFocusTicketPreview {
                didPrepareFocusTicketPreview = true
                workspaceKey = FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled else { return }
                    let log = Logger(subsystem: "com.focushaven.study", category: "FocusTicketSmoke")
                    // Deterministic ID avoids filling the six slots across preview launches.
                    guard let ticket = FocusTicket(id: UUID(uuidString: "09EAE63E-D62E-45BF-ACFD-E47CF223F035")!,
                                                   title: "数学晚自习", minutes: 37, goal: "完成三道解析几何题") else { return }
                    let before = store.session
                    let playback = sound.hasPlaybackRequest
                    let sleepDeadline = sound.sleepTimer.deadline
                    guard store.saveTicket(ticket), store.session == before,
                          sound.hasPlaybackRequest == playback, sound.sleepTimer.deadline == sleepDeadline else {
                        log.error("ticket save changed active session or audio")
                        return
                    }
                    log.notice("ticket saved without changing session or audio")
                    if ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket-run") {
                        // Debug-only explicit departure; production confirmation remains intact.
                        if store.session.isRunning { store.resetTimer() }
                        guard store.startTicket(ticket.id, intention: ticket.goal) else { return }
                        let journey = FocusJourney(session: store.session, intention: store.focusIntention, taskTitle: nil, at: .now)
                        if store.session.mode == .countdown && store.session.countdownMinutes == ticket.minutes &&
                           journey.stage == .traveling && journey.destination == ticket.goal && sound.hasPlaybackRequest == playback {
                            log.notice("custom ticket started with real countdown and private goal")
                            immersive = true
                        }
                    } else { focusRoutine = true }
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-multi-route"), !didPrepareMultiRoutePreview {
                didPrepareMultiRoutePreview = true
                workspaceKey = FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled,
                          let plan = FocusRoutePlan(goal: "完成两组数学练习", studyMinutes: [1,2], stopMinutes: 1) else { return }
                    let log = Logger(subsystem: "com.focushaven.study", category: "MultiRouteSmoke")
                    let oldAudio = sound.hasPlaybackRequest
                    let oldSleep = sound.sleepTimer.deadline
                    // Debug-only representative countdown: real first deadline
                    // is five seconds away, then the app must wait for a tap.
                    store.resetTimer()
                    guard store.startRoute(plan, at: Date.now.addingTimeInterval(-55)) else { return }
                    immersive = true
                    log.notice("multi-route departed on real deadline")
                    try? await Task.sleep(for: .seconds(8))
                    guard !Task.isCancelled else { return }
                    store.tick()
                    guard !store.session.isRunning, store.session.finishedCountdown,
                          store.session.routeActionTitle == "开始停靠", store.session.activeRoute?.segmentIndex == 0,
                          sound.hasPlaybackRequest == oldAudio, sound.sleepTimer.deadline == oldSleep else {
                        log.error("route failed to wait before stop")
                        return
                    }
                    log.notice("multi-route waiting at first station; audio and sleep unchanged")
                    let recorded = store.session.history
                    // Simulate the user's explicit continuation, not background advance.
                    store.toggleTimer()
                    if store.session.isRunning, !store.session.isStudyPhase,
                       store.session.activeRoute?.current?.isStop == true, store.session.history == recorded {
                        log.notice("multi-route explicit stop started; study history unchanged")
                    } else { log.error("multi-route stop did not start correctly") }
                }
            }
            if (ProcessInfo.processInfo.arguments.contains("--preview-quick-shortcut") ||
                ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut")), !didPrepareShortcutPreview {
                didPrepareShortcutPreview = true
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled else { return }
                    store.resetTimer()
                    if ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut"),
                       let plan = FocusRoutePlan(goal: "保护正在进行的旅途", studyMinutes: [15,25], stopMinutes: 5) {
                        _ = store.startRoute(plan)
                    }
                    // Exercise the same one-shot handoff as the AppIntent;
                    // this is not a system Siri or Shortcuts-app invocation.
                    shortcutBridge.enqueue(.startClassic)
                    consumeShortcut()
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-focus-routine"),!didPrepareFocusRoutinePreview {
                didPrepareFocusRoutinePreview=true
                workspaceKey=FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    focusRoutine=true
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),!didPreparePresetPreview {
                didPreparePresetPreview=true
                workspaceKey=FocusWorkspaceMode.sleep.rawValue
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    let before=store.session
                    if let preset=ScenePresetCatalog.curated.first(where:{$0.workspace == .sleep}) {
                        _=ScenePresetCoordinator.apply(preset,sound:sound)
                        if !sound.hasPlaybackRequest && !sound.sleepTimer.isActive && store.session==before {
                            Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke").notice("preset applied without playback")
                        }
                        _=presets.save(preset)
                    }
                    presetLibrary=true
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-running"), !didPrepareSleepWorkspacePreview {
                didPrepareSleepWorkspacePreview=true
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    let previous=store.session
                    sound.startSleepTimer(minutes:30,scene:scene)
                    if sound.isPlaying && sound.sleepTimer.isActive && store.session==previous {
                        Logger(subsystem:"com.focushaven.study",category:"SleepWorkspaceSmoke").notice("sleep active focus untouched")
                    }
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-completion"), !didPrepareCompletionPreview {
                didPrepareCompletionPreview=true
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else {return}
                    // Debug-only countdown with a real deadline seven seconds away.
                    let now=Date.now
                    var demo=FocusSession()
                    demo.changeMode(.countdown,at:now)
                    demo.configure(focus:25,rest:5,countdown:1,at:now)
                    demo.start(at:now.addingTimeInterval(-53))
                    store.session=demo
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-running"), !store.session.isRunning {
                store.toggleTimer()
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-timer-duration"), !didPrepareTimerPreview {
                didPrepareTimerPreview = true
                Task { @MainActor in
                    // Present only once the host dashboard has rendered.
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled else { return }
                    var demo = FocusSession()
                    demo.changeMode(.countdown)
                    demo.configure(focus: 25, rest: 5, countdown: 120)
                    store.session = demo
                    try? await Task.sleep(for: .milliseconds(500))
                    guard !Task.isCancelled else { return }
                    customDurationPanel = true
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-planner"), store.tasks.isEmpty {
                // Only in the isolated Debug simulator. Release installs never seed tasks.
                var physics = StudyTask(title: "物理练习")
                physics.subject = .physics; physics.dueDate = .now
                physics.estimatedMinutes = 25; physics.important = true
                store.addTask(physics)
                var math = StudyTask(title: "数学作业")
                math.estimatedMinutes = 40; math.dueDate = .now; math.subject = .math
                store.addTask(math)
                let reading = StudyTask(title: "复习单词")
                store.addTask(reading)
                let finished = StudyTask(title: "整理课堂笔记")
                store.addTask(finished); store.toggle(finished.id)
                // Illustrative completed intervals, exclusively for the Debug preview.
                let now = Date.now
                var sample = FocusSession()
                sample.changeMode(.stopwatch, at: now.addingTimeInterval(-45*60))
                sample.selectTask(physics.id, at: now.addingTimeInterval(-45*60))
                sample.start(at: now.addingTimeInterval(-45*60))
                sample.pause(at: now.addingTimeInterval(-29*60))
                sample.selectTask(math.id, at: now.addingTimeInterval(-25*60))
                sample.start(at: now.addingTimeInterval(-25*60))
                sample.pause(at: now.addingTimeInterval(-5*60))
                sample.changeMode(.pomodoro, at: now)
                store.session = sample
            }
            #endif
            store.refreshLiveActivity()
            Task { await store.refreshNotificationSettings() }
            consumeShortcut()
        }
        .onChange(of: shortcutBridge.pending?.id) { _, _ in consumeShortcut() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPowerMotion = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                store.tick(); sound.refresh(); store.refreshLiveActivity()
                Task { await store.refreshNotificationSettings() }
                consumeShortcut()
            }
        }
        .fileImporter(isPresented: $showVideoImporter, allowedContentTypes: [.movie]) { result in
            switch result {
            case .success(let url):
                importingVideo = true
                let previous = rainVideoFilename
                Task {
                    do {
                        rainVideoFilename = try await RainVideoStorage.importMovie(from: url, replacing: previous)
                        useBilibili = false
                        useRainVideo = true
                    } catch { videoImportError = error.localizedDescription }
                    importingVideo = false
                }
            case .failure(let error):
                videoImportError = error.localizedDescription
            }
        }
        .alert("视频背景", isPresented: Binding(get: { videoImportError != nil }, set: { if !$0 { videoImportError = nil } })) {
            Button("好", role: .cancel) { videoImportError = nil }
        } message: { Text(videoImportError ?? "") }
        .sheet(isPresented:$presetLibrary) {ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:workspace)}
        .sheet(isPresented:$focusRoutine,onDismiss:{
            if enterFocusAfterRoutine {enterFocusAfterRoutine=false;immersive=true}
        }) {
            FocusRoutineSheet(store:store,sound:sound,scene:scene,elaborate:elaborateMotion,
                              onStarted:{enterFocusAfterRoutine=$0})
        }
        .fullScreenCover(isPresented: $immersive) {
            if workspace == .sleep {SleepImmersiveView(sound:sound,presets:presets)}
            else {ImmersiveView(store:store,sound:sound,presets:presets)}
        }
        .sheet(isPresented: $showBilibiliPicker) {
            BilibiliVideoPicker(existing: bilibiliURL) { reference in
                bilibiliURL = reference.webURL.absoluteString
                useRainVideo = false
                useBilibili = true
            }.presentationDetents([.large])
        }
        .sheet(isPresented: $settings) { TimerSettings(store: store).presentationDetents([.medium, .large]) }
        .sheet(isPresented: $customDurationPanel, onDismiss: {
            if let minutes = pendingCustomMinutes {
                pendingCustomMinutes = nil
                requestPreset(minutes)
            }
        }) {
            if let range = store.session.allowedPresetMinutes {
                TimerDurationEditor(minutes: Int(store.session.duration / 60), range: range) { pendingCustomMinutes = $0 }
                    .presentationDetents([.medium])
            }
        }
        .confirmationDialog("更改计时设置？", isPresented: Binding(get: { pendingTimerConfiguration != nil }, set: { if !$0 { pendingTimerConfiguration = nil } }),
                            titleVisibility: .visible, presenting: pendingTimerConfiguration) { change in
            Button("更改并重置", role: .destructive) {
                applyTimerConfiguration(change); pendingTimerConfiguration = nil
            }
            Button("取消", role: .cancel) { pendingTimerConfiguration = nil }
        } message: { _ in Text("当前暂停计时将重置，已经记录的专注时间不会丢失。") }
        .sheet(item: $editedTask) { task in
            TaskEditor(task: task, creating: creatingTask, save: { changed in
                if creatingTask {
                    store.addTask(changed)
                    taskFilter = TaskFilter.upcoming.includes(changed, on: .now) ? .upcoming : .today
                    newTask = ""
                } else { store.edit(changed) }
            })
                .presentationDetents([.large])
        }
        .alert("环境音", isPresented: Binding(get: { sound.errorMessage != nil }, set: { if !$0 { sound.errorMessage = nil } })) {
            Button("好", role: .cancel) { sound.errorMessage = nil }
        } message: { Text(sound.errorMessage ?? "") }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Image(systemName: "leaf.fill").foregroundStyle(scene.accent)
                    Text("FOCUS HAVEN").tracking(3).font(.system(size: 10, weight: .semibold, design: .monospaced)).foregroundStyle(.white.opacity(0.72))
                }
                Text("静屿").font(.system(size: compact ? 29 : 35, weight: .semibold, design: .rounded))
                HStack(spacing:6) {
                    Text(Date.now,format:.dateTime.month(.wide).day().weekday(.wide))
                    Text("·")
                    Text(workspace == .focus ? "专注当下":"安静入夜").foregroundStyle(scene.accent)
                }.font(compact ? .caption:.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Button { immersive = true } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right").font(.title3).frame(width: 47, height: 47)
            }.buttonStyle(.glass).accessibilityLabel(workspace == .sleep ? "进入助眠沉浸模式":"进入专注沉浸模式")
            Button { settings = true } label: {
                Image(systemName: "slider.horizontal.3").font(.title3).frame(width: 47, height: 47)
            }.buttonStyle(.glass).accessibilityLabel("计时与通知设置")
        }
    }

    /// The shortcut is consumed on the active view only. No private goal is
    /// passed to Siri and no existing countdown, pause, or audio is replaced.
    private func consumeShortcut() {
        guard scenePhase == .active, let request = shortcutBridge.take() else { return }
        store.tick()
        guard let decision = request.decision(for: store.session, now: .now) else { return }
        // Never dismiss an editor or discard unsaved work to fulfill a shortcut.
        if settings || presetLibrary || focusRoutine || creatingTask || editedTask != nil ||
            customDurationPanel || showBilibiliPicker || showVideoImporter {
            shortcutNotice = "请先完成当前编辑，再使用快捷指令。"
            return
        }
        let before = store.session
        let beforeAudio = sound.hasPlaybackRequest
        let beforeSleep = sound.sleepTimer.deadline
        let leaveImmersive = immersive && workspace != .focus
        if leaveImmersive { immersive = false }
        workspaceKey = FocusWorkspaceMode.focus.rawValue
        shortcutNotice = nil
        switch decision {
        case .plan:
            if immersive { immersive = false }
            Task { @MainActor in
                try? await Task.sleep(for:.milliseconds(400))
                guard !Task.isCancelled, scenePhase == .active else { return }
                focusRoutine = true
            }
        case .keepCurrent:
            // Show the current countdown or stop without touching its state.
            if request.action == .startClassic {
                immersive = false
                shortcutNotice = "已保留当前旅途，未替换专注进度。"
            }
            #if DEBUG
            if store.session == before && sound.hasPlaybackRequest == beforeAudio && sound.sleepTimer.deadline == beforeSleep {
                Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke").notice("shortcut kept existing journey and audio unchanged")
            }
            #endif
        case .startClassic:
            guard store.startProgram(.classic,intention:"") else { return }
            let deadline = store.session.deadline
            #if DEBUG
            if store.session.isRunning && store.session.focusMinutes == 25 &&
               sound.hasPlaybackRequest == beforeAudio && sound.sleepTimer.deadline == beforeSleep {
                Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke").notice("shortcut started 25 minute focus without changing sound or sleep")
            }
            #endif
            Task { @MainActor in
                if leaveImmersive { try? await Task.sleep(for:.milliseconds(400)) }
                guard !Task.isCancelled,scenePhase == .active,store.session.deadline == deadline else { return }
                immersive = true
            }
        }
    }

    private var timerCard: some View {
        VStack(spacing: compact ? 12 : 19) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(journeyDial ? "专注旅途":"专注时刻").font(.title2.weight(.semibold))
                    Text(store.session.activeRoute?.stationLabel ?? (store.session.mode == .pomodoro ? (store.session.phase == .focus ? "专注 · 一次只做一件事" : store.session.phase.title + " · 恢复能量") : store.session.mode.title)).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {focusRoutine=true} label: {
                    Label("规划旅途",systemImage:"tram.fill").font(.caption.weight(.medium))
                        .padding(.horizontal,6).padding(.vertical,5)
                }.buttonStyle(.glass).tint(scene.accent)
            }
            if let shortcutNotice {
                HStack {
                    Text(shortcutNotice).font(.caption).foregroundStyle(scene.accent)
                    Spacer()
                    Button { self.shortcutNotice = nil } label: { Image(systemName:"xmark").font(.caption) }
                        .buttonStyle(.plain).accessibilityLabel("关闭快捷指令提示")
                }
            }
            HStack(spacing:6) {
                if let goal=store.focusIntention,!journeyDial {
                    Label(goal,systemImage:"scope").font(.caption.weight(.medium)).lineLimit(1).foregroundStyle(scene.accent)
                } else {
                    Text("今日 \(store.session.completedRounds(on:.now)) 轮").font(.caption.monospacedDigit()).foregroundStyle(scene.accent)
                }
                Spacer()
            }
            if store.session.mode == .pomodoro {
                HStack(spacing: 7) {
                    ForEach(0..<store.session.rules.roundsPerLongBreak, id: \.self) { i in
                        Capsule()
                            .fill(i < store.session.cycleProgress ? scene.accent : Color.white.opacity(0.12))
                            .frame(height: 3)
                    }
                    Text("\(store.session.cycleProgress)/\(store.session.rules.roundsPerLongBreak)")
                        .font(.caption2.monospacedDigit()).foregroundStyle(.secondary)
                }.accessibilityLabel("当前番茄组进度")
            }
            if let task = store.selectedTask {
                HStack(spacing: 7) {
                    Image(systemName: "scope").foregroundStyle(scene.accent)
                    Text(task.title).font(.caption.weight(.medium)).lineLimit(1)
                    Spacer()
                    Button { store.selectTask(nil) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 28, height: 28) }
                        .buttonStyle(.plain).accessibilityLabel("取消关联任务")
                }.padding(.horizontal, 10).padding(.vertical, 3)
                    .background(scene.accent.opacity(0.09), in: Capsule())
            }
            if store.session.activeRoute == nil {
            Picker("计时模式", selection: Binding(get: { store.session.mode }, set: { requestMode($0) })) {
                ForEach(TimerMode.allCases) { mode in Text(mode.title).tag(mode) }
            }.pickerStyle(.segmented).disabled(store.session.isRunning)
                .accessibilityHint(store.session.isRunning ? "暂停计时后可切换模式" : "")
            if store.session.mode != .stopwatch {
                let quick = store.session.quickPresetMinutes
                HStack(spacing: 8) {
                    ForEach(quick, id: \.self) { minutes in
                        let selected = Int(store.session.duration / 60) == minutes
                        Button {
                            requestPreset(minutes)
                        } label: {
                            Text("\(minutes)m")
                                .font(.caption.monospacedDigit().weight(.medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, compact ? 6 : 8)
                                .background {
                                    ZStack {
                                    Capsule().fill(.white.opacity(0.05))
                                    if selected {
                                        if elaborateMotion {
                                            Capsule().fill(scene.accent.opacity(0.20))
                                                .matchedGeometryEffect(id:"active-preset",in:presetGlass)
                                        } else {
                                            Capsule().fill(scene.accent.opacity(0.20))
                                        }
                                    }
                                    }
                                }
                                .foregroundStyle(selected ? scene.accent : Color.white.opacity(0.67))
                        }.buttonStyle(.plain)
                            .accessibilityLabel("\(minutes) 分钟")
                            .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                    Menu {
                        ForEach(store.session.additionalPresetMinutes, id: \.self) { minutes in
                            Button("\(minutes) 分钟") { requestPreset(minutes) }
                        }
                        Button("自定义分钟数…", systemImage: "slider.horizontal.3") { customDurationPanel = true }
                    } label: {
                        Image(systemName:"ellipsis").font(.caption.weight(.semibold))
                            .frame(width: 32,height: 28)
                            .background(Color.white.opacity(0.06),in: Capsule())
                            .foregroundStyle(scene.accent)
                    }.accessibilityLabel("更多计时预设")
                }.disabled(store.session.isRunning).opacity(store.session.isRunning ? 0.55 : 1)
            }
            } else {
                Text("每一站结束后，由你决定何时继续。重置可结束当前路线。")
                    .font(.caption2).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)
            }
            TimelineView(.animation(minimumInterval: quietWindow ? 1:(journeyDial ? 0.5:(elaborateMotion ? 1.0/30.0 : 0.15)),
                                    paused: !store.session.isRunning || scenePhase != .active)) { timeline in
                let seconds = store.session.displaySeconds(at: timeline.date)
                let progress = store.session.mode == .stopwatch
                    ? store.session.elapsedAt(timeline.date).truncatingRemainder(dividingBy:60) / 60
                    : store.session.progress(at: timeline.date)
                if journeyDial {
                    VStack(spacing:12) {
                        Text(timeString(seconds))
                            .font(.system(size:compact ? 60:74,weight:.light,design:.rounded))
                            .monospacedDigit().contentTransition(.numericText())
                            .minimumScaleFactor(0.5).lineLimit(1)
                            .accessibilityLabel("计时器").accessibilityValue(timeString(seconds))
                        JourneyRoute(journey:FocusJourney(session:store.session,intention:store.focusIntention,
                            taskTitle:store.selectedTask?.title,at:timeline.date),accent:scene.accent,compact:compact)
                    }.padding(.vertical,8)
                } else {
                    ZStack {
                    FocusDial(progress:progress,accent:scene.accent,active:store.session.isRunning,elaborate:elaborateMotion)
                    VStack(spacing: 8) {
                        Text(timeString(seconds))
                            .font(.system(size: seconds >= 3600 ? (compact ? 31 : 39) : (compact ? 43 : 52), weight: .light, design: .rounded))
                            .monospacedDigit().contentTransition(.numericText()).minimumScaleFactor(0.6).lineLimit(1)
                            .animation(elaborateMotion ? .easeOut(duration:0.22) : nil,value:seconds)
                        Text(store.session.isRunning ? "进行中" : (store.session.finishedCountdown ? "已完成" : "准备好时开始"))
                            .font(.caption).foregroundStyle(.secondary)
                            .contentTransition(.opacity)
                    }.padding(22)
                }.frame(width: compact ? 163 : 208, height: compact ? 163 : 208)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("计时器")
                    .accessibilityValue(timeString(seconds))
                }
            }.overlay {
                CompletionHalo(token:store.completionPulseID,occurredAt:store.completionPulseAt,accent:scene.accent,enabled:elaborateMotion)
                    .frame(width:compact ? 163:208,height:compact ? 163:208)
            }
            if let completion = store.completionMessage {
                Text(completion).font(.subheadline).foregroundStyle(scene.accent)
            }
            if store.session.mode == .pomodoro && store.session.phase != .focus {
                Button("跳过休息") { store.skipRest() }.font(.caption).foregroundStyle(scene.accent)
            }
            GlassEffectContainer(spacing: 15) {
                HStack(spacing: 15) {
                    Button {
                        withAnimation(elaborateMotion ? .spring(response:0.28,dampingFraction:1.0) : nil) { store.toggleTimer() }
                    } label: {
                        Group {
                            if let action = store.session.routeActionTitle {
                                Label(action, systemImage: "tram.fill")
                            } else {
                                PolishedTimerButtonLabel(running:store.session.isRunning,elaborate:elaborateMotion)
                            }
                        }.font(.headline).frame(maxWidth: .infinity).padding(.vertical, compact ? 6 : 10)
                    }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                    Button { store.resetTimer() } label: {
                        Image(systemName: "arrow.counterclockwise").frame(width: 44, height: 44)
                    }.buttonStyle(.glass).accessibilityLabel(store.session.activeRoute != nil ? "结束当前旅途" : "重置")
                }
            }
        }.padding(compact ? 16 : 21).modifier(Panel())
    }

    private var environmentCard: some View {
        VStack(alignment: .leading, spacing: compact ? 11 : 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quietWindow ? "静听环境":"沉浸环境").font(.headline)
                    Text(sound.isAwaitingResume ? "声音已暂停 · 等待系统恢复" : (sound.distinctLayer(visual:scene).map {sound.resolvedSource(visual:scene).title+" · "+$0.title+" 混合"} ?? (sound.overrideScene == nil ? scene.subtitle : "独立环境音 · "+sound.resolvedSource(visual:scene).title))).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                QuietWindowButton(enabled:quietBinding,accent:scene.accent)
                Button {presetLibrary=true} label: {
                    Image(systemName:"bookmark").font(.headline).frame(width:42,height:42)
                }.buttonStyle(.glass).accessibilityLabel("音景收藏")
                Button { sound.toggle(scene: scene) } label: {
                    Image(systemName: sound.isAwaitingResume ? "speaker.badge.exclamationmark" : (sound.isPlaying ? "speaker.wave.2.fill" : "speaker.slash.fill"))
                        .font(.title3).frame(width: 44, height: 44)
                }.buttonStyle(.glass).accessibilityLabel(sound.playbackLabel)
            }
            if quietWindow {
                HStack {
                    Label("纯音频 · 无场景渲染",systemImage:"headphones").font(.caption).foregroundStyle(scene.accent)
                    Spacer()
                    Menu {
                        ForEach(AmbientScene.allCases) { item in
                            Button(item.title,systemImage:item.symbol) {sceneKey=item.rawValue;sound.changeScene(item)}
                        }
                    } label: {Label(scene.title,systemImage:"chevron.down").font(.caption)}
                    .tint(scene.accent)
                }
            } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                ForEach(AmbientScene.allCases) { item in
                    Button {
                        withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0) : nil) { sceneKey = item.rawValue }
                        sound.changeScene(item)
                    } label: {
                        SceneThumbnailTile(scene:item,selected:scene==item,compact:true,motion:elaborateMotion,
                                           selectionNamespace:sceneGlass)
                    }.buttonStyle(.plain).accessibilityLabel(item.title).accessibilityAddTraits(scene == item ? .isSelected : [])
                }
            }
            if scene == .rain {
                HStack {
                    Label(showingBilibili ? "B 站视频 · 联网" : (useRainVideo && RainVideoStorage.url(for: rainVideoFilename) != nil ? "本地视频 · 静音" : (photoScenes ? (bundledVideo ? "真实动态雨林 · 离线" : (hdScenes ? "高清雾林 · 实时降雨":"阴雨摄影 · 实时天气")) : "原生绘制 · 离线")), systemImage: "viewfinder")
                        .font(.caption).foregroundStyle(scene.accent)
                    Spacer()
                    if importingVideo { ProgressView().scaleEffect(0.8) }
                    Menu {
                        Button("真实动态雨林 · 离线",systemImage:"play.rectangle.fill") { photoScenes=true;bundledVideo=true;useRainVideo=false;useBilibili=false }
                        Button("高清雾林 · 实时降雨",systemImage:"cloud.rain") {hdScenes=true;photoScenes=true;bundledVideo=false;useRainVideo=false;useBilibili=false}
                        Button("阴雨摄影 · 标准天气",systemImage:"camera.aperture") {hdScenes=false;photoScenes=true;bundledVideo=false;useRainVideo=false;useBilibili=false}
                        Button("原生绘制 · 实时雨林",systemImage:"leaf") { photoScenes=false;useRainVideo=false;useBilibili=false }
                        if RainVideoStorage.url(for: rainVideoFilename) != nil {
                            Button("已导入视频", systemImage: "play.rectangle") { useBilibili = false; useRainVideo = true }
                        }
                        Button("导入本地雨林视频", systemImage: "folder") { showVideoImporter = true }
                        if bilibiliReference != nil {
                            Button("已添加的 B 站视频",systemImage:"play.rectangle") { useRainVideo=false;useBilibili=true }
                        }
                        Button("选择 B 站雨声视频",systemImage:"link") { showBilibiliPicker = true }
                    } label: {
                        Label("背景模式", systemImage: "chevron.down").font(.caption.weight(.medium))
                    }.disabled(importingVideo).tint(scene.accent)
                }
                if showingBilibili, BackgroundRenderBudget.sceneLayersAllowed(quiet:quietWindow,visible:!immersive), let reference = bilibiliReference {
                    BilibiliVideoPanel(reference:reference,active:!immersive && scenePhase == .active)
                    HStack {
                        Button("更换视频") { showBilibiliPicker=true }.font(.caption)
                        Spacer()
                        Button("恢复离线背景") { useBilibili=false;photoScenes=true;bundledVideo=true }.font(.caption)
                    }.foregroundStyle(scene.accent)
                } else if !useRainVideo {
                    if photoScenes && bundledVideo {
                        Text("真实连续降雨实拍 · 画面循环 · 默认静音").font(.caption2).foregroundStyle(.secondary)
                    } else {
                        Picker("雨量", selection: $rainIntensity) {
                        Text("细雨").tag(0); Text("稳雨").tag(1); Text("大雨").tag(2)
                        }.pickerStyle(.segmented).accessibilityLabel("实时渲染雨量")
                    }
                    if photoScenes {
                        Picker("雨林光照",selection:$rainLighting) {
                            ForEach(PhotographicRainLight.allCases) { light in
                                Text(light.title).tag(light.rawValue)
                            }
                        }.pickerStyle(.segmented).accessibilityLabel("摄影雨林光照")
                    }
                }
            } else if photoScenes {
                HStack {
                    Label(liveSceneVideos ? (HDScenePolicy.video(sceneKey:scene.rawValue,enabled:hdScenes) ? "原生 4K 实拍 · 离线":"真实动态实拍 · 离线") : "摄影底图 · 实时光影",systemImage:"viewfinder")
                        .font(.caption).foregroundStyle(scene.accent)
                    Spacer()
                    Button(liveSceneVideos ? "切换实时光影" : "切换实拍",systemImage:"arrow.triangle.2.circlepath") {
                        liveSceneVideos.toggle()
                    }.font(.caption).tint(scene.accent)
                }
                if HDScenePolicy.video(sceneKey:scene.rawValue,enabled:true) {
                    Button {hdScenes.toggle()} label: {
                        Label(hdScenes ? "已启用原生 4K · 切换标准":"标准素材 · 切换原生 4K",systemImage:hdScenes ? "4k.tv.fill":"tv")
                            .font(.caption)
                    }.tint(scene.accent)
                }
            }
            }
            HStack(spacing: 10) {
                Image(systemName: "speaker.fill").font(.caption).foregroundStyle(.secondary)
                Slider(value: $sound.volume, in: 0...1).tint(scene.accent).accessibilityLabel("环境音音量")
                Text("\(Int(sound.volume * 100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            HStack {
                AmbientSourceControl(sound:sound,scene:scene)
                Spacer(minLength:0)
                SleepTimerControl(sound:sound,scene:scene)
            }
        }.padding(compact ? 15 : 19).modifier(Panel())
    }

    private var taskCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("学习计划").font(.title3.bold())
                    Text("把大目标拆成小步骤").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(doneCount)/\(visibleTasks.count)").font(.subheadline.monospacedDigit()).foregroundStyle(scene.accent)
            }
            Picker("任务筛选", selection: $taskFilter) {
                ForEach(TaskFilter.allCases) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)
            ProgressView(value: visibleTasks.isEmpty ? 0 : Double(doneCount) / Double(visibleTasks.count)).tint(scene.accent)
            if !visibleTasks.isEmpty {
                workloadSummary
            }
            HStack(spacing: 9) {
                TextField("添加作业或目标…", text: $newTask)
                    .focused($taskInputFocused).submitLabel(.done).onSubmit(addTask)
                    .padding(13).background(.white.opacity(0.075), in: RoundedRectangle(cornerRadius: 14))
                Button(action: addTask) {
                    Image(systemName: "plus").font(.title3.weight(.medium)).frame(width: 44, height: 44)
                }.buttonStyle(.glass).disabled(newTask.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty).accessibilityLabel("添加任务")
            }
            Button {
                creatingTask = true
                editedTask = StudyTask(title: newTask.trimmingCharacters(in: .whitespacesAndNewlines))
                taskInputFocused = false
            } label: {
                Label("详细添加计划", systemImage: "list.bullet.rectangle.portrait").font(.caption.weight(.medium))
            }.tint(scene.accent)
            if visibleTasks.isEmpty {
                VStack(spacing: 9) {
                    Image(systemName: "checklist").font(.system(size: 29, weight: .light)).foregroundStyle(scene.accent)
                    Text(taskFilter == .upcoming ? "暂时没有未来计划" : "从第一个小目标开始").font(.subheadline.weight(.medium))
                    Text("比如完成一道物理题").font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity).padding(.vertical, 33)
            } else {
                VStack(spacing: 0) {
                    ForEach(visibleTasks) { task in
                        HStack(spacing: 12) {
                            Button {
                                withAnimation(reduceMotion ? nil : .snappy) { store.toggle(task.id) }
                            } label: {
                                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                                    .contentTransition(elaborateMotion ? .symbolEffect(.replace) : .identity)
                                    .font(.title2).foregroundStyle(task.isDone ? scene.accent : .white.opacity(0.55))
                                    .frame(width: 34, height: 44)
                            }.buttonStyle(.plain).accessibilityLabel(task.isDone ? "标记未完成：\(task.title)" : "完成：\(task.title)")
                            VStack(alignment: .leading, spacing: 5) {
                                Text(task.title).strikethrough(task.isDone).foregroundStyle(task.isDone ? .secondary : .primary).font(.subheadline)
                                HStack(spacing: 6) {
                                    if let subject = task.subject {
                                        Text(subject.rawValue).foregroundStyle(scene.accent)
                                    }
                                    if store.session.selectedTaskID == task.id {
                                        Image(systemName: "scope").foregroundStyle(scene.accent).accessibilityLabel("当前专注任务")
                                    }
                                    if task.important == true {
                                        Image(systemName: "flag.fill").foregroundStyle(.orange).accessibilityLabel("重要")
                                    }
                                    if let date = task.dueDate {
                                        Label {
                                            Text(date, format: .dateTime.month().day())
                                        } icon: { Image(systemName: "calendar") }
                                        .foregroundStyle(task.isOverdue() ? Color.orange : Color.white.opacity(0.6))
                                    }
                                }.font(.caption2).lineLimit(1)
                                taskTimeProgress(task)
                                if let notes = task.notes, !notes.isEmpty {
                                    Text(notes).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                            Spacer(minLength: 7)
                            Menu {
                                if !task.isDone {
                                    if store.session.selectedTaskID == task.id {
                                        Button("取消专注关联", systemImage: "xmark.circle") { store.selectTask(nil) }
                                    } else {
                                        Button("设为当前专注", systemImage: "scope") { store.selectTask(task.id) }
                                    }
                                }
                                Button("编辑", systemImage: "pencil") { creatingTask = false; editedTask = task }
                                if taskSort == .manual {
                                    Button("置顶", systemImage: "arrow.up.to.line") {
                                        withAnimation(reduceMotion ? nil : .snappy) { store.moveToTop(task.id) }
                                    }
                                }
                                Button("删除", systemImage: "trash", role: .destructive) {
                                    withAnimation(reduceMotion ? nil : .snappy) { store.delete(task.id) }
                                }
                            } label: {
                                Image(systemName: "ellipsis").frame(width: 35, height: 44)
                            }.tint(scene.accent).accessibilityLabel("任务选项")
                        }
                        if task.id != visibleTasks.last?.id { Divider().overlay(.white.opacity(0.04)) }
                    }
                }
            }
            if doneCount > 0 {
                Button("清除当前列表已完成任务") { confirmClear = true }
                    .confirmationDialog("清除当前列表中的已完成任务？", isPresented: $confirmClear, titleVisibility: .visible) {
                        Button("清除", role: .destructive) {
                            let ids = Set(visibleTasks.filter(\.isDone).map(\.id))
                            withAnimation(reduceMotion ? nil : .snappy) { store.clearCompleted(identifiers: ids) }
                        }
                        Button("取消", role: .cancel) {}
                    }
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }.padding(20).modifier(Panel())
    }
    private var workloadSummary: some View {
        TimelineView(.periodic(from: .now, by: store.session.isRunning ? 30 : 60)) { t in
            let workload = StudyWorkload(tasks: visibleTasks, session: store.session, at: t.date)
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(workloadLabel(workload))
                        .font(.caption.weight(.medium)).foregroundStyle(scene.accent)
                    if workload.unestimatedTasks > 0 {
                        Text("\(workload.unestimatedTasks) 项未估时").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 2)
                Menu {
                    Picker("排序", selection: $taskSortKey) {
                        ForEach(StudyTaskSort.allCases) { sort in Text(sort.rawValue).tag(sort.rawValue) }
                    }
                } label: {
                    Label(taskSort.rawValue, systemImage: "arrow.up.arrow.down").font(.caption)
                }.tint(scene.accent)
            }
        }
    }
    private func workloadLabel(_ workload: StudyWorkload) -> String {
        if workload.estimatedTasks == 0 {
            return workload.unestimatedTasks == 0 ? "当前列表已完成" : "未设置预计时间"
        }
        return workload.remainingMinutes == 0 ? "预计时长已用完" : "预计还需 \(workload.remainingMinutes) 分钟"
    }
    private func taskTimeProgress(_ task: StudyTask) -> some View {
        TimelineView(.periodic(from: .now, by: store.session.isRunning ? 30 : 60)) { time in
            let seconds = store.session.taskSeconds(for: task.id, asOf: time.date)
            let minutes = Int(seconds / 60)
            if let estimate = task.validEstimatedMinutes {
                VStack(alignment: .leading, spacing: 4) {
                    Text("已专注 \(minutes) / 预计 \(estimate) 分钟")
                        .font(.caption2).foregroundStyle(scene.accent.opacity(0.9))
                    ProgressView(value: min(1, seconds / Double(estimate * 60))).tint(scene.accent)
                        .accessibilityLabel("预计专注时长进度")
                }
            } else if minutes > 0 {
                Text("已专注 \(minutes) 分钟").font(.caption2).foregroundStyle(scene.accent.opacity(0.8))
            }
        }
    }
    private func requestMode(_ mode: TimerMode) {
        guard store.session.activeRoute == nil, !store.session.isRunning, store.session.mode != mode else { return }
        requestTimerConfiguration(.mode(mode))
    }
    private func requestPreset(_ minutes: Int) {
        guard store.session.acceptsPreset(minutes) else { return }
        requestTimerConfiguration(.duration(minutes))
    }
    private func requestTimerConfiguration(_ change: PendingTimerConfiguration) {
        if store.session.elapsed > 0, !store.session.finishedCountdown {
            pendingTimerConfiguration = change
        } else { applyTimerConfiguration(change) }
    }
    private func applyTimerConfiguration(_ change: PendingTimerConfiguration) {
        guard !store.session.isRunning else { return }
        withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0) : nil) {
            switch change {
            case .mode(let mode): store.setMode(mode)
            case .duration(let minutes): store.applyPreset(minutes: minutes)
            }
        }
    }
    private func addTask() {
        withAnimation(reduceMotion ? nil : .snappy) {
            store.addTask(newTask)
            if taskFilter == .upcoming { taskFilter = .today }
        }
        newTask = ""
    }
    private func timeString(_ seconds: Int) -> String {
        seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60) : String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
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
struct TimerSettings: View {
    var store: StudyStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft: TimerSettingsDraft
    @Environment(\.openURL) private var openURL
    init(store: StudyStore) {
        self.store = store
        _draft = State(initialValue: TimerSettingsDraft(session: store.session))
    }
    @AppStorage("focus.dailyGoalMinutes") private var goalMinutes = 120
    @AppStorage("appearance.panelFrost") private var panelFrost = 0.42
    @AppStorage("appearance.sceneDim") private var sceneDim = 0.05
    @AppStorage("appearance.photoScenes") private var photoScenes = true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos = true
    @AppStorage("appearance.hdScenes") private var hdScenes = true
    @AppStorage("appearance.economyRendering") private var economyRendering = false
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion = true
    @AppStorage("appearance.immersiveDial") private var immersiveDial=ImmersiveDialStyle.journey.rawValue
    @AppStorage("focus.quietWindow") private var focusQuiet=false
    @AppStorage("sleep.quietWindow") private var sleepQuiet=false
    var body: some View {
        NavigationStack {
            Form {
                Section("番茄钟") {
                    Stepper("专注 \(draft.focus) 分钟", value: $draft.focus, in: 1...180)
                    Stepper("短休息 \(draft.rest) 分钟", value: $draft.rest, in: 1...60)
                    Stepper("长休息 \(draft.longRest) 分钟", value: $draft.longRest, in: 1...120)
                    Stepper("每 \(draft.rounds) 轮进入长休息", value: $draft.rounds, in: 2...12)
                    Toggle("前台自动衔接下一阶段", isOn: $draft.autoAdvance)
                    Text("仅在应用前台到点时自动开始；长期离开 App 时不会虚增专注记录。").font(.caption).foregroundStyle(.secondary)
                }
                Section("倒计时") { Stepper("\(draft.countdown) 分钟", value: $draft.countdown, in: 1...240) }
                Section("目标") { Stepper("每日专注 \(goalMinutes) 分钟", value: $goalMinutes, in: 15...480, step: 15) }
                Section("视觉") {
                    Toggle("专注静听模式",isOn:$focusQuiet)
                    Toggle("助眠静听模式",isOn:$sleepQuiet)
                    Text("纯黑背景保留计时与声音控件；不启动视频、天气动效或照片解码，也不会自动播放声音。").font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Text("卡片雾化")
                        Slider(value: $panelFrost, in: 0.22...0.85)
                            .accessibilityLabel("卡片雾化程度")
                    }
                    Text("雾化越低，雨林背景越清晰；启用系统增强对比度时自动增强可读性。")
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Text("背景暗度")
                        Slider(value:$sceneDim,in:0...0.40).accessibilityLabel("背景暗度")
                    }
                    Toggle("摄影质感背景",isOn:$photoScenes)
                    Text("六种场景均可离线播放真实实拍视频，也可切换匹配摄影图片及实时光影，关闭后为原生插画。").font(.caption).foregroundStyle(.secondary)
                    Toggle("其他场景使用实拍视频（雨林单独设置）",isOn:$liveSceneVideos).disabled(!photoScenes)
                    Toggle("原生高清场景",isOn:$hdScenes).disabled(!photoScenes)
                    Text("窗雨和溪流升级原生 3840×2160 实拍循环，雾林使用高清实拍摄影与实时雨雾。关闭可恢复原场景；低电量仍优先节能。")
                        .font(.caption).foregroundStyle(.secondary)
                    Picker("专注计时样式",selection:$immersiveDial) {
                        ForEach(ImmersiveDialStyle.allCases) {style in Label(style.title,systemImage:style.symbol).tag(style.rawValue)}
                    }
                    Toggle("流光动效",isOn:$cinematicMotion)
                    Text("更柔和的场景过渡、流光计时盘与卡片入场；减弱动态效果和节能优先。").font(.caption).foregroundStyle(.secondary)
                    Toggle("节能背景渲染",isOn:$economyRendering)
                    Text("节能、低电量或设备明显发热时改用摄影底图和 15 FPS 动态光影；严重过热、减弱动态效果时停止天气动画，离开前台释放本地视频解码器。").font(.caption).foregroundStyle(.secondary)
                }
                Section("锁屏与提醒") {
                    Toggle("锁屏 / 灵动岛实时计时", isOn: Binding(get: { store.liveActivityEnabled }, set: { store.liveActivityEnabled = $0 }))
                    Text("按需开启。只显示计时状态，不展示作业名称或备注。").font(.caption).foregroundStyle(.secondary)
                    if store.liveActivityEnabled && !store.liveActivity.supported {
                        Text("系统当前不允许实时活动，可在系统设置中调整。").font(.caption).foregroundStyle(.secondary)
                    }
                    if let error = store.liveActivity.errorMessage {
                        Text(error).font(.caption).foregroundStyle(.secondary)
                    }
                    Toggle("前台完成时触感提醒", isOn: Binding(get: { store.foregroundHapticsEnabled }, set: { store.foregroundHapticsEnabled = $0 }))
                    Text(store.notificationDetail).font(.caption).foregroundStyle(.secondary)
                    if store.notificationStatus == .notDetermined {
                        Button("允许计时完成通知") { Task { await store.requestNotifications() } }
                    } else {
                        Button("打开系统通知设置") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    }
                    if let error = store.notificationError { Text(error).font(.caption).foregroundStyle(.secondary) }
                }
                Section("数据管理") {
                    NavigationLink("学习数据备份与导出") { DataToolsView(store: store) }
                    NavigationLink("环境音来源与音质") { SoundCreditsView() }
                    NavigationLink("摄影背景来源与许可") { PhotoCreditsView() }
                }
                Section { Text(draft.requiresTimerReset(comparedTo: store.session) ? "更改计时时长或组轮数会重置当前计时。" : "未更改计时时长，保存不会重置当前计时。").font(.caption).foregroundStyle(.secondary) }
            }.navigationTitle("计时设置")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {
                            store.applyTimerSettings(draft)
                            dismiss()
                        }
                    }
                }
                .task { await store.refreshNotificationSettings() }
        }
    }
}

private struct TimerDurationEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    let range: ClosedRange<Int>
    let save: (Int) -> Void
    init(minutes: Int, range: ClosedRange<Int>, save: @escaping (Int) -> Void) {
        self.range = range; self.save = save
        _minutes = State(initialValue: min(range.upperBound,max(range.lowerBound,minutes)))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("计时长度") {
                    HStack(alignment:.firstTextBaseline) {
                        Text("\(minutes)").font(.system(size:42,weight:.light,design:.rounded)).monospacedDigit()
                        Text("分钟").foregroundStyle(.secondary)
                    }
                    Slider(value: Binding(get: { Double(minutes) }, set: { minutes = Int($0.rounded()) }),
                           in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                    Stepper("精确调整",value:$minutes,in:range)
                }
                Section {
                    Text("改变暂停计时时长时，已记录的专注时长会保留。").font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle("自定义计时").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) { Button("应用") { save(minutes); dismiss() } }
                }
        }
    }
}
