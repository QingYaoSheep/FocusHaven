import SwiftUI
import UniformTypeIdentifiers
import UserNotifications
import UIKit
#if DEBUG
import OSLog
#endif

private enum WorkspaceUtility: String, CaseIterable, Identifiable {
    case preparation, ambience, plan, progress, night
    var id:Self {self}
    var title:String {
        switch self {
        case .preparation: "旅程"
        case .ambience: "音景"
        case .plan: "计划"
        case .progress: "进度"
        case .night: "夜旅"
        }
    }
    var symbol:String {
        switch self {
        case .preparation: "ticket"
        case .ambience: "waveform"
        case .plan: "checklist"
        case .progress: "chart.bar"
        case .night: "moon.haze"
        }
    }
}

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
    @State private var lowPowerMotion = ProcessInfo.processInfo.isLowPowerModeEnabled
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
    private var automaticSleepWindow:Bool {workspace == .sleep && sound.isSleepNightWindowVisible}
    private var quietWindow:Bool {workspace == .focus ? focusQuiet:(sleepQuiet || automaticSleepWindow)}
    private var quietBinding:Binding<Bool> {
        Binding(get:{workspace == .focus ? focusQuiet:sleepQuiet},set:{value in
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
    @State private var didPrepareNightWindowPreview = false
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
    @State private var utility:WorkspaceUtility?
    @AppStorage("sleep.durationMinutes") private var sleepMinutes=30
    @State private var newTask = ""
    @State private var editedTask: StudyTask?
    @State private var creatingTask = false
    @State private var taskFilter: TaskFilter = .today
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var compact: Bool { horizontalSizeClass == .compact }
    private var elaborateMotion: Bool { !quietWindow && MotionPolicy.allowsElaborate(enabled:cinematicMotion,reduceMotion:reduceMotion,economy:economyMotion,lowPower:lowPowerMotion) }
    private var scene: AmbientScene { AmbientScene(rawValue: sceneKey) ?? .rain }
    private var bilibiliReference: BilibiliVideoReference? { BilibiliVideoReference(bilibiliURL) }
    private var showingBilibili: Bool { scene == .rain && useBilibili && bilibiliReference != nil }

    var body: some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760
            WindowlineWorkspaceShell(wide:wide) {
                if !immersive {
                    SceneBackdrop(scene:scene,animate:workspace != .sleep || sound.sleepCompletedAt == nil,quiet:quietWindow)
                    if !quietWindow {
                        WindowlineSceneScrim(sleeping:workspace == .sleep)
                        if workspace == .sleep {SleepDimmingLayer(sound:sound)}
                    }
                } else {Color.black.ignoresSafeArea()}
            } toolbar: {
                windowlineToolbar
            } content: {
                stageLayout(wide:wide)
            } dock: {
                if !immersive {utilityDock}
            } player: {
                if !immersive {NowPlayingBar(quiet:quietWindow)}
            }
        }
        .onAppear {
            #if DEBUG
            if showPlannerInPreview {utility = .plan}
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
            if ProcessInfo.processInfo.arguments.contains("--preview-night-window"), !didPrepareNightWindowPreview {
                didPrepareNightWindowPreview = true
                workspaceKey=FocusWorkspaceMode.sleep.rawValue
                Task { @MainActor in
                    try? await Task.sleep(for:.seconds(2))
                    guard !Task.isCancelled else { return }
                    let focusSnapshot = store.session
                    let sceneSnapshot = sceneKey
                    let manualQuiet = sleepQuiet
                    let log = Logger(subsystem:"com.focushaven.study",category:"NightWindowSmoke")
                    sound.previewSleepNightWindow(scene:scene)
                    let deadline = sound.sleepTimer.deadline
                    try? await Task.sleep(for:.seconds(7))
                    guard !Task.isCancelled else { return }
                    guard sound.isSleepNightWindowVisible && sound.hasPlaybackRequest && deadline != nil &&
                        deadline == sound.sleepTimer.deadline && focusSnapshot == store.session &&
                        sceneSnapshot == sceneKey && sleepQuiet == manualQuiet && !manualQuiet else {
                        log.error("night window failed to preserve playback, sleep deadline, focus or manual quiet")
                        return
                    }
                    log.notice("night window kept audio, deadlines and scene unchanged")
                    if ProcessInfo.processInfo.arguments.contains("--preview-night-window-restore") {
                        // DEBUG only: hold the real black window for a slow simulator
                        // capture, then invoke exactly the user-visible restore action.
                        try? await Task.sleep(for:.seconds(35))
                        guard !Task.isCancelled, sound.isSleepNightWindowVisible,
                              sound.hasPlaybackRequest, deadline == sound.sleepTimer.deadline else {
                            log.error("night window restore preconditions not met")
                            return
                        }
                        let beforeRestoreFocus = store.session
                        sound.restoreSleepNightWindow()
                        try? await Task.sleep(for:.milliseconds(500))
                        guard !Task.isCancelled else { return }
                        if !sound.isSleepNightWindowVisible && sound.hasPlaybackRequest &&
                           deadline == sound.sleepTimer.deadline && sceneSnapshot == sceneKey &&
                           sleepQuiet == manualQuiet && store.session == beforeRestoreFocus {
                            log.notice("night window restored this session without changing audio, deadline or manual quiet")
                        } else { log.error("night window restore changed state or did not restore") }
                    }
                }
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
                let log = Logger(subsystem: "com.focushaven.study", category: "FocusTicketSmoke")
                log.notice("ticket debug hook entered")
                workspaceKey = FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    do { try await Task.sleep(for: .seconds(2)) }
                    catch { log.error("ticket launch wait cancelled"); return }
                    log.notice("ticket launch wait completed")
                    // Deterministic ID avoids filling the six slots across preview launches.
                    guard let ticket = FocusTicket(id: UUID(uuidString: "09EAE63E-D62E-45BF-ACFD-E47CF223F035")!,
                                                   title: "数学晚自习", minutes: 37, goal: "完成三道解析几何题") else { log.error("ticket factory failed"); return }
                    let before = store.session
                    let playback = sound.hasPlaybackRequest
                    let sleepDeadline = sound.sleepTimer.deadline
                    guard store.saveTicket(ticket) else { log.error("ticket save rejected"); return }
                    guard store.session == before,
                          sound.hasPlaybackRequest == playback, sound.sleepTimer.deadline == sleepDeadline else {
                        log.error("ticket save changed active session or audio")
                        return
                    }
                    log.notice("ticket saved without changing session or audio")
                    if ProcessInfo.processInfo.arguments.contains("--preview-focus-ticket-run") {
                        // Debug-only explicit departure; production confirmation remains intact.
                        if store.session.isRunning { store.resetTimer() }
                        let ticketStart = Date.now
                        guard store.startTicket(ticket.id, intention: ticket.goal) else { log.error("startTicket rejected"); return }
                        let journey = FocusJourney(session: store.session, intention: store.focusIntention, taskTitle: nil, at: .now)
                        if store.session.mode == .countdown && store.session.countdownMinutes == ticket.minutes &&
                           store.session.activeRoute == nil && store.session.isRunning &&
                           (store.session.deadline.map { $0 > .now && abs($0.timeIntervalSince(ticketStart) - Double(ticket.minutes * 60)) < 10 } ?? false) &&
                           journey.stage == .traveling && journey.destination == ticket.goal &&
                           sound.hasPlaybackRequest == playback && sound.sleepTimer.deadline == sleepDeadline {
                            log.notice("custom ticket started with real countdown and private goal")
                            immersive = true
                        } else { log.error("ticket did not install expected deadline, goal and independent audio state") }
                    } else { focusRoutine = true }
                }
            }
            if ProcessInfo.processInfo.arguments.contains("--preview-multi-route"), !didPrepareMultiRoutePreview {
                didPrepareMultiRoutePreview = true
                let log = Logger(subsystem:"com.focushaven.study",category:"MultiRouteSmoke")
                log.notice("multi-route debug hook entered")
                workspaceKey = FocusWorkspaceMode.focus.rawValue
                Task { @MainActor in
                    do {try await Task.sleep(for:.seconds(2))}
                    catch {log.error("multi-route launch wait cancelled");return}
                    log.notice("multi-route launch wait completed")
                    guard let plan = FocusRoutePlan(goal:"完成两组数学练习",studyMinutes:[1,2],stopMinutes:1) else {
                        log.error("multi-route test plan could not validate")
                        return
                    }
                    let oldAudio = sound.hasPlaybackRequest
                    let oldSleep = sound.sleepTimer.deadline
                    log.notice("multi-route before reset")
                    store.resetTimer()
                    log.notice("multi-route after reset")
                    // Debug-only representative countdown using the production clock.
                    let now = Date.now
                    guard store.startRoute(plan,at:now.addingTimeInterval(-55)) else {
                        log.error("multi-route startRoute rejected")
                        return
                    }
                    guard let deadline = store.session.deadline, deadline > Date.now,
                          store.session.isRunning, store.session.activeRoute?.segmentIndex == 0 else {
                        log.error("multi-route did not install a future running first-station deadline")
                        return
                    }
                    log.notice("multi-route departed on real deadline")
                    immersive = true
                    // Observe, never manually tick. Only the production foreground
                    // reconciler may put the journey into its completed waiting state.
                    let limit = deadline.addingTimeInterval(12)
                    while !store.session.finishedCountdown && Date.now < limit {
                        do {try await Task.sleep(for:.milliseconds(250))}
                        catch {log.error("multi-route natural deadline wait cancelled");return}
                    }
                    guard Date.now >= deadline, !store.session.isRunning, store.session.deadline == nil, store.session.finishedCountdown,
                          store.session.routeActionTitle == "开始停靠",store.session.activeRoute?.segmentIndex == 0,
                          let lastRecord = store.session.history?.last,
                          abs(lastRecord.end.timeIntervalSince(deadline)) < 0.02,
                          abs(lastRecord.end.timeIntervalSince(lastRecord.start) - 60) < 0.02,
                          sound.hasPlaybackRequest == oldAudio,sound.sleepTimer.deadline == oldSleep else {
                        log.error("route failed to wait before stop at the naturally reconciled deadline")
                        return
                    }
                    log.notice("multi-route waiting at first station; audio and sleep unchanged")
                    let recorded = store.session.history
                    // The explicit action happens only after natural completion.
                    store.toggleTimer()
                    if store.session.isRunning,!store.session.isStudyPhase,
                       store.session.activeRoute?.current?.isStop == true,store.session.history == recorded {
                        log.notice("multi-route explicit stop started; study history unchanged")
                    } else {log.error("multi-route stop did not start correctly")}
                }
            }
            if (ProcessInfo.processInfo.arguments.contains("--preview-quick-shortcut") ||
                ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut")), !didPrepareShortcutPreview {
                didPrepareShortcutPreview = true
                let log = Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke")
                log.notice("shortcut debug hook entered")
                Task { @MainActor in
                    do { try await Task.sleep(for: .seconds(2)) }
                    catch { log.error("shortcut launch wait cancelled"); return }
                    log.notice("shortcut launch wait completed")
                    let limit = Date.now.addingTimeInterval(12)
                    // The previous View value can carry an inactive environment
                    // snapshot. Read UIApplication's live state only for this fixture.
                    while UIApplication.shared.applicationState != .active && Date.now < limit {
                        do { try await Task.sleep(for:.milliseconds(250)) }
                        catch { log.error("shortcut active wait cancelled"); return }
                    }
                    guard UIApplication.shared.applicationState == .active else { log.error("shortcut foreground was not active"); return }
                    log.notice("shortcut live foreground active")
                    store.resetTimer()
                    log.notice("shortcut debug reset for fixture")
                    if ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut") {
                        guard let plan = FocusRoutePlan(goal: "保护正在进行的旅途", studyMinutes: [15,25], stopMinutes: 5),
                              store.startRoute(plan), store.session.isRunning,
                              store.session.activeRoute?.segmentIndex == 0,
                              (store.session.deadline.map { $0 > .now } ?? false) else {
                            log.error("shortcut protected route fixture failed")
                            return
                        }
                        log.notice("shortcut protected route fixture started")
                    }
                    // Exercise the same one-shot handoff as the AppIntent;
                    // this is not a system Siri or Shortcuts-app invocation.
                    shortcutBridge.enqueue(.startClassic)
                    log.notice("shortcut request enqueued for foreground consumption")
                    // Use the same current-view onChange/foreground consumer as a
                    // real AppIntent; never consume from this earlier View snapshot.
                    let consumeLimit=Date.now.addingTimeInterval(10)
                    while shortcutBridge.pending != nil && Date.now < consumeLimit {
                        do {try await Task.sleep(for:.milliseconds(250))}
                        catch {log.error("shortcut consumption wait cancelled");return}
                    }
                    if shortcutBridge.pending == nil {log.notice("shortcut pending request consumed")}
                    else {log.error("shortcut request was not consumed by active view")}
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
            if ProcessInfo.processInfo.arguments.contains("--preview-utility-plan") {
                let before=store.session
                let playback=sound.hasPlaybackRequest
                let sleepDeadline=sound.sleepTimer.deadline
                selectUtility(.plan)
                if utility == .plan && store.session == before && sound.hasPlaybackRequest == playback && sound.sleepTimer.deadline == sleepDeadline {
                    Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke")
                        .notice("plan utility opened without changing timer or audio")
                }
            }
            #endif
            store.refreshLiveActivity()
            Task { await store.refreshNotificationSettings() }
            consumeShortcut()
        }
        .onChange(of: workspaceKey) { _, _ in utility=nil }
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

    /// Keeps the brand, workspace selection and existing fullscreen/settings
    /// actions in one toolbar, with a second row only when width requires it.
    private var windowlineToolbar:some View {
        ViewThatFits(in:.horizontal) {
            HStack(spacing:8) {
                windowlineBrand
                Spacer(minLength:0)
                windowlineWorkspaceSwitch
                Spacer(minLength:0)
                windowlineToolbarActions
            }
            VStack(spacing:7) {
                HStack {
                    windowlineBrand
                    Spacer()
                    windowlineToolbarActions
                }
                windowlineWorkspaceSwitch.frame(maxWidth:.infinity)
            }
        }
    }

    private var windowlineBrand:some View {
        HStack(spacing:6) {
            Image(systemName:"leaf.fill").font(.subheadline).foregroundStyle(scene.accent)
            Text("静屿").font(.headline.weight(.semibold)).fixedSize()
        }.accessibilityElement(children:.combine)
    }

    private var windowlineWorkspaceSwitch:some View {
        WindowlineModeSwitch(mode:workspaceBinding,accent:scene.accent,elaborate:elaborateMotion,
                             focusRunning:store.session.isRunning,sleepRunning:sound.sleepTimer.isActive)
    }

    private var windowlineToolbarActions:some View {
        GlassEffectContainer(spacing:6) {
            HStack(spacing:4) {
                Button {immersive=true} label: {
                    Image(systemName:"arrow.up.left.and.arrow.down.right").frame(width:44,height:44)
                }.buttonStyle(.glass)
                    .accessibilityLabel(workspace == .sleep ? "进入助眠沉浸模式":"进入专注沉浸模式")
                Button {settings=true} label: {
                    Image(systemName:"slider.horizontal.3").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("计时与通知设置")
            }
        }
    }

    /// The shortcut is consumed on the active view only. No private goal is
    /// passed to Siri and no existing countdown, pause, or audio is replaced.
    private func consumeShortcut() {
        #if DEBUG
        let previewShortcut = ProcessInfo.processInfo.arguments.contains("--preview-quick-shortcut") ||
            ProcessInfo.processInfo.arguments.contains("--preview-protected-shortcut")
        let shortcutLog:Logger? = previewShortcut ? Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke") : nil
        #endif
        guard scenePhase == .active else {
            #if DEBUG
            shortcutLog?.notice("shortcut consumer inactive; request not consumed")
            #endif
            return
        }
        guard let request = shortcutBridge.take() else {
            #if DEBUG
            shortcutLog?.notice("shortcut consumer no pending request")
            #endif
            return
        }
        store.tick()
        guard let decision = request.decision(for: store.session, now: .now) else {
            #if DEBUG
            shortcutLog?.error("shortcut decision expired or invalid")
            #endif
            return
        }
        // Never dismiss an editor or discard unsaved work to fulfill a shortcut.
        if settings || presetLibrary || focusRoutine || creatingTask || editedTask != nil ||
            customDurationPanel || showBilibiliPicker || showVideoImporter {
            shortcutNotice = "请先完成当前编辑，再使用快捷指令。"
            #if DEBUG
            shortcutLog?.error("shortcut blocked by active editor")
            #endif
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
                shortcutLog?.notice("shortcut kept existing journey and audio unchanged")
            } else { shortcutLog?.error("shortcut failed to preserve the existing journey") }
            #endif
        case .startClassic:
            #if DEBUG
            let shortcutStart = Date.now
            #endif
            guard store.startProgram(.classic,intention:"") else {
                #if DEBUG
                shortcutLog?.error("shortcut startProgram rejected")
                #endif
                return
            }
            let deadline = store.session.deadline
            #if DEBUG
            if store.session.mode == .pomodoro && store.session.phase == .focus &&
               store.session.isRunning && store.session.focusMinutes == 25 && store.session.activeRoute == nil &&
               (deadline.map { $0 > .now && abs($0.timeIntervalSince(shortcutStart) - 1500) < 10 } ?? false) &&
               sound.hasPlaybackRequest == beforeAudio && sound.sleepTimer.deadline == beforeSleep {
                shortcutLog?.notice("shortcut started 25 minute focus without changing sound or sleep")
            } else { shortcutLog?.error("shortcut did not install the expected 25 minute deadline or changed audio") }
            #endif
            Task { @MainActor in
                if leaveImmersive { try? await Task.sleep(for:.milliseconds(400)) }
                guard !Task.isCancelled,scenePhase == .active,store.session.deadline == deadline else { return }
                immersive = true
            }
        }
    }

    // The first screen contains one goal, clock and primary action. The dock
    // opens one auxiliary workspace at a time; no competing permanent cards.
    private func stageLayout(wide:Bool)->some View {
        Group {
            if let utility {
                if wide {
                    HStack(alignment:.center,spacing:24) {
                        mainStage(wide:true).frame(maxWidth:.infinity)
                        utilityPanel(utility).frame(width:330)
                    }.frame(maxWidth:1060)
                } else {
                    // A utility temporarily replaces the tall stage; one tap
                    // on its dock item or close returns to the same timer.
                    utilityPanel(utility).frame(maxWidth:480)
                }
            } else {
                mainStage(wide:wide).frame(maxWidth:wide ? 760:500)
            }
        }.frame(maxWidth:.infinity)
    }
    @ViewBuilder private func mainStage(wide:Bool)->some View {
        if workspace == .focus {focusHero(wide:wide)}
        else {
            SleepStudioView(sound:sound,scene:scene,elaborate:elaborateMotion,
                compact:!wide,quiet:quietWindow,onPresets:{presetLibrary=true})
        }
    }
    private var utilityDock:some View {
        let items:[WorkspaceUtility] = workspace == .focus ? [.preparation,.ambience,.plan,.progress]:[.night,.ambience]
        return GlassEffectContainer(spacing:8) {
            HStack(spacing:8) {
                ForEach(items) {item in
                    Button {
                        selectUtility(utility == item ? nil:item)
                    } label: {
                        VStack(spacing:4) {
                            Image(systemName:item.symbol).font(.system(size:18,weight:.medium))
                            Text(item.title).font(.caption.weight(.medium)).lineLimit(1)
                        }
                        .frame(maxWidth:.infinity,minHeight:50)
                        .foregroundStyle(utility == item ? scene.accent:.white)
                    }.buttonStyle(.glass)
                        .accessibilityLabel(item.title)
                        .accessibilityAddTraits(utility == item ? .isSelected:[])
                }
            }
        }
    }
    private func selectUtility(_ item:WorkspaceUtility?) {
        withAnimation(elaborateMotion ? .spring(response:0.30,dampingFraction:0.94):nil) {utility=item}
    }
    private func utilityPanel(_ item:WorkspaceUtility)->some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label(item.title,systemImage:item.symbol).font(.headline)
                Spacer()
                if compact {utilityClock}
                Button {
                    selectUtility(nil)
                } label: {Image(systemName:"xmark").frame(width:44,height:44)}
                    .buttonStyle(.glass).accessibilityLabel("返回计时")
            }
            ScrollView {
                VStack(spacing:12) {
                    switch item {
                    case .preparation: focusPreparation
                    case .ambience: environmentCard
                    case .plan: planRail
                    case .progress:
                        FocusStatsCard(session:store.session,tasks:store.tasks,goal:goalMinutes,accent:scene.accent)
                    case .night:
                        SleepSetupPanel(sound:sound,scene:scene,compact:compact,elaborate:elaborateMotion)
                    }
                }.frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden).frame(height:compact ? 420:460)
        }
        .padding(14)
        .background(.black.opacity(0.48),in:RoundedRectangle(cornerRadius:24))
        .overlay {RoundedRectangle(cornerRadius:24).strokeBorder(.white.opacity(0.15),lineWidth:1).allowsHitTesting(false)}
        .onAppear {
            #if DEBUG
            if item == .plan,ProcessInfo.processInfo.arguments.contains("--preview-utility-plan") {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke").notice("plan utility visibly mounted")
            }
            #endif
        }
    }

    private var utilityClock:some View {
        TimelineView(.periodic(from:.now,by:1)) {time in
            let label = workspace == .focus
                ? WindowlineFocusReadout.label(store.session.displaySeconds(at:time.date))
                : SleepRoutine.label(seconds:sound.sleepTimer.isActive
                    ? sound.sleepTimer.remaining(at:time.date)
                    : sound.sleepCompletedAt != nil ? 0:Double(SleepRoutine.clampedMinutes(sleepMinutes)*60))
            Text(label).font(.subheadline.monospacedDigit().weight(.medium))
                .foregroundStyle(scene.accent).accessibilityLabel("计时器").accessibilityValue(label)
        }
    }

    private func focusHero(wide:Bool) -> some View {
        VStack(spacing:5) {
            if let notice=shortcutNotice {
                HStack {
                    Text(notice).font(.caption).foregroundStyle(scene.accent)
                    Spacer()
                    Button {shortcutNotice=nil} label: {
                        Image(systemName:"xmark").frame(width:44,height:44)
                    }.buttonStyle(.plain).accessibilityLabel("关闭快捷指令提示")
                }
            }
            WindowlineFocusHero(session:store.session,intention:store.focusIntention,
                                taskTitle:store.selectedTask?.title,accent:scene.accent,wide:wide,
                                quiet:quietWindow,elaborate:elaborateMotion && !immersive,
                                style:ImmersiveDialStyle(rawValue:focusDialKey) ?? .journey,
                                completion:store.completionMessage,pulseID:store.completionPulseID,
                                pulseAt:store.completionPulseAt,onToggle:{store.toggleTimer()},
                                onReset:{store.resetTimer()},onSkipRest:{store.skipRest()})
        }
    }

    private var focusPreparation:some View {
        WindowlineFocusPreparation(session:store.session,task:store.selectedTask,accent:scene.accent,
                                   elaborate:elaborateMotion,onRoutine:{focusRoutine=true},
                                   onMode:requestMode,onPreset:requestPreset,
                                   onCustom:{customDurationPanel=true},onClearTask:{store.selectTask(nil)})
    }

    private var environmentLane:some View {
        WindowlineFold(title:quietWindow ? "静听音景":"窗景与环境音",
                       summary:sound.isAwaitingResume ? "等待声音恢复":sound.resolvedSource(visual:scene).title,
                       symbol:"headphones",accent:scene.accent,elaborate:elaborateMotion) {
            Button {sound.toggle(scene:scene)} label: {
                Image(systemName:sound.isPlaying ? "speaker.wave.2.fill":"speaker.slash.fill")
                    .frame(width:44,height:44)
            }.buttonStyle(.glass).accessibilityLabel(sound.playbackLabel)
        } details: {
            environmentCard
        }
    }

    private var environmentCard: some View {
        VStack(alignment: .leading, spacing: compact ? 11 : 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quietWindow ? "静听环境":"沉浸环境").font(.headline)
                    Text(sound.isAwaitingResume ? "声音已暂停 · 等待系统恢复" : (sound.distinctLayer(visual:scene).map {sound.resolvedSource(visual:scene).title+" · "+$0.title+" 混合"} ?? (sound.overrideScene == nil ? scene.subtitle : "独立环境音 · "+sound.resolvedSource(visual:scene).title))).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                 if automaticSleepWindow && !sleepQuiet {
                     SleepNightWindowRestoreButton(sound:sound,accent:scene.accent)
                 } else {
                     QuietWindowButton(enabled:quietBinding,accent:scene.accent)
                 }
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
                     Label(automaticSleepWindow ? "夜旅静听 · 无场景渲染":"纯音频 · 无场景渲染",systemImage:"headphones")
                         .font(.caption).foregroundStyle(scene.accent)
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

    private var planRail:some View {
        WindowlineStudyPlanRail(store:store,newTask:$newTask,taskFilter:$taskFilter,
                                accent:scene.accent,elaborate:elaborateMotion) {task,creating in
            creatingTask=creating
            editedTask=task
        }
    }

    private var todayRail:some View {
        TimelineView(.periodic(from:.now,by:store.session.isRunning ? 30:60)) { timeline in
            let minutes=Int(store.session.focusSeconds(on:timeline.date,asOf:timeline.date)/60)
            WindowlineFold(title:"今日专注",summary:"\(minutes) / \(goalMinutes) 分钟",symbol:"chart.bar",
                           accent:scene.accent,elaborate:elaborateMotion) {
                FocusStatsCard(session:store.session,tasks:store.tasks,goal:goalMinutes,accent:scene.accent)
            }
        }
    }

    private var showPlannerInPreview:Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("--preview-planner")
        #else
        return false
        #endif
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
