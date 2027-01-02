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

private struct CustomTimerDurationRequest {
    let id=UUID()
    let context:TimerQuickConfigurationContext
    var mounted=false
}

private enum PendingLocalMovieAction {
    case replace(UUID), remove(String), removeCompanion(LocalMovieSelectionSnapshot)
    var title: String {
        switch self {
        case .replace: "替换应用内的视频副本？"
        case .remove: "移除应用内的视频副本？"
        case .removeCompanion: "解除双画幅搭配？"
        }
    }
    var actionTitle: String {
        switch self {
        case .replace: "选择新视频并替换旧副本"
        case .remove: "移除应用副本"
        case .removeCompanion: "移除补充副本"
        }
    }
    var message: String {
        switch self {
        case .replace: "新影片完整导入并选中后，才会移除旧的静屿应用副本。若取消或导入失败，仍保留旧副本。不会修改原视频文件。"
        case .remove: "仅移除静屿保存的已导入副本，不修改原视频文件；若当前使用本地视频，将回到之前的离线背景设置。环境音和计时保持不变。"
        case .removeCompanion: "只解除搭配并移除明确保存的补充应用副本；主片保留，横竖屏继续使用主片。关联无效时只解除，不删除不明文件。原文件不受影响。"
        }
    }
}

#if DEBUG
/// Test-only evidence; never used to drive or restore production navigation.
private struct HomewardSmokeSnapshot:Equatable {
    let focus:FocusSession
    let arrival:FocusArrivalSnapshot?
    let sleep:SleepTimerState
    let sleepRevision:UInt64
    let playbackIntent:AmbientPlaybackControlIntent
    let requested:Bool
    let playing:Bool
    let sceneKey:String
    let independentSource:AmbientScene?
    let layer:AmbientScene?
    let volume:Double
    let blend:Double
    let fade:Int
    let nightLead:Int
    let sleepQuiet:Bool
    let focusQuiet:Bool
}
#endif

struct Dashboard: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    let presets:ScenePresetStore
    @AppStorage("rain.useVideo") private var useRainVideo = false
    @AppStorage("rain.videoFilename") private var rainVideoFilename = ""
    @AppStorage(LocalMoviePairSelection.defaultsKey) private var moviePairRaw=""
    @AppStorage("rain.localMoviePresentation") private var localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
    @AppStorage("rain.useBilibili") private var useBilibili = false
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion = true
    @AppStorage("appearance.economyRendering") private var economyMotion = false
    @AppStorage("appearance.immersiveDial") private var focusDialKey=ImmersiveDialStyle.journey.rawValue
    @State private var lowPowerMotion = ProcessInfo.processInfo.isLowPowerModeEnabled
    @AppStorage("rain.bilibiliURL") private var bilibiliURL = ""
    @State private var showBilibiliPicker = false
    @State private var bilibiliPickerIntent:BilibiliPickerIntent?
    @State private var showVideoImporter = false
    @State private var movieFiles = RainVideoFileCoordinator.shared
    @State private var localMovieImportIntent: LocalMovieImportIntent?
    // Hold the presenting token until the real system callback. An invalidated
    // picker may still finish, but a new request cannot inherit its callback.
    @State private var localMoviePickerID:UUID?
    @State private var localMovieImportTask:Task<Void,Never>?
    @State private var pendingLocalMovieAction: PendingLocalMovieAction?
    private var importingVideo: Bool { movieFiles.isBusy }
    @State private var videoImportError: String?
    @AppStorage("focus.dailyGoalMinutes") private var goalMinutes = 120
    @AppStorage("scene.v1") private var sceneKey = AmbientScene.rain.rawValue
    @AppStorage("workspace.mode") private var workspaceKey=FocusWorkspaceMode.focus.rawValue
    @AppStorage("focus.quietWindow") private var focusQuiet=false
    @AppStorage("sleep.quietWindow") private var sleepQuiet=false
    @AppStorage("focus.stillScene") private var focusStill=false
    @AppStorage("sleep.stillScene") private var sleepStill=false
    private var stillScene:Bool { workspace == .focus ? focusStill:sleepStill }
    private var stillBinding:Binding<Bool> {
        Binding(get:{stillScene},set:{value in
            if workspace == .focus {focusStill=value} else {sleepStill=value}
        })
    }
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
    @State private var previewFlags=WorkspacePreviewFlags()
    #endif
    @State private var customDurationRequest:CustomTimerDurationRequest?
    @State private var pendingCustomConfiguration:TimerQuickConfigurationIntent?
    @State private var pendingTimerConfiguration:TimerQuickConfigurationIntent?
    @State private var quickTimerRejected=false
    @State private var immersive = false
    // The original modal request belongs to the stable home surface rather
    // than a hero moved between the vertical and side-dock layouts.
    @State private var continuationRequest:FocusSession?
    @State private var remainingRouteRequest:RouteRemainingRequest?
    @State private var dayTraceRequest:FocusDayTraceRequest?
    #if DEBUG && targetEnvironment(simulator)
    @State private var dayTraceSmokeStarted=false
    @State private var completedRouteSmokeStarted=false
    @State private var moviePairSmokeStarted=false
    #endif
    // This is only a pending user navigation choice, not an audio or timer state.
    @State private var pendingHomeward:FocusArrivalSnapshot?
    @State private var pendingArrivalRest:ArrivalRestPreparation?
    @State private var arrivalRestPreparation:ArrivalRestPreparation?
    @State private var pendingPausedStudyRest:PausedStudyRestPreparation?
    @State private var pausedStudyRestPreparation:PausedStudyRestPreparation?
    @State private var pausedStudyRestGeneration=UUID()
    @State private var pendingDestination:FocusDestinationNavigationIntent?
    // Only a short-lived system-surface navigation choice; no business state.
    @State private var pendingLiveActivityReturn:FocusShortcutRequest?
    private var hasPendingCoverNavigation:Bool {
        pendingHomeward != nil || pendingDestination != nil || pendingLiveActivityReturn != nil || pendingPausedStudyRest != nil
    }
    #if DEBUG
    @State private var homewardSmokeBaseline:HomewardSmokeSnapshot?
    #if targetEnvironment(simulator)
    @State private var homewardCaptureInProgress=false
    @State private var destinationPreviewIntent:FocusDestinationNavigationIntent?
    #endif
    #endif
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

    // Typed view boundaries keep this same modifier order without asking
    // the DEBUG compiler to infer one enormous nested generic expression.
    private var dashboardSurface:some View {
        GeometryReader { geometry in
            let wide = geometry.size.width >= 760
            let shortWide=WindowlineLayoutPolicy.usesSideDock(width:Double(geometry.size.width),height:Double(geometry.size.height))
            WindowlineWorkspaceShell(wide:wide,shortWide:shortWide,hasSidePanel:shortWide && utility != nil) {
                if !immersive {
                    if workspace == .focus {FocusJourneyBackdrop(scene:scene,quiet:quietWindow,still:stillScene)}
                    else {SleepBedroomBackdrop(scene:scene,animate:sound.sleepCompletedAt == nil,quiet:quietWindow,still:stillScene)}
                    if !quietWindow {
                        WindowlineSceneScrim(sleeping:workspace == .sleep)
                        if workspace == .sleep {SleepDimmingLayer(sound:sound)}
                    }
                } else {Color.black.ignoresSafeArea()}
            } toolbar: {
                windowlineToolbar
            } content: {
                stageLayout(wide:wide,shortWide:shortWide)
                    .environment(\.workspaceReadoutVisible,!immersive)
            } dock: {
                if !immersive {utilityDock}
            } player: {
                if !immersive {
                    NowPlayingBar(quiet:quietWindow)
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if DayTraceNativeSmoke.requested || ProcessInfo.processInfo.arguments.contains("--mixer-audition-token") {
                                LocalMovieRenderMount {id,mounted in DayTraceNativeSmoke.shared.musicOwner(id:id,mounted:mounted)}
                            }
                            if StudyDeskPerspectiveNativeSmoke.requested {
                                NativeControlMountProbe {id,view in
                                    StudyDeskPerspectiveNativeSmoke.shared.observe(.music,id:id,view:view,action:{false})
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
            } sidePanel: { height in
                if shortWide,let utility {
                    utilityPanel(utility,availableHeight:height)
                        .environment(\.workspaceReadoutVisible,!immersive)
                }
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .background {
            if ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),!immersive {
                NativeControlMountProbe(minimum:1) {id,view in
                    SoundscapeDashboardSceneSmoke.shared.observe(id:id,view:view,sceneKey:sceneKey,workspaceKey:workspaceKey)
                }.allowsHitTesting(false).accessibilityHidden(true)
            }
        }
        #endif
    }

    private var dashboardLifecycle:some View {
        dashboardSurface
        .onAppear {
            #if DEBUG
            WorkspacePreviewDriver(store:store,sound:sound,presets:presets,shortcutBridge:shortcutBridge,
                flags:$previewFlags,workspaceKey:$workspaceKey,immersive:$immersive,sceneKey:$sceneKey,
                sleepQuiet:$sleepQuiet,focusQuiet:$focusQuiet,focusStill:$focusStill,focusDialKey:$focusDialKey,
                focusRoutine:$focusRoutine,presetLibrary:$presetLibrary,
                customDurationPanel:Binding(get:{customDurationPanel},set:{visible in
                    if visible {requestCustomDuration(TimerQuickConfigurationContext(session:store.session,arrival:store.arrivalSnapshot))}
                    else {invalidateQuickTimerEditors()}
                }),
                useRainVideo:$useRainVideo,useBilibili:$useBilibili,rainVideoFilename:$rainVideoFilename,
                localMoviePresentationKey:$localMoviePresentationKey,
                openPlanner:{utility = .plan},openAmbience:{selectUtility(.ambience)},openNight:{selectUtility(.night)},
                closeAmbience:{if utility == .ambience {selectUtility(nil)}},
                selectPlanner:{selectUtility(.plan)},plannerIsOpen:{utility == .plan})
                .run()
            #endif
            store.refreshLiveActivity()
            Task { await store.refreshNotificationSettings() }
            consumeShortcut()
            // A returning dashboard is another genuine lifecycle signal,
            // but UIKit must prove that its presenter has no cover.
            if hasPendingCoverNavigation,!immersive {observeWorkspaceCoverDeparture()}
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {await verifyActualDayTrace()}
        .task {await verifyActualCompletedRoute()}
        .task {await verifyActualLocalMoviePair()}
        #endif
        .onDisappear {
            // A disappearing owner must not finish a prepared import in a
            // discarded window. A currently presenting native Files picker
            // can itself cover the Dashboard; its reserved callback and real
            // scene background/state checks handle that separately.
            if localMoviePickerID==nil {cancelLocalMovieImport()}
            arrivalRestPreparation=nil
            cancelPausedStudyRestNavigation()
        }
        .onChange(of: workspaceKey) { _, _ in
            sound.invalidateMixerAudition(relinquish:true)
            utility=nil
            if workspace != .focus {continuationRequest=nil;remainingRouteRequest=nil;dayTraceRequest=nil;invalidateQuickTimerEditors()}
            if workspace != .focus,pendingHomeward != nil {cancelPendingHomeward()}
            if workspace != .focus {pendingDestination=nil}
            if workspace != .sleep,pendingLiveActivityReturn != nil {pendingLiveActivityReturn=nil}
            if workspace != .sleep {arrivalRestPreparation=nil;pausedStudyRestPreparation=nil}
            if workspace != .focus {pendingPausedStudyRest=nil}
            pausedStudyRestGeneration=UUID()
        }
        // A shared scene/media choice can change and then return to the same
        // value while a resolver waits. Invalidate that actual editor once;
        // never revive it merely because the final snapshot looks identical.
        .onChange(of:bilibiliSelectionSnapshot) {_,value in
            if showBilibiliPicker,bilibiliPickerIntent?.snapshot != value {bilibiliPickerIntent?.invalidate()}
            reconcileLocalMovieImport()
        }
        .onChange(of:localMoviePresentationKey) {_,_ in reconcileLocalMovieImport()}
        .onChange(of:moviePairRaw) {_,_ in reconcileLocalMovieImport()}
        .onChange(of:dynamicRainPicker) {_,visible in
            if showBilibiliPicker,!visible {bilibiliPickerIntent?.invalidate()}
        }
        .onChange(of:dynamicRainPicker) {_,_ in reconcileLocalMovieImport()}
        .onChange(of:movieFiles.currentImportIntentID) {_,_ in reconcileLocalMovieImport()}
        .onReceive(NotificationCenter.default.publisher(for:UserDefaults.didChangeNotification)) { _ in
            // Read shared defaults, not the rendering closure's old values.
            // Unrelated timer or audio preference changes are not a conflict.
            reconcileLocalMovieImport()
            reconcileArrivalRestPreparation()
            reconcilePausedStudyRestPreparation()
            sound.reconcileStereoBalance()
        }
    }

    private var dashboardObservers:some View {
        dashboardLifecycle
        .onChange(of:sound.arrivalRestAudioSnapshot(visual:scene)) {_,_ in reconcileArrivalRestPreparation()}
        .onChange(of:sleepMinutes) {_,_ in reconcileArrivalRestPreparation();pausedStudyRestGeneration=UUID();reconcilePausedStudyRestPreparation()}
        .onChange(of:observedPausedRestAudio) {_,_ in
            pausedStudyRestGeneration=UUID()
            reconcilePausedStudyRestPreparation()
        }
        .onChange(of:store.focusIntention) {_,_ in
            pausedStudyRestGeneration=UUID()
            reconcilePausedStudyRestPreparation()
        }
        .onChange(of:store.selectedTask) {_,_ in
            pausedStudyRestGeneration=UUID()
            reconcilePausedStudyRestPreparation()
        }
        .onChange(of:utility) {_,item in
            if item != nil {arrivalRestPreparation=nil;cancelPausedStudyRestNavigation()}
            if item != .progress {dayTraceRequest=nil}
        }
        .onChange(of:presetLibrary) {_,shown in
            if shown {arrivalRestPreparation=nil;cancelPausedStudyRestNavigation()}
        }
        .onChange(of:immersive) {_,covered in
            if covered {
                continuationRequest=nil;remainingRouteRequest=nil;dayTraceRequest=nil;invalidateQuickTimerEditors();pendingDestination=nil
                arrivalRestPreparation=nil
                cancelPausedStudyRestNavigation()
                if pendingArrivalRest != nil {cancelPendingHomeward(reason:"another cover")}
            }
        }
        .onChange(of:workspaceKey) {_,_ in sound.reconcileStereoBalance()}
        .onChange(of:sceneKey) {_,_ in sound.reconcileStereoBalance()}
        .onChange(of:quietWindow) {_,quiet in
            if quiet {remainingRouteRequest=nil;dayTraceRequest=nil}
            sound.reconcileStereoBalance()
        }
        .onChange(of:store.arrivalSnapshot) {_,receipt in
            if let pending=pendingDestination,!pending.matches(current:store.session,arrival:receipt) {pendingDestination=nil}
            pausedStudyRestGeneration=UUID()
            reconcilePausedStudyRestPreparation()
            reconcileArrivalRestPreparation()
        }
        .onChange(of:store.session) {_,current in
            pausedStudyRestGeneration=UUID()
            reconcilePausedStudyRestPreparation()
            reconcileArrivalRestPreparation()
            if let pending=pendingDestination,!pending.matches(current:current,arrival:store.arrivalSnapshot) {pendingDestination=nil}
            if let pending=pendingTimerConfiguration,
               !pending.context.matches(current:current,arrival:store.arrivalSnapshot) {
                pendingTimerConfiguration=nil;quickTimerRejected=true
            }
        }
        .onChange(of: shortcutBridge.pending?.id) { _, _ in consumeShortcut() }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPowerMotion = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onChange(of:destinationEditorOpen) {_,opened in
            if opened {cancelPausedStudyRestNavigation()}
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active,pausedStudyRestPreparation != nil {cancelPausedStudyRestNavigation()}
            if phase == .background || UIApplication.shared.applicationState == .background {
                cancelLocalMovieImport()
                invalidateQuickTimerEditors()
                remainingRouteRequest=nil
                dayTraceRequest=nil
                arrivalRestPreparation=nil
                cancelPausedStudyRestNavigation()
                pendingDestination=nil
            }
            if phase == .active {
                store.tick(); sound.refresh(); store.refreshLiveActivity()
                Task { await store.refreshNotificationSettings() }
                consumeShortcut()
            } else if hasPendingCoverNavigation {
                // Do not treat transient presentation-driven inactivity as
                // leaving the app. Backgrounding always cancels the intent.
                if phase == .background || UIApplication.shared.applicationState == .background {
                    cancelPendingHomeward(reason:"backgrounded")
                    pendingDestination=nil
                    pendingLiveActivityReturn=nil
                }
            }
        }
    }

    var body:some View {
        dashboardObservers
        .fileImporter(isPresented:$showVideoImporter,allowedContentTypes:[.movie],allowsMultipleSelection:false,
                      onCompletion:{result in completeLocalMoviePicker(result,pickerID:localMoviePickerID)},
                      onCancellation:{completeLocalMovieCancellation(pickerID:localMoviePickerID)})
        .confirmationDialog(pendingLocalMovieAction?.title ?? "视频副本", isPresented:
            Binding(get: { pendingLocalMovieAction != nil }, set: { if !$0 { pendingLocalMovieAction = nil } }),
            titleVisibility: .visible, presenting: pendingLocalMovieAction) { action in
            Button(action.actionTitle, role: .destructive) {
                pendingLocalMovieAction = nil
                confirmLocalMovieAction(action)
            }
            Button("取消", role: .cancel) {
                if case .replace(let id)=action {cancelLocalMovieImport(expectedID:id)}
                pendingLocalMovieAction = nil
            }
        } message: { action in Text(action.message) }
        .alert("视频背景", isPresented: Binding(get: { videoImportError != nil }, set: { if !$0 { videoImportError = nil } })) {
            Button("好", role: .cancel) { videoImportError = nil }
        } message: { Text(videoImportError ?? "") }
        .sheet(item:$dayTraceRequest) {request in
            FocusDayTraceSheet(request:request,accent:scene.accent).presentationDetents([.large])
        }
        .sheet(item:$remainingRouteRequest) {request in
            RouteRemainingSheet(request:request,accent:scene.accent,current:{store.session})
                .presentationDetents([.large])
        }
        .sheet(isPresented:$presetLibrary) {ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:workspace)}
        .sheet(isPresented:Binding(get:{continuationRequest != nil},set:{if !$0 {continuationRequest=nil}})) {
            if let request=continuationRequest {
                FocusContinuationEditor(request:request,onSave:{store.updateContinuationCue($0,ifUnchanged:$1)})
                    .presentationDetents([.medium,.large])
            }
        }
        .sheet(isPresented:$focusRoutine,onDismiss:{
            #if DEBUG && targetEnvironment(simulator)
            verifyDestinationDraftDismissed()
            #endif
            if enterFocusAfterRoutine {enterFocusAfterRoutine=false;immersive=true}
        }) {
            FocusRoutineSheet(store:store,sound:sound,scene:scene,elaborate:elaborateMotion,
                              onStarted:{enterFocusAfterRoutine=$0})
        }
        .fullScreenCover(isPresented:$immersive,onDismiss:{
            homewardTrace("SwiftUI cover onDismiss received")
            finishPendingCoverNavigation(confirmed:true)
        }) {
            dashboardImmersivePresentation
        }
        .sheet(isPresented:$showBilibiliPicker,onDismiss:{
            if !showBilibiliPicker {bilibiliPickerIntent=nil}
        }) {
            if let intent=bilibiliPickerIntent {
                BilibiliVideoPicker(existing:intent.snapshot.reference,ownerAuthorized:canApplyBilibiliPicker(intent)) { reference in
                    applyBilibiliPicker(reference,intent:intent)
                }.presentationDetents([.large])
            }
        }
        .sheet(isPresented: $settings) { TimerSettings(store: store).presentationDetents([.medium, .large]) }
        .sheet(isPresented:$customDurationPanel,onDismiss:finishCustomDuration) {
            if let request=customDurationRequest,let range=request.context.durationRange {
                TimerDurationEditor(minutes:request.context.displayedMinutes,range:range) {minutes in
                    guard customDurationPanel,customDurationRequest?.id==request.id,
                          workspace == .focus,!immersive,scenePhase != .background else {return}
                    // The minutes belong to this exact displayed mode and
                    // phase, never to the state observed during dismissal.
                    pendingCustomConfiguration=TimerQuickConfigurationIntent(context:request.context,change:.duration(minutes))
                }
                .onAppear {
                    if customDurationRequest?.id==request.id {customDurationRequest?.mounted=true}
                }
                .presentationDetents([.medium])
            }
        }
        .confirmationDialog("更改计时设置？",isPresented:Binding(get:{pendingTimerConfiguration != nil},
            set:{if !$0 {pendingTimerConfiguration=nil}}),titleVisibility:.visible,
            presenting:pendingTimerConfiguration) {intent in
            Button("更改并重置",role:.destructive) {
                applyTimerConfiguration(intent,confirmed:true)
                pendingTimerConfiguration=nil
            }
            Button("取消",role:.cancel) {pendingTimerConfiguration=nil}
        } message:{intent in
            if intent.context.session.finishedCountdown || intent.context.arrival != nil {
                Text("当前阶段已自然结束。更改会重置当前显示，已记录的真实专注时间保留。")
            } else {
                Text(FocusResetIntent(session:intent.context.session).message)
            }
        }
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

    @ViewBuilder private var dashboardImmersivePresentation:some View {
        if workspace == .sleep {
            SleepImmersiveView(sound:sound,presets:presets,coverIsPresented:$immersive,focusSnapshot:{store.session})
                #if DEBUG
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("--preview-live-activity-return"),
                       store.previewLiveActivityReturnBaseline != nil,
                       workspace == .sleep,immersive {
                        store.previewLiveActivitySleepMounted=true
                    }
                }
                #endif
                .onDisappear {
                    if pendingLiveActivityReturn != nil,!immersive {observeWorkspaceCoverDeparture()}
                }
        } else {
            ImmersiveView(store:store,sound:sound,presets:presets,coverIsPresented:$immersive,
                onPrepareSleep:requestHomeward,onPrepareDestination:requestDestination,
                availableArrivalRestChoices:{arrivalRestChoices},onPrepareArrivalRest:requestArrivalRest,
                availablePausedStudyRest:{pausedStudyRestRequest},onPreparePausedStudyRest:requestPausedStudyRest)
                .onDisappear {
                    if (pendingHomeward != nil || pendingDestination != nil || pendingPausedStudyRest != nil),!immersive {
                        homewardTrace("focus cover content disappeared")
                        observeWorkspaceCoverDeparture()
                    }
                }
        }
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
        let reference=Date.now
        return WindowlineModeSwitch(mode:workspaceBinding,accent:scene.accent,elaborate:elaborateMotion,
            focusSignal:WorkspaceActivitySignal.focus(store.session,at:reference),
            sleepSignal:WorkspaceActivitySignal.sleep(sound.sleepTimer,at:reference),
            reference:reference,onOtherActivityMounted:{ item,signal in
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--preview-live-activity-return"),
                   store.previewLiveActivityReturnNavigated,workspace == .focus,!immersive,
                   item == .sleep,signal == WorkspaceActivitySignal.sleep(sound.sleepTimer,at:.now),
                   store.session.isRunning,sound.sleepTimer.isActive {
                    Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke")
                        .notice("inactive sleep workspace actual deadline signal mounted after focus return")
                }
                #endif
            })
    }

    private var windowlineToolbarActions:some View {
        let open:@MainActor ()->Bool = {guard !immersive else {return false};immersive=true;return true}
        return GlassEffectContainer(spacing:6) {
            HStack(spacing:4) {
                Button {_=open()} label: {
                    Image(systemName:"arrow.up.left.and.arrow.down.right").frame(width:44,height:44)
                }.buttonStyle(.glass)
                    .accessibilityLabel(workspace == .sleep ? "进入助眠沉浸模式":"进入专注沉浸模式")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if SleepNightSleeperSmoke.requested,workspace == .sleep,!immersive {
                            NativeControlMountProbe {id,view in
                                SleepNightSleeperSmoke.shared.control(.enter,id:id,view:view,action:open)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                        if StudyDeskPerspectiveNativeSmoke.requested,workspace == .focus,!immersive {
                            NativeControlMountProbe {id,view in
                                StudyDeskPerspectiveNativeSmoke.shared.observe(.enter,id:id,view:view,action:open)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                Button {settings=true} label: {
                    Image(systemName:"slider.horizontal.3").frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel("计时与通知设置")
            }
        }
    }

    private var homewardEditorOpen:Bool {
        settings || presetLibrary || focusRoutine || editedTask != nil || remainingRouteRequest != nil || dayTraceRequest != nil ||
        customDurationPanel || showBilibiliPicker || showVideoImporter || pendingLocalMovieAction != nil || pendingTimerConfiguration != nil
    }
    private func homewardTrace(_ message:String) {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-homeward") {
            Logger(subsystem:"com.focushaven.study",category:"HomewardSmoke").notice("\(message,privacy:.public)")
        }
        #endif
    }
    private func cancelPendingHomeward(reason:String = "newer intent") {
        if pendingHomeward != nil {homewardTrace("homeward cancelled: "+reason)}
        pendingHomeward=nil
        pendingArrivalRest=nil
        #if DEBUG
        homewardSmokeBaseline=nil
        #endif
    }

    /// The visible completion action requests navigation only. All time
    /// and sound remain owned by their original stores.
    private func requestHomeward(_ receipt:FocusArrivalSnapshot) {
        guard !homewardEditorOpen,pendingDestination==nil else {return}
        let decision=FocusHomewardNavigation.decision(requested:receipt,current:store.arrivalSnapshot,
                       session:store.session,workspace:workspace,coverPresented:immersive,
                       foreground:scenePhase == .active,awaitingDismissal:pendingHomeward != nil)
        guard decision != .unavailable else {return}
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-homeward") {
            let log=Logger(subsystem:"com.focushaven.study",category:"HomewardSmoke")
            guard decision == .dismissFocusCover,sound.sleepTimer.isActive,
                  sound.sleepTimer.deadline != nil,sound.isPlaying,sound.hasPlaybackRequest else {
                log.error("homeward active sleep and terminal cover preconditions failed");return
            }
            homewardSmokeBaseline=homewardSmokeState()
            log.notice("homeward requested by real terminal receipt; waiting for cover dismissal")
            #if targetEnvironment(simulator)
            guard let bridge=PureControlsCaptureBridge(argument:"--homeward-token",directoryPrefix:"homeward-"),
                  bridge.received("homeward-action-mounted"),bridge.publish("homeward-requested") else {return}
            #endif
        }
        #endif
        switch decision {
        case .unavailable: return
        case .dismissFocusCover:
            pendingHomeward=receipt
            immersive=false
            homewardTrace("homeward dismissal binding written")
            #if DEBUG && targetEnvironment(simulator)
            if let bridge=PureControlsCaptureBridge(argument:"--homeward-token",directoryPrefix:"homeward-") {
                _=bridge.publish("homeward-binding-written")
            }
            #endif
        case .showSleepWorkspace:
            showSleepPreparation()
        }
    }

    /// Only explicit local steady sound and the original terminal receipt
    /// may prepare a one-time rest. The saved default is never assigned.
    // A retained view must not navigate a different foreground window. The
    // narrow one-time shortcut is offered only with one real active presenter.
    private var arrivalRestPresenter:UIViewController? {
        let roots=UIApplication.shared.connectedScenes.compactMap{$0 as? UIWindowScene}
            .filter{$0.activationState == .foregroundActive}
            .compactMap{$0.windows.first(where:{$0.isKeyWindow})?.rootViewController}
            .filter{$0.viewIfLoaded?.window != nil}
        return roots.count==1 ? roots.first:nil
    }
    private func actualArrivalRestWorkspace(_ expected:FocusWorkspaceMode)->Bool {
        (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus)==expected
    }
    private var arrivalRestChoices:[ArrivalRestRequest] {
        guard workspace == .focus,actualArrivalRestWorkspace(.focus),arrivalRestPresenter != nil,
              let arrival=store.arrivalSnapshot,
              let audio=sound.arrivalRestAudioSnapshot(visual:scene) else {return []}
        return FocusArrivalRestIntent.choices.compactMap {minutes in
            FocusArrivalRestIntent(receipt:arrival,session:store.session,minutes:minutes,sceneKey:scene.rawValue,
                defaultMinutes:sleepMinutes,timer:sound.sleepTimer,revision:sound.sleepScheduleRevision,
                playback:sound.playbackControlIntent,builtIn:!useRainVideo && !useBilibili)
                .map {ArrivalRestRequest(intent:$0,audio:audio)}
        }
    }

    private func arrivalRestMatches(_ request:ArrivalRestRequest)->Bool {
        let defaults=UserDefaults.standard
        let actualDefault=defaults.object(forKey:"sleep.durationMinutes") as? Int ?? 30
        return actualDefault==sleepMinutes && sound.arrivalRestAudioSnapshot(visual:scene)==request.audio &&
            request.intent.matches(current:store.session,arrival:store.arrivalSnapshot,sceneKey:scene.rawValue,
                defaultMinutes:actualDefault,timer:sound.sleepTimer,revision:sound.sleepScheduleRevision,
                playback:sound.playbackControlIntent,builtIn:!useRainVideo && !useBilibili)
    }
    private func reconcileArrivalRestPreparation() {
        if let pending=pendingArrivalRest,
           (!arrivalRestMatches(pending.request) || !actualArrivalRestWorkspace(.focus)) {
            cancelPendingHomeward(reason:"rest preparation changed")
        }
        if let prepared=arrivalRestPreparation,!arrivalRestMatches(prepared.request) {arrivalRestPreparation=nil}
    }

    private func requestArrivalRest(_ request:ArrivalRestRequest) {
        guard !hasPendingCoverNavigation,!destinationEditorOpen,workspace == .focus,actualArrivalRestWorkspace(.focus),
              UIApplication.shared.applicationState == .active,arrivalRestMatches(request),
              let root=arrivalRestPresenter else {return}
        let decision=FocusHomewardNavigation.decision(requested:request.intent.receipt,current:store.arrivalSnapshot,
            session:store.session,workspace:workspace,coverPresented:immersive,
            foreground:true,awaitingDismissal:false)
        let preparation=ArrivalRestPreparation(request:request)
        switch decision {
        case .unavailable:return
        case .dismissFocusCover:
            guard root.presentedViewController?.viewIfLoaded?.window != nil else {return}
            pendingArrivalRest=preparation
            pendingHomeward=request.intent.receipt
            immersive=false
        case .showSleepWorkspace:
            guard root.presentedViewController==nil else {return}
            arrivalRestPreparation=preparation
            showSleepPreparation()
        }
    }

    private var visibleArrivalRest:ArrivalRestPreparation? {
        guard workspace == .sleep,actualArrivalRestWorkspace(.sleep),!immersive,utility==nil,!presetLibrary,
              let prepared=arrivalRestPreparation,arrivalRestMatches(prepared.request) else {return nil}
        return prepared
    }
    private func cancelArrivalRest(_ prepared:ArrivalRestPreparation) {
        guard arrivalRestPreparation==prepared else {return}
        arrivalRestPreparation=nil
    }
    private func startArrivalRest(_ prepared:ArrivalRestPreparation) {
        guard visibleArrivalRest==prepared,UIApplication.shared.applicationState == .active,
              !destinationEditorOpen,let root=arrivalRestPresenter,root.presentedViewController==nil,
              let draft=prepared.request.intent.startDraft(at:.now) else {return}
        // The ordinary explicit Start alone can install the original timer
        // or request sound; the one-time preparation has no such authority.
        arrivalRestPreparation=nil
        _=sound.startSleepTimer(relative:draft,scene:scene)
    }

    // Unlike Homeward, this separate command requires an actual paused
    // interval and no arrival. The exact audio/default/goal/task/control
    // snapshot is checked before dismissal, after dismissal and at Start.
    private var observedPausedRestAudio:AmbientSound.ArrivalRestAudioSnapshot? {
        // Do not query the output route from unrelated running, ready or
        // terminal readouts. Only observe an eligible paused context.
        let focus=store.session
        guard pendingPausedStudyRest != nil || pausedStudyRestPreparation != nil ||
            (workspace == .focus && immersive && focus.mode == .countdown && !focus.isRunning &&
             !focus.finishedCountdown && focus.activeRoute==nil && focus.elapsed>0) else {return nil}
        return sound.pausedStudyRestAudioSnapshot(visual:scene)
    }
    private var pausedStudyRestRequest:PausedStudyRestRequest? {
        guard workspace == .focus,actualArrivalRestWorkspace(.focus),immersive,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
              !hasPendingCoverNavigation,!destinationEditorOpen,
              let intent=PausedStudyRestIntent(session:store.session,arrival:store.arrivalSnapshot,
                  sceneKey:scene.rawValue,defaultMinutes:sleepMinutes,timer:sound.sleepTimer,
                  revision:sound.sleepScheduleRevision,playback:sound.playbackControlIntent,
                  builtIn:!useRainVideo && !useBilibili),
              let root=arrivalRestPresenter,let cover=root.presentedViewController,
              cover.viewIfLoaded?.window != nil,cover.presentedViewController==nil,
              !cover.isBeingPresented,!cover.isBeingDismissed,cover.transitionCoordinator==nil,
              let audio=sound.pausedStudyRestAudioSnapshot(visual:scene) else {return nil}
        return PausedStudyRestRequest(intent:intent,audio:audio,goal:store.focusIntention,
                                      task:store.selectedTask,generation:pausedStudyRestGeneration)
    }
    private func pausedStudyRestMatches(_ request:PausedStudyRestRequest)->Bool {
        let defaults=UserDefaults.standard
        let actualDefault=defaults.object(forKey:"sleep.durationMinutes") as? Int ?? 30
        return actualDefault==sleepMinutes && sound.pausedStudyRestAudioSnapshot(visual:scene)==request.audio &&
            request.goal==store.focusIntention && request.task==store.selectedTask &&
            request.intent.matches(current:store.session,arrival:store.arrivalSnapshot,sceneKey:scene.rawValue,
                defaultMinutes:actualDefault,timer:sound.sleepTimer,revision:sound.sleepScheduleRevision,
                playback:sound.playbackControlIntent,builtIn:!useRainVideo && !useBilibili)
    }
    private func cancelPausedStudyRestNavigation() {
        pausedStudyRestGeneration=UUID()
        pendingPausedStudyRest=nil;pausedStudyRestPreparation=nil
    }
    private func reconcilePausedStudyRestPreparation() {
        if let pending=pendingPausedStudyRest,
           (!pausedStudyRestMatches(pending.request) || !actualArrivalRestWorkspace(.focus)) {
            cancelPausedStudyRestNavigation()
        }
        if let prepared=pausedStudyRestPreparation,!pausedStudyRestMatches(prepared.request) {
            cancelPausedStudyRestNavigation()
        }
    }
    @discardableResult private func requestPausedStudyRest(_ request:PausedStudyRestRequest,coverID:ObjectIdentifier)->Bool {
        guard pausedStudyRestRequest==request,request.generation==pausedStudyRestGeneration,
              pausedStudyRestMatches(request),UIApplication.shared.applicationState == .active,
              let root=arrivalRestPresenter,let cover=root.presentedViewController,
              ObjectIdentifier(cover)==coverID,cover.viewIfLoaded?.window===root.viewIfLoaded?.window,
              cover.presentedViewController==nil,!cover.isBeingDismissed,!cover.isBeingPresented else {return false}
        pausedStudyRestGeneration=UUID()
        pendingPausedStudyRest=PausedStudyRestPreparation(request:request,root:ObjectIdentifier(root))
        immersive=false
        return true
    }
    private func finishPausedStudyRestAfterDismiss(confirmed:Bool) {
        guard let prepared=pendingPausedStudyRest,confirmed,!immersive else {return}
        guard workspace == .focus,actualArrivalRestWorkspace(.focus),!destinationEditorOpen,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
              UIApplication.shared.applicationState == .active,pausedStudyRestMatches(prepared.request),
              let root=arrivalRestPresenter,ObjectIdentifier(root)==prepared.root else {
            cancelPausedStudyRestNavigation();return
        }
        if let covered=root.presentedViewController {
            if covered.transitionCoordinator != nil || root.transitionCoordinator != nil {observeWorkspaceCoverDeparture()}
            else {cancelPausedStudyRestNavigation()}
            return
        }
        pendingPausedStudyRest=nil
        pausedStudyRestPreparation=prepared
        showSleepPreparation()
    }
    private var visiblePausedStudyRest:PausedStudyRestPreparation? {
        guard workspace == .sleep,actualArrivalRestWorkspace(.sleep),!immersive,utility==nil,!presetLibrary,
              !destinationEditorOpen,UIApplication.shared.applicationState == .active,
              let prepared=pausedStudyRestPreparation,pausedStudyRestMatches(prepared.request),
              let root=arrivalRestPresenter,ObjectIdentifier(root)==prepared.root,
              root.presentedViewController==nil else {return nil}
        return prepared
    }
    @discardableResult private func cancelPausedStudyRest(_ prepared:PausedStudyRestPreparation)->Bool {
        guard visiblePausedStudyRest==prepared else {return false}
        cancelPausedStudyRestNavigation()
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        return true
    }
    @discardableResult private func startPausedStudyRest(_ prepared:PausedStudyRestPreparation)->Bool {
        guard visiblePausedStudyRest==prepared,
              let draft=prepared.request.intent.startDraft(at:.now) else {return false}
        cancelPausedStudyRestNavigation()
        return sound.startSleepTimer(relative:draft,scene:scene)
    }

    /// UIKit is consulted only after the cover content disappears or the
    /// dashboard returns; writing the presentation binding alone is not proof.
    private var homewardPresenter:UIViewController? {
        guard let scene=UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene})
            .first(where:{$0.activationState == .foregroundActive}) else {return nil}
        return scene.windows.first(where:{$0.isKeyWindow})?.rootViewController
    }

    private func observeWorkspaceCoverDeparture() {
        guard hasPendingCoverNavigation,!immersive else {return}
        Task { @MainActor in
            await Task.yield()
            guard !Task.isCancelled,hasPendingCoverNavigation,!immersive,
                  UIApplication.shared.applicationState == .active,
                  let root=homewardPresenter else {return}
            if root.presentedViewController == nil {
                homewardTrace("UIKit presenter confirmed no focus cover")
                finishPendingCoverNavigation(confirmed:true)
            } else if let transition=root.presentedViewController?.transitionCoordinator ?? root.transitionCoordinator {
                // Use the real system transition completion, not a fixed delay
                // or a guessed dismissal duration. Cancelled transitions cannot
                // authorize navigation.
                _=transition.animate(alongsideTransition:nil) { context in
                    let cancelled=context.isCancelled
                    Task { @MainActor in
                        await Task.yield()
                        guard !cancelled,!Task.isCancelled,hasPendingCoverNavigation,!immersive,
                              let root=homewardPresenter,root.presentedViewController == nil else {return}
                        homewardTrace("UIKit dismissal transition completed; presenter clear")
                        finishPendingCoverNavigation(confirmed:true)
                    }
                }
            }
        }
    }

    private func finishPendingCoverNavigation(confirmed:Bool) {
        finishHomewardAfterDismiss(confirmed:confirmed)
        finishPausedStudyRestAfterDismiss(confirmed:confirmed)
        finishDestinationAfterDismiss(confirmed:confirmed)
        finishLiveActivityReturnAfterDismiss(confirmed:confirmed)
    }

    /// Both authoritative dismissal signals share one idempotent completion.
    /// Revalidate the original receipt and foreground state before navigating.
    private func finishHomewardAfterDismiss(confirmed:Bool) {
        guard let receipt=pendingHomeward else {return}
        let active=UIApplication.shared.applicationState == .active
        let decision=FocusHomewardNavigation.afterDismissal(requested:receipt,current:store.arrivalSnapshot,
            session:store.session,workspace:workspace,coverPresented:immersive,foreground:active,
            dismissalConfirmed:confirmed,editorOpen:homewardEditorOpen)
        guard decision == .showSleepWorkspace else {
            homewardTrace("homeward dismissal rejected: cover=\(immersive) active=\(active) editor=\(homewardEditorOpen) workspace=\(workspace.rawValue) receiptCurrent=\(store.arrivalSnapshot == receipt)")
            cancelPendingHomeward(reason:"dismissal revalidation");return
        }
        if let preparation=pendingArrivalRest {
            guard actualArrivalRestWorkspace(.focus),arrivalRestMatches(preparation.request),
                  let root=arrivalRestPresenter else {
                cancelPendingHomeward(reason:"rest preparation changed during dismissal");return
            }
            if let covered=root.presentedViewController {
                if covered.transitionCoordinator != nil || root.transitionCoordinator != nil {observeWorkspaceCoverDeparture()}
                else {cancelPendingHomeward(reason:"rest presenter not clear")}
                return
            }
            pendingArrivalRest=nil;pendingHomeward=nil
            arrivalRestPreparation=preparation
            showSleepPreparation()
            return
        }
        pendingHomeward=nil
        #if DEBUG
        if homewardSmokeBaseline != nil {
            Logger(subsystem:"com.focushaven.study",category:"HomewardSmoke").notice("homeward focus cover dismissed before workspace switch")
            #if targetEnvironment(simulator)
            if let bridge=PureControlsCaptureBridge(argument:"--homeward-token",directoryPrefix:"homeward-") {
                _=bridge.publish("homeward-cover-dismissed")
            }
            #endif
        }
        #endif
        showSleepPreparation()
    }

    private var destinationEditorOpen:Bool {
        homewardEditorOpen || creatingTask || continuationRequest != nil
    }

    private func requestDestination(_ intent:FocusDestinationNavigationIntent) {
        guard !hasPendingCoverNavigation,
              intent.permits(current:store.session,arrival:store.arrivalSnapshot,workspace:workspace,
                  foreground:scenePhase == .active,coverPresented:immersive,afterDismissal:false,
                  editorOpen:destinationEditorOpen) else {return}
        pendingDestination=intent
        immersive=false
    }

    private func finishDestinationAfterDismiss(confirmed:Bool) {
        guard let intent=pendingDestination else {return}
        guard confirmed,!immersive else {return}
        guard intent.permits(current:store.session,arrival:store.arrivalSnapshot,workspace:workspace,
                  foreground:UIApplication.shared.applicationState == .active,coverPresented:immersive,
                  afterDismissal:true,editorOpen:destinationEditorOpen),
              let root=homewardPresenter,root.viewIfLoaded?.window != nil else {
            pendingDestination=nil;return
        }
        // Do not start a second presentation while UIKit still owns the
        // focus cover. Existing transition completion is authoritative.
        if let presented=root.presentedViewController {
            if presented.transitionCoordinator != nil || root.transitionCoordinator != nil {
                observeWorkspaceCoverDeparture()
            } else {pendingDestination=nil}
            return
        }
        pendingDestination=nil
        utility=nil
        #if DEBUG && targetEnvironment(simulator)
        if let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-"),
           bridge.received("destination-proceed") {
            destinationPreviewIntent=intent
            _=bridge.publish("destination-cover-cleared")
        }
        #endif
        // The same existing planner; no session, goal, task, audio or
        // receipt mutation before the user's own explicit Start.
        focusRoutine=true
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyDestinationDraftDismissed() {
        guard let intent=destinationPreviewIntent,
              let bridge=PureControlsCaptureBridge(argument:"--completion-task-token",directoryPrefix:"completion-task-") else {return}
        destinationPreviewIntent=nil
        Task { @MainActor in
            guard bridge.received("destination-board-mounted"),
                  await bridge.wait(seconds:25,condition:{
                      guard let root=homewardPresenter,root.viewIfLoaded?.window != nil else {return false}
                      return !focusRoutine && !immersive && workspace == .focus &&
                          root.presentedViewController == nil &&
                          intent.matches(current:store.session,arrival:store.arrivalSnapshot)
                  }),intent.matches(current:store.session,arrival:store.arrivalSnapshot),
                  bridge.publish("destination-complete") else {
                bridge.fail("actual cancelled destination board lost original terminal receipt or real presenter",category:"TaskBoundarySmoke");return
            }
            Logger(subsystem:"com.focushaven.study",category:"TaskBoundarySmoke")
                .notice("actual new destination board cancelled after native cover dismissal with original terminal receipt unchanged")
        }
    }
    #endif

    private func showSleepPreparation() {
        // No session/audio/scene/MusicKit mutations: this is the same ordinary
        // sleep workspace users already reach from the mode switch.
        utility=nil
        workspaceKey=FocusWorkspaceMode.sleep.rawValue
    }

    #if DEBUG
    private func homewardSmokeState()->HomewardSmokeSnapshot {
        .init(focus:store.session,arrival:store.arrivalSnapshot,sleep:sound.sleepTimer,
              sleepRevision:sound.sleepScheduleRevision,playbackIntent:sound.playbackControlIntent,requested:sound.hasPlaybackRequest,
              playing:sound.isPlaying,sceneKey:sceneKey,independentSource:sound.overrideScene,
              layer:sound.layerScene,volume:sound.volume,blend:sound.blendFraction,
              fade:sound.sleepFadeSeconds,nightLead:sound.sleepNightWindowMinutes,
              sleepQuiet:sleepQuiet,focusQuiet:focusQuiet)
    }
    #if targetEnvironment(simulator)
    @MainActor private func verifyArrivalRestAfterHomeward(bridge:PureControlsCaptureBridge) async->Bool {
        let category="HomewardSmoke",probe=ArrivalRestNativeSmoke.shared
        let focus=store.session,arrival=store.arrivalSnapshot,tasks=store.tasks,intention=store.focusIntention
        let originalScene=sceneKey,originalDefault=sleepMinutes
        let defaults=UserDefaults.standard
        let domain=Bundle.main.bundleIdentifier ?? ""
        let savedDefault=defaults.persistentDomain(forName:domain)?["sleep.durationMinutes"] as? Int
        @MainActor func fail(_ reason:String)->Bool {
            let phases=["rest-idle-original","rest-idle-menu-mounted","rest-idle-prepared","rest-idle-cancelled","rest-dual-original","rest-dual-menu-mounted"]
            let received=phases.filter{bridge.received($0)}
            let details=" phases=\(received) "+probe.diagnostics+" workspace=\(workspace.rawValue) cover=\(immersive) pending=\(pendingArrivalRest != nil) prepared=\(arrivalRestPreparation?.minutes ?? -1) visible=\(visibleArrivalRest?.minutes ?? -1) default=\(sleepMinutes) originalDefault=\(originalDefault) focusSame=\(store.session==focus) receiptSame=\(store.arrivalSnapshot==arrival) tasksSame=\(store.tasks==tasks) sceneSame=\(sceneKey==originalScene) requested=\(sound.hasPlaybackRequest) timerActive=\(sound.sleepTimer.isActive)"
            bridge.fail(reason+details,category:category);return false
        }
        @MainActor func focusSame()->Bool {
            store.session==focus && store.arrivalSnapshot==arrival && store.tasks==tasks &&
                store.focusIntention==intention && sceneKey==originalScene && sleepMinutes==originalDefault &&
                (defaults.persistentDomain(forName:domain)?["sleep.durationMinutes"] as? Int)==savedDefault
        }
        @MainActor func presenterClear()->Bool {
            guard let root=homewardPresenter,root.viewIfLoaded?.window != nil else {return false}
            return root.presentedViewController==nil && !immersive
        }
        @MainActor func enterOriginalCover() async->Bool {
            guard presenterClear(),focusSame() else {return false}
            workspaceKey=FocusWorkspaceMode.focus.rawValue
            guard await bridge.wait(seconds:25,condition:{workspace == .focus && presenterClear() && focusSame()}) else {return false}
            immersive=true
            guard let arrival else {return false}
            return await bridge.wait(seconds:40,condition:{
                guard let root=homewardPresenter,let cover=root.presentedViewController else {return false}
                return immersive && workspace == .focus && cover.viewIfLoaded?.window != nil &&
                    cover.presentedViewController==nil && probe.canChoose(receipt:arrival,session:focus) && focusSame()
            })
        }
        @MainActor func ready(_ minutes:Int)->ArrivalRestPreparation? {
            guard workspace == .sleep,presenterClear(),pendingArrivalRest==nil,pendingHomeward==nil,
                  let prepared=visibleArrivalRest,prepared.minutes==minutes,
                  probe.ready(prepared),focusSame() else {return nil}
            return prepared
        }
        guard let arrival,arrival.permitsHomeward(for:focus),
              bridge.received("homeward-complete"),
              await bridge.wait(seconds:100,condition:{bridge.received("rest-proceed")}),
              presenterClear(),focusSame() else {return fail("arrival rest original proof or host continuation missing")}
        // The original active Homeward proof is already complete. This
        // separate fixture explicitly clears it before testing genuine idle.
        sound.stop()
        guard sound.previewSleepControlStopped(),
              let idle=sound.arrivalRestAudioSnapshot(visual:scene),bridge.publish("rest-idle-original"),
              await enterOriginalCover(),bridge.publish("rest-idle-menu-mounted"),
              probe.choose(minutes:5,receipt:arrival,session:focus),
              await bridge.wait(seconds:35,condition:{ready(5) != nil}),
              let first=ready(5),let staleStart=probe.startAction(first),
              sound.arrivalRestAudioSnapshot(visual:scene)==idle,sound.previewSleepControlStopped(),
              bridge.publish("rest-idle-prepared"),probe.cancel(first),
              await bridge.wait(seconds:25,condition:{visibleArrivalRest==nil && probe.defaultRestored(minutes:originalDefault)}),
              presenterClear(),workspace == .sleep,focusSame(),
              sound.arrivalRestAudioSnapshot(visual:scene)==idle,sound.previewSleepControlStopped(),
              bridge.publish("rest-idle-cancelled") else {
            return fail("actual native idle rest selection or cancellation changed focus, default, source or playback")
        }
        // A distinct actual untimed pair is prepared by the ordinary
        // simulator mixer helper, not by the one-time preparation.
        guard sound.prepareMixerPreview(scene:scene) else {return fail("rest dual mixer setup unavailable")}
        sound.volume=0.36;sound.blendFraction=0.35
        sound.toggle(scene:scene)
        guard await bridge.wait(seconds:20,condition:{
            sound.previewSleepControlAudio() != nil && sound.arrivalRestAudioSnapshot(visual:scene) != nil
        }),let audio=sound.previewSleepControlAudio(),
              let originalAudio=sound.arrivalRestAudioSnapshot(visual:scene),
              !sound.sleepTimer.isActive,focusSame(),
              bridge.publish("rest-dual-original"),await enterOriginalCover(),
              bridge.publish("rest-dual-menu-mounted"),
              probe.choose(minutes:10,receipt:arrival,session:focus),
              await bridge.wait(seconds:35,condition:{ready(10) != nil}),
              let prepared=ready(10),let start=probe.startAction(prepared),
              sound.previewSleepControlAudio()==audio,sound.arrivalRestAudioSnapshot(visual:scene)==originalAudio else {
            return fail("actual native rest preparation did not preserve original untimed dual players")
        }
        // A delayed Start from the cancelled five-minute preparation must
        // not consume the new UUID or start/stop either original player.
        staleStart()
        guard ready(10)==prepared,sound.previewSleepControlAudio()==audio,
              sound.arrivalRestAudioSnapshot(visual:scene)==originalAudio,
              bridge.publish("rest-stale-start-rejected"),bridge.publish("rest-ready"),
              await bridge.wait(seconds:120,condition:{bridge.received("rest-captured")}),
              ready(10)==prepared,sound.previewSleepControlAudio()==audio,
              sound.arrivalRestAudioSnapshot(visual:scene)==originalAudio else {
            return fail("actual original short-rest capture, identity or stale Start protection missing")
        }
        let restFinalClock=ContinuousClock()
        let restFinalLimit=restFinalClock.now.advanced(by:.seconds(25))
        let revision=sound.sleepScheduleRevision,lower=Date.now
        start()
        let upper=Date.now
        guard let deadline=sound.sleepTimer.deadline,sound.sleepTimer.duration==600,
              deadline>=lower.addingTimeInterval(600),deadline<=upper.addingTimeInterval(600),
              sound.sleepScheduleRevision==revision &+ 1,sound.previewSleepControlAudio()==audio,
              visibleArrivalRest==nil,focusSame(),presenterClear(),
              await bridge.wait(seconds:25,condition:{probe.controlsAbsent && sound.sleepTimer.deadline==deadline &&
                  sound.previewSleepControlAudio()==audio && focusSame()}),
              bridge.publish("rest-started"),bridge.publish("rest-complete") else {
            return fail("actual explicit primary Start failed exact single cutoff, dual player identity or terminal receipt")
        }
        // The exact original Homeward and arrival-rest receipts are already
        // complete. Host archives both before explicitly requesting this
        // independent new paused-study case within the original remainder.
        await verifyPausedStudyRestAfterArrival(bridge:bridge,clock:restFinalClock,limit:restFinalLimit)
        return true
    }

    @MainActor private func verifyPausedStudyRestAfterArrival(bridge:PureControlsCaptureBridge,
                                                               clock:ContinuousClock,limit:ContinuousClock.Instant) async {
        let probe=PausedStudyRestNativeSmoke.shared,clockProbe=ArrivalRestNativeSmoke.shared
        @MainActor func remaining(_ condition:()->Bool) async->Bool {
            let delta=clock.now.duration(to:limit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{clock.now<limit && condition()})
        }
        @MainActor func reject(_ reason:String) {
            let detail="workspace=\(workspace.rawValue) immersive=\(immersive) pending=\(pendingPausedStudyRest != nil) prepared=\(visiblePausedStudyRest?.minutes ?? -1) running=\(store.session.isRunning) sleep=\(sound.sleepTimer.isActive) remainingSeconds=\(clock.now.duration(to:limit).components.seconds)"
            bridge.diagnostic("paused-rest-rejected",reason+"; "+detail)
            _=bridge.publish("paused-rest-rejected")
        }
        guard await remaining({bridge.received("paused-rest-start")}),
              let root=arrivalRestPresenter,root.presentedViewController==nil,let window=root.viewIfLoaded?.window,
              let audio=sound.previewSleepControlAudio(),let oldDeadline=sound.sleepTimer.deadline,
              sound.cancelSleepTimerKeepingSound(expectedDeadline:oldDeadline,expectedRevision:sound.sleepScheduleRevision),
              sound.previewSleepControlAudio()==audio,
              let originalAudio=sound.pausedStudyRestAudioSnapshot(visual:scene),
              let single=FocusSingleDeparture(minutes:5) else {
            reject("actual old archive continuation or exact timed-to-untimed fixture unavailable");return
        }
        let savedDefault=sleepMinutes,originalScene=sceneKey,originalTasks=store.tasks
        let priorHistory=store.session.history ?? [],priorRounds=store.session.completedFocusSessions
        let draft=FocusDepartureDraft(destination:.single(single),intention:"中途短休测试",
            withSound:false,enterImmersive:false)
        let departure=FocusDepartureIntent(session:store.session,draft:draft)
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        guard store.depart(departure,currentDraft:draft,confirmed:true),store.session.isRunning,
              let startedAt=store.session.startedAt,store.session.history==Optional(priorHistory),
              store.arrivalSnapshot==nil,sound.pausedStudyRestAudioSnapshot(visual:scene)==originalAudio else {
            reject("actual new independent single departure");return
        }
        let running=store.session
        immersive=true
        @MainActor func cover()->UIViewController? {
            guard immersive,workspace == .focus,root.viewIfLoaded?.window===window,
                  let cover=root.presentedViewController,cover.viewIfLoaded?.window===window,
                  cover.presentedViewController==nil,!cover.isBeingPresented,!cover.isBeingDismissed,
                  cover.transitionCoordinator==nil else {return nil}
            return cover
        }
        guard await remaining({cover().map {probe.action(.pause,window:window,cover:$0,reveal:true) != nil} == true}),
              let activeCover=cover(),let pause=probe.action(.pause,window:window,cover:activeCover),
              store.session==running,pause(),!pause(),!store.session.isRunning,
              store.session.elapsed>0,store.session.mode == .countdown,store.session.activeRoute==nil,
              let records=store.session.history,records.count==priorHistory.count+1,
              Array(records.dropLast())==priorHistory,let record=records.last,
              record.start==startedAt,record.end>startedAt,record.taskID==running.selectedTaskID,
              store.session.completedFocusSessions==priorRounds,store.arrivalSnapshot==nil else {
            reject("actual mounted pause, existing history or exact nonarrival unavailable");return
        }
        let paused=store.session,goal=store.focusIntention
        @MainActor func sameFocus()->Bool {
            store.session==paused && store.arrivalSnapshot==nil && store.tasks==originalTasks &&
                store.focusIntention==goal && sceneKey==originalScene && sleepMinutes==savedDefault &&
                (UserDefaults.standard.object(forKey:"sleep.durationMinutes") as? Int ?? 30)==savedDefault &&
                window.isKeyWindow && !window.isHidden && window.windowScene?.activationState == .foregroundActive &&
                root.viewIfLoaded?.window===window
        }
        @MainActor func sameUntimed()->Bool {
            sameFocus() && sound.previewSleepControlAudio()==audio &&
                sound.pausedStudyRestAudioSnapshot(visual:scene)==originalAudio
        }
        @MainActor func prepared()->PausedStudyRestPreparation? {
            guard sameUntimed(),workspace == .sleep,!immersive,root.presentedViewController==nil,
                  let actual=visiblePausedStudyRest,actual.minutes==5,clockProbe.defaultRestored(minutes:5),
                  probe.action(.cancel,window:window,reveal:true) != nil,
                  probe.action(.start,window:window,reveal:true) != nil else {return nil}
            return actual
        }
        @MainActor func chooseEntry() async->(@MainActor ()->Bool)? {
            guard await remaining({cover().map {probe.action(.entry,window:window,cover:$0,reveal:true) != nil} == true}),
                  let currentCover=cover(),let entry=probe.action(.entry,window:window,cover:currentCover),
                  sameUntimed(),entry(),!entry() else {return nil}
            return entry
        }
        guard await chooseEntry() != nil,
              await remaining({prepared() != nil}),let first=prepared(),
              let staleStart=probe.action(.start,window:window),
              let cancel=probe.action(.cancel,window:window,reveal:true),
              bridge.publish("paused-rest-prepared"),cancel(),!cancel(),!staleStart(),
              await remaining({workspace == .focus && !immersive && root.presentedViewController==nil &&
                  visiblePausedStudyRest==nil && sameUntimed()}),
              bridge.publish("paused-rest-cancelled") else {
            reject("actual preparation, native cancel, stale start or original paused return");return
        }
        immersive=true
        guard await chooseEntry() != nil else {
            let actualCover=cover()
            reject("actual renewed entry unavailable; cover=\(actualCover != nil) request=\(pausedStudyRestRequest != nil) same=\(sameUntimed()) "+probe.diagnostic(.entry,window:window,cover:actualCover));return
        }
        guard await remaining({prepared() != nil}),let fresh=prepared(),fresh.id != first.id,!staleStart(),
              bridge.publish("paused-rest-ready") else {
            reject("actual renewed preparation or stale action rejected; same=\(sameUntimed()) "+probe.diagnostic(.start,window:window,cover:nil));return
        }
        guard await remaining({bridge.received("paused-rest-captured")}),
              prepared()==fresh,bridge.publish("paused-rest-accepted"),
              let start=probe.action(.start,window:window,reveal:true) else {
            reject("actual fresh capture or exact preparation recheck unavailable; captured=\(bridge.received("paused-rest-captured")) same=\(sameUntimed()) "+probe.diagnostic(.start,window:window,cover:nil));return
        }
        let revision=sound.sleepScheduleRevision,lower=Date.now
        guard start(),!start() else {reject("explicit current Start or stale Start");return}
        let upper=Date.now
        guard let deadline=sound.sleepTimer.deadline,sound.sleepTimer.duration==300,
              deadline>=lower.addingTimeInterval(300),deadline<=upper.addingTimeInterval(300),
              sound.sleepScheduleRevision==(revision &+ 1),sound.previewSleepControlAudio()==audio,
              sameFocus(),visiblePausedStudyRest==nil,bridge.publish("paused-rest-started"),
              await remaining({probe.action(.returnFocus,window:window,reveal:true) != nil}),
              let returnFocus=probe.action(.returnFocus,window:window),returnFocus(),!returnFocus(),
              await remaining({workspace == .focus && !immersive && root.presentedViewController==nil &&
                  sameFocus() && sound.sleepTimer.deadline==deadline && sound.previewSleepControlAudio()==audio &&
                  sound.sleepScheduleRevision==(revision &+ 1)}),
              !staleStart(),bridge.publish("paused-rest-returned"),bridge.publish("paused-rest-complete") else {
            reject("actual explicit relative cutoff, unchanged audio or independent paused return");return
        }
    }
    #endif

    private func verifyHomewardSleepMounted() {
        guard let before=homewardSmokeBaseline else {return}
        let log=Logger(subsystem:"com.focushaven.study",category:"HomewardSmoke")
        #if targetEnvironment(simulator)
        guard !homewardCaptureInProgress,
              let bridge=PureControlsCaptureBridge(argument:"--homeward-token",directoryPrefix:"homeward-") else {return}
        homewardCaptureInProgress=true
        Task { @MainActor in
            defer {homewardSmokeBaseline=nil;homewardCaptureInProgress=false}
            @MainActor func unchanged()->Bool {
                guard let root=homewardPresenter,root.viewIfLoaded?.window != nil else {return false}
                return workspace == .sleep && !immersive && pendingHomeward==nil &&
                    root.presentedViewController==nil && before==homewardSmokeState() &&
                    sound.sleepTimer.isActive && sound.hasPlaybackRequest && sound.isPlaying
            }
            guard bridge.received("homeward-cover-dismissed"),
                  await bridge.wait(seconds:25,condition:{unchanged()}),
                  bridge.publish("homeward-presenter-clear"),bridge.publish("homeward-ready") else {
                bridge.fail("actual sleep workspace or original terminal/focus/night/audio/presenter changed",category:"HomewardSmoke");return
            }
            log.notice("homeward sleep workspace mounted; focus, active sleep deadline, audio and scene unchanged")
            guard await bridge.wait(seconds:120,condition:{bridge.received("homeward-captured")}),
                  unchanged(),bridge.publish("homeward-complete") else {
                bridge.fail("actual homeward screenshot not acknowledged in original unchanged sleep state",category:"HomewardSmoke");return
            }
            if ArrivalRestNativeSmoke.requested {
                homewardSmokeBaseline=nil
                _=await verifyArrivalRestAfterHomeward(bridge:bridge)
            }
        }
        #else
        homewardSmokeBaseline=nil
        if workspace == .sleep,!immersive,pendingHomeward == nil,
           before == homewardSmokeState(),sound.sleepTimer.isActive,sound.hasPlaybackRequest {
            log.notice("homeward sleep workspace mounted; focus, active sleep deadline, audio and scene unchanged")
        } else {log.error("homeward navigation changed original focus, sleep or audio state")}
        #endif
    }
    #endif

    /// An existing Live Activity tap is presentation-only. Even if its
    /// displayed interval has ended, never plan or auto-start another one.
    private func returnFromLiveActivity(_ request:FocusShortcutRequest) {
        guard store.liveActivityEnabled,!homewardEditorOpen,!creatingTask else {return}
        if immersive && workspace == .sleep {
            pendingLiveActivityReturn=request
            immersive=false
        } else {
            showFocusFromLiveActivity()
        }
    }

    private func finishLiveActivityReturnAfterDismiss(confirmed:Bool) {
        guard let request=pendingLiveActivityReturn else {return}
        pendingLiveActivityReturn=nil
        guard confirmed,!immersive,workspace == .sleep,store.liveActivityEnabled,
              UIApplication.shared.applicationState == .active,!homewardEditorOpen,!creatingTask,
              request.decision(for:store.session,now:.now) == .keepCurrent else {return}
        showFocusFromLiveActivity()
    }

    private func showFocusFromLiveActivity() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-live-activity-return"),
           store.previewLiveActivitySleepMounted,store.previewLiveActivityReturnBaseline != nil {
            store.previewLiveActivityReturnNavigated=true
        }
        #endif
        utility=nil
        workspaceKey=FocusWorkspaceMode.focus.rawValue
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--preview-live-activity-return") {
            Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke")
                .notice("live activity return navigated to focus after any actual cover dismissal")
        }
        #endif
    }

    #if DEBUG
    /// Runs from the real returned focus stage, not its previous presenting
    /// View snapshot. Both timer states and private selected settings must still
    /// match the exact snapshot made before presenting the real sleep cover.
    @MainActor private func verifyLiveActivityReturnMounted() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-live-activity-return"),
              store.previewLiveActivityReturnNavigated,let before=store.previewLiveActivityReturnBaseline else {return}
        let log=Logger(subsystem:"com.focushaven.study",category:"ShortcutSmoke")
        let limit=Date.now.addingTimeInterval(12)
        while Date.now < limit {
            guard !Task.isCancelled,store.previewLiveActivityReturnBaseline == before else {return}
            if workspace == .focus,!immersive,pendingLiveActivityReturn == nil,shortcutBridge.pending == nil,
               UserDefaults.standard.string(forKey:"workspace.mode") == FocusWorkspaceMode.focus.rawValue,
               UIApplication.shared.applicationState == .active,
               let root=homewardPresenter,root.presentedViewController == nil {
                store.previewLiveActivityReturnBaseline=nil
                let after=LiveActivityReturnSmokeSnapshot.capture(store:store,sound:sound)
                guard before == after,sceneKey == before.sceneKey,after.focus.isRunning,
                      after.sleep.isActive,after.requested,after.playing else {
                    log.error("live activity return actual stage changed baseline fields: \(after.differences(from:before),privacy:.public); visibleSceneMatches=\(sceneKey == before.sceneKey)")
                    return
                }
                log.notice("live activity return focus stage actually mounted with clear presenter")
                log.notice("live activity return kept actual focus sleep and audio unchanged")
                return
            }
            do {try await Task.sleep(for:.milliseconds(250))} catch {return}
        }
        log.error("live activity focus stage validation timed out: currentFocus=\(workspace == .focus) cover=\(immersive) pending=\(shortcutBridge.pending != nil)")
    }
    #endif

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
        if pendingHomeward != nil {cancelPendingHomeward()}
        arrivalRestPreparation=nil
        pendingDestination=nil
        pendingLiveActivityReturn=nil
        store.tick()
        guard let decision = request.decision(for: store.session, now: .now) else {
            #if DEBUG
            shortcutLog?.error("shortcut decision expired or invalid")
            #endif
            return
        }
        // Never dismiss an editor or discard unsaved work to fulfill a shortcut.
        if settings || presetLibrary || focusRoutine || creatingTask || editedTask != nil || dayTraceRequest != nil ||
            customDurationPanel || showBilibiliPicker || showVideoImporter || pendingLocalMovieAction != nil {
            shortcutNotice = "请先完成当前编辑，再使用快捷指令。"
            #if DEBUG
            shortcutLog?.error("shortcut blocked by active editor")
            #endif
            return
        }
        if request.action == .showLiveActivity {
            returnFromLiveActivity(request)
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
    private func stageLayout(wide:Bool,shortWide:Bool)->some View {
        Group {
            if shortWide {
                // The side dock owns optional utilities in this window.
                // The actual main clock and action never compete with them.
                mainStage(wide:false,short:true).frame(maxWidth:540)
            } else if let utility {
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
    @ViewBuilder private func mainStage(wide:Bool,short:Bool=false)->some View {
        if workspace == .focus {
            focusHero(wide:wide,short:short)
                #if DEBUG
                .task {await verifyLiveActivityReturnMounted()}
                #endif
        } else {
            SleepStudioView(sound:sound,scene:scene,elaborate:elaborateMotion,
                compact:!wide,quiet:quietWindow,onPresets:{presetLibrary=true},short:short,
                arrivalRest:visibleArrivalRest,onStartArrivalRest:startArrivalRest,onCancelArrivalRest:cancelArrivalRest,
                pausedStudyRest:visiblePausedStudyRest,onStartPausedStudyRest:startPausedStudyRest,
                onCancelPausedStudyRest:cancelPausedStudyRest)
                .onAppear {
                    #if DEBUG
                    verifyHomewardSleepMounted()
                    #endif
                }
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
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            if item == .ambience,StudyDeskPerspectiveNativeSmoke.requested,workspace == .focus,!immersive {
                                NativeControlMountProbe {id,view in
                                    StudyDeskPerspectiveNativeSmoke.shared.observe(.open,id:id,view:view) {
                                        guard utility==nil,workspace == .focus,!immersive else {return false}
                                        selectUtility(utility == item ? nil:item)
                                        return true
                                    }
                                }.allowsHitTesting(false).accessibilityHidden(true)
                            }
                        }
                        #endif
                }
            }
        }
    }
    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyActualLocalMoviePair() async {
        guard !moviePairSmokeStarted,
              let bridge=PureControlsCaptureBridge(argument:"--movie-pair-token",directoryPrefix:"movie-pair-") else {return}
        moviePairSmokeStarted=true
        // One launch-only task, never a replacement for the user Files picker.
        let category="MoviePairSmoke",probe=LocalMoviePairSmoke.shared,stillProof=LocalMovieStillSmoke.shared
        var failed=false
        var ownedPrimary:String?
        var ownedRaw:String?
        @MainActor func fail(_ reason:String) {
            failed=true
            bridge.fail(reason,category:category)
            if ownedPrimary==nil {_=bridge.publish("pair-failure-cleaned")}
        }
        let args=ProcessInfo.processInfo.arguments
        guard let tokenIndex=args.firstIndex(of:"--movie-pair-token"),args.indices.contains(tokenIndex+1),
              await bridge.wait(seconds:100,condition:{bridge.received("pair-source-ready")}),
              await bridge.wait(seconds:25,condition:{
                  workspace == .focus && scene == .rain && !immersive && !quietWindow && !stillScene &&
                  rainVideoFilename.isEmpty && moviePairRaw.isEmpty && !useRainVideo && !useBilibili &&
                  arrivalRestPresenter?.presentedViewController==nil && localMovieOwnerEligible
              }) else {fail("fresh actual local movie owner or explicit generated test sources missing");return}
        let folder=FileManager.default.temporaryDirectory.appendingPathComponent("movie-pair-"+args[tokenIndex+1],isDirectory:true)
        let portrait=folder.appendingPathComponent("vertical.mp4"),landscape=folder.appendingPathComponent("horizontal.mp4")
        let originalFraming=localMoviePresentationKey
        defer {
            if failed,let primary=ownedPrimary {
                let raw=ownedRaw
                // Keep the actual failed screen until the host has captured
                // its noncanonical diagnostic. Afterwards retire only our
                // explicitly generated test selection, never a new owner.
                Task { @MainActor in
                    guard await bridge.wait(seconds:90,condition:{bridge.received("pair-failure-diagnostic-finished")}),
                          rainVideoFilename==primary,moviePairRaw.isEmpty || moviePairRaw==raw else {return}
                    focusStill=false;focusQuiet=false;useRainVideo=false;immersive=false
                    guard await bridge.wait(seconds:18,condition:{probe.noLocalPlayers}),
                          rainVideoFilename==primary,moviePairRaw.isEmpty || moviePairRaw==raw else {return}
                    do {
                        if let raw,!raw.isEmpty,moviePairRaw==raw {
                            _=try movieFiles.removeCompanion(expected:primary,expectedRaw:raw) {moviePairRaw=""}
                        }
                        guard moviePairRaw.isEmpty,rainVideoFilename==primary else {return}
                        try movieFiles.remove(expected:primary) {rainVideoFilename=""}
                        localMoviePresentationKey=originalFraming
                        _=bridge.publish("pair-failure-cleaned")
                    } catch {}
                }
            }
        }
        do {
            // These are short original silent patterns generated by the
            // host for this fixture, not fetched user or protected media.
            let portraitBytes=try Data(contentsOf:portrait),landscapeBytes=try Data(contentsOf:landscape)
            guard !portraitBytes.isEmpty,!landscapeBytes.isEmpty else {fail("generated original test films empty");return}
            let originalSelection=LocalMovieSelectionSnapshot.capture()
            _=try await movieFiles.replace(from:portrait,expected:"",removeConfirmed:false,
                authorized:{_ in LocalMovieSelectionSnapshot.capture()==originalSelection && localMovieOwnerEligible}) {name in
                    ownedPrimary=name
                    rainVideoFilename=name
                }
            let primary=rainVideoFilename
            guard let primaryURL=RainVideoStorage.url(for:primary),try Data(contentsOf:primaryURL)==portraitBytes,
                  moviePairRaw.isEmpty,!useRainVideo,!useBilibili else {fail("actual unmodified primary copy missing");return}
            let copiedSelection=LocalMovieSelectionSnapshot.capture()
            let files=try RainVideoStorage.fileStore()
            let originalNames=Set(try FileManager.default.contentsOfDirectory(atPath:files.directory.path))
            var unexpectedCommit=false
            // Real invalid same-orientation copy is rejected and cleaned.
            do {
                try await movieFiles.attachCompanion(from:portrait,expected:primary,
                    authorized:{_ in LocalMovieSelectionSnapshot.capture()==copiedSelection && localMovieOwnerEligible}) {_ in unexpectedCommit=true}
                fail("same native direction unexpectedly attached");return
            } catch LocalMovieFileTransaction.Failure.incompatibleOrientation {}
            guard !unexpectedCommit,LocalMovieSelectionSnapshot.capture()==copiedSelection,
                  Set(try FileManager.default.contentsOfDirectory(atPath:files.directory.path))==originalNames else {
                fail("same direction rejection changed original files or pointer");return
            }
            // Candidate is genuinely copied and validated, then its prior
            // authorization is revoked before selecting it.
            do {
                try await movieFiles.attachCompanion(from:landscape,expected:primary,
                    authorized:{candidate in candidate==nil && LocalMovieSelectionSnapshot.capture()==copiedSelection && localMovieOwnerEligible}) {_ in unexpectedCommit=true}
                fail("revoked companion unexpectedly committed");return
            } catch LocalMovieFileTransaction.Failure.changedSelection {}
              catch is CancellationError {}
            guard !unexpectedCommit,LocalMovieSelectionSnapshot.capture()==copiedSelection,
                  Set(try FileManager.default.contentsOfDirectory(atPath:files.directory.path))==originalNames,
                  bridge.publish("pair-invalid-stale-rejected") else {fail("late rejection removed the original or left an app copy");return}
            try await movieFiles.attachCompanion(from:landscape,expected:primary,
                authorized:{_ in LocalMovieSelectionSnapshot.capture()==copiedSelection && localMovieOwnerEligible}) {raw in
                    ownedRaw=raw
                    moviePairRaw=raw
                }
            let raw=moviePairRaw
            guard let pair=LocalMoviePairSelection.decode(raw,primary:primary),
                  pair.primaryFormat.orientation == .portrait,pair.companionFormat.orientation == .landscape,
                  let companionURL=RainVideoStorage.url(for:pair.companion),
                  try Data(contentsOf:companionURL)==landscapeBytes,try Data(contentsOf:primaryURL)==portraitBytes,
                  rainVideoFilename==primary,!useRainVideo,!useBilibili,bridge.publish("pair-copied") else {
                fail("actual track orientations or two complete authorized copies missing");return
            }
            do {
                try movieFiles.remove(expected:primary) {unexpectedCommit=true}
                fail("paired primary removal unexpectedly accepted");return
            } catch LocalMovieFileTransaction.Failure.companionPresent {}
            guard !unexpectedCommit,moviePairRaw==raw,rainVideoFilename==primary,
                  RainVideoStorage.url(for:primary) != nil,RainVideoStorage.url(for:pair.companion) != nil,
                  bridge.publish("pair-primary-protected") else {fail("original paired primary no longer protected");return}
            store.resetTimer()
            guard store.startProgram(.classic,intention:"窗外双画幅",taskSelection:.unlinked),store.session.isRunning,
                  sound.prepareMixerPreview(scene:scene) else {fail("real independent focus and local audio setup failed");return}
            sound.volume=0.36;sound.blendFraction=0.35
            sound.startSleepTimer(minutes:30,scene:scene)
            guard await bridge.wait(seconds:18,condition:{sound.previewSleepControlAudio() != nil && sound.sleepTimer.isActive}),
                  let originalAudio=sound.previewSleepControlAudio(),let originalFocusDeadline=store.session.deadline,
                  let originalSleepDeadline=sound.sleepTimer.deadline else {fail("actual two clocks and dual AV audio missing");return}
            let originalFocus=store.session,originalSleep=sound.sleepTimer,revision=sound.sleepScheduleRevision
            let originalTasks=store.tasks,originalGoal=store.focusIntention,originalArrival=store.arrivalSnapshot
            localMoviePresentationKey=LocalMoviePresentation.cabinComplete.rawValue
            immersive=true
            guard await bridge.wait(seconds:30,condition:{
                guard let root=arrivalRestPresenter,let cover=root.presentedViewController else {return false}
                return cover.viewIfLoaded?.window != nil && cover.transitionCoordinator==nil && cover.presentedViewController==nil
            }),let root=arrivalRestPresenter,let cover=root.presentedViewController,
                  let window=cover.viewIfLoaded?.window,let nativeScene=window.windowScene else {
                fail("actual native immersive owner missing");return
            }
            @MainActor func independentSame()->Bool {
                store.session==originalFocus && store.session.deadline==originalFocusDeadline &&
                    store.tasks==originalTasks && store.focusIntention==originalGoal && store.arrivalSnapshot==originalArrival &&
                    sound.sleepTimer==originalSleep && sound.sleepTimer.deadline==originalSleepDeadline &&
                    sound.sleepScheduleRevision==revision && sound.previewSleepControlAudio()==originalAudio &&
                    workspace == .focus && scene == .rain && !useBilibili &&
                    rainVideoFilename==primary && moviePairRaw==raw &&
                    localMoviePresentationKey==LocalMoviePresentation.cabinComplete.rawValue
            }
            @MainActor func nativeCover()->Bool {
                immersive && root.presentedViewController===cover && cover.viewIfLoaded?.window===window &&
                    cover.presentedViewController==nil && window.windowScene===nativeScene &&
                    nativeScene.activationState == .foregroundActive
            }
            @MainActor func requestDirection(_ direction:UIInterfaceOrientationMask) {
                nativeScene.requestGeometryUpdate(.iOS(interfaceOrientations:direction)) { _ in }
            }
            stillProof.begin(filename:pair.companion)
            useRainVideo=true
            requestDirection(.portrait)
            guard await bridge.wait(seconds:45,condition:{
                nativeCover() && nativeScene.effectiveGeometry.interfaceOrientation.isPortrait &&
                    independentSame() && probe.ready(filename:primary,format:pair.primaryFormat) != nil
            }),let originalVideo=probe.ready(filename:primary,format:pair.primaryFormat),
                  bridge.publish("pair-portrait-ready") else {fail("actual portrait native asset/frame/owner unavailable");return}
            let portraitAckDeadline=Date.now.addingTimeInterval(80)
            @MainActor func actualPairPortraitReady()->Bool {
                nativeCover() && nativeScene.effectiveGeometry.interfaceOrientation.isPortrait && independentSame() &&
                    probe.ready(filename:primary,format:pair.primaryFormat)==originalVideo
            }
            guard await bridge.wait(seconds:80,condition:{
                if bridge.received("pair-portrait-retry-request"),!bridge.received("pair-portrait-retry-ready") {
                    guard portraitAckDeadline.timeIntervalSinceNow>=25,actualPairPortraitReady(),
                          bridge.publish("pair-portrait-retry-ready") else {
                        fail("actual portrait pair changed or original ACK time insufficient for host retry");return true
                    }
                }
                return bridge.received("pair-portrait-captured") || bridge.received("failure")
            }),!bridge.received("failure"),Date.now<=portraitAckDeadline,bridge.received("pair-portrait-captured"),
                  actualPairPortraitReady(),bridge.publish("pair-portrait-accepted") else {
                fail("actual portrait native asset/frame/owner capture failed");return
            }
            requestDirection(.landscapeRight)
            guard await bridge.wait(seconds:55,condition:{
                guard let video=probe.ready(filename:pair.companion,format:pair.companionFormat) else {return false}
                return nativeCover() && nativeScene.effectiveGeometry.interfaceOrientation.isLandscape &&
                    video.view==originalVideo.view && video.layer==originalVideo.layer &&
                    video.player != originalVideo.player && probe.released(originalVideo) && independentSame()
            }),let wideVideo=probe.ready(filename:pair.companion,format:pair.companionFormat),
                  stillProof.rememberDynamic(),bridge.publish("pair-landscape-ready"),
                  await bridge.wait(seconds:80,condition:{bridge.received("pair-landscape-captured")}),
                  nativeCover(),nativeScene.effectiveGeometry.interfaceOrientation.isLandscape,independentSame(),
                  probe.ready(filename:pair.companion,format:pair.companionFormat)==wideVideo,probe.released(originalVideo),
                  bridge.publish("pair-landscape-accepted") else {fail("actual landscape companion or strict released original AV identity/capture failed");return}
            focusStill=true
            guard await bridge.wait(seconds:30,condition:{
                nativeCover() && independentSame() && stillProof.stillReady(.cabinComplete) &&
                    probe.noLivePlayers && probe.released(wideVideo)
            }),bridge.publish("pair-still") else {fail("actual landscape companion static frame or old decoder teardown missing");return}
            focusQuiet=true
            guard await bridge.wait(seconds:25,condition:{stillProof.blackReady && probe.noLivePlayers && nativeCover() && independentSame()}),
                  bridge.publish("pair-black") else {fail("actual quiet pair retained a player or static image");return}
            focusStill=false;focusQuiet=false
            guard await bridge.wait(seconds:40,condition:{
                nativeCover() && independentSame() && stillProof.restoredDynamicReady &&
                    probe.ready(filename:pair.companion,format:pair.companionFormat) != nil
            }),let restoredWide=probe.ready(filename:pair.companion,format:pair.companionFormat) else {
                fail("actual landscape companion did not remount after quiet");return
            }
            requestDirection(.portrait)
            guard await bridge.wait(seconds:45,condition:{
                guard let video=probe.ready(filename:primary,format:pair.primaryFormat) else {return false}
                return nativeCover() && nativeScene.effectiveGeometry.interfaceOrientation.isPortrait &&
                    video.view==restoredWide.view && video.layer==restoredWide.layer &&
                    video.player != restoredWide.player && probe.released(restoredWide) && independentSame()
            }),bridge.publish("pair-returned") else {fail("actual portrait return did not retire the landscape decoder");return}
            // Explicit fixture-owned unlink/removal, after actual local
            // presentation is released. Never delete a previously existing
            // selection or either generated original in this test.
            useRainVideo=false;immersive=false
            guard await bridge.wait(seconds:25,condition:{root.presentedViewController==nil && probe.noLivePlayers && independentSame()}),
                  try movieFiles.removeCompanion(expected:primary,expectedRaw:raw,commit:{moviePairRaw=""})==nil,
                  moviePairRaw.isEmpty,rainVideoFilename==primary,RainVideoStorage.url(for:pair.companion)==nil,
                  try Data(contentsOf:primaryURL)==portraitBytes,try Data(contentsOf:portrait)==portraitBytes,
                  try Data(contentsOf:landscape)==landscapeBytes,
                  store.session==originalFocus,sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==originalAudio,
                  bridge.publish("pair-unlinked") else {fail("explicit companion removal changed primary, originals or independent state");return}
            try movieFiles.remove(expected:primary) {rainVideoFilename=""}
            localMoviePresentationKey=originalFraming
            guard rainVideoFilename.isEmpty,moviePairRaw.isEmpty,RainVideoStorage.url(for:primary)==nil,
                  try Data(contentsOf:portrait)==portraitBytes,try Data(contentsOf:landscape)==landscapeBytes,
                  store.session==originalFocus,sound.sleepTimer==originalSleep,sound.previewSleepControlAudio()==originalAudio,
                  bridge.publish("pair-complete") else {fail("fixture-owned cleanup or original state failed");return}
        } catch {
            fail("actual local orientation transaction failed")
        }
    }

    @MainActor private func verifyActualCompletedRoute() async {
        guard !completedRouteSmokeStarted,
              let bridge=PureControlsCaptureBridge(argument:"--completed-route-token",directoryPrefix:"completed-route-") else {return}
        completedRouteSmokeStarted=true
        let category="CompletedRouteSmoke",probe=RouteRemainingNativeSmoke.shared
        let cabin=CabinToneSmoke.shared,musicProbe=WindowGlanceNativeSmoke.shared
        @MainActor func fail(_ reason:String) {bridge.fail(reason,category:category)}
        guard await bridge.wait(seconds:30,condition:{
            guard let root=arrivalRestPresenter else {return false}
            return workspace == .focus && !immersive && !quietWindow && root.presentedViewController==nil
        }),sound.prepareMixerPreview(scene:scene) else {fail("original actual root or audio setup missing");return}
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:scene)
        guard await bridge.wait(seconds:18,condition:{sound.previewSleepControlAudio() != nil && sound.sleepTimer.isActive}),
              let audio=sound.previewSleepControlAudio(),
              let plan=FocusRoutePlan(goal:"晚自习 · 两站复习",studyMinutes:[1,1],stopMinutes:1,
                                      stationNames:["基础练习","错题复盘"]) else {fail("real dual audio or named route absent");return}
        let sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision,originalScene=sceneKey,originalQuiet=focusQuiet,originalStill=focusStill
        store.resetTimer()
        // Real wall-clock starts. Both one-minute study legs must actually
        // elapse on the production foreground reconciler; no backdating or
        // direct model mutation creates the records or arrival.
        guard store.startRoute(plan,taskSelection:.unlinked),let firstStart=store.session.startedAt,
              let firstCutoff=store.session.deadline,firstCutoff==firstStart.addingTimeInterval(60),
              bridge.publish("journey-departed") else {fail("actual real first departure missing");return}
        let originalTasks=store.tasks
        immersive=true
        @MainActor func independentSame()->Bool {
            sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
                sound.previewSleepControlAudio()==audio && sceneKey==originalScene &&
                focusQuiet==originalQuiet && focusStill==originalStill && store.tasks==originalTasks &&
                workspace == .focus && immersive
        }
        guard await bridge.wait(seconds:35,condition:{
            guard let root=arrivalRestPresenter,let cover=root.presentedViewController else {return false}
            return cover.viewIfLoaded?.window != nil && cover.presentedViewController==nil &&
                cabin.mounted?.aperture.portrait==true && musicProbe.musicOwner != nil && independentSame()
        }),let root=arrivalRestPresenter,let cover=root.presentedViewController,
              let music=musicProbe.musicOwner,let exterior=cabin.mounted,
              cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective) else {
            fail("actual original cabin cover/media/music missing");return
        }
        @MainActor func originalCover()->Bool {
            root.presentedViewController===cover && cover.viewIfLoaded?.window != nil &&
                independentSame() && musicProbe.musicOwner==music &&
                cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective)
        }
        @MainActor func firstArrivalMismatches()->[String] {
            let recorded=store.session.history?.last
            let checks:[(String,Bool)]=[
                ("finished",store.session.finishedCountdown),("firstStation",store.session.activeRoute?.segmentIndex==0),
                ("recordStart",recorded?.start==firstStart),("recordEnd",recorded?.end==firstCutoff),
                ("arrival",store.arrivalSnapshot?.kind == .routeStudy),("noFullReceipt",store.currentCompletedRouteReceipt==nil),
                ("cover",root.presentedViewController===cover && cover.viewIfLoaded?.window != nil),
                ("independent",independentSame()),("music",musicProbe.musicOwner==music),
                ("exterior",cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective))
            ]
            return checks.filter{!$0.1}.map{$0.0}
        }
        // Natural completion publishes the actual history/receipt before
        // the native layout settles. Keep the SAME original 80-second cap
        // and wait for every old exact condition together, not only zero.
        guard await bridge.wait(seconds:80,condition:{firstArrivalMismatches().isEmpty}),
              firstArrivalMismatches().isEmpty,originalCover(),bridge.publish("journey-first-natural") else {
            let fields=firstArrivalMismatches().joined(separator:",")
            fail("actual first recorded natural arrival missing; failed fields: "+fields);return
        }
        let stopIntent=FocusPrimaryControlIntent(session:store.session)
        guard stopIntent.action == .nextStop,store.performPrimaryControl(stopIntent),
              let stopStart=store.session.startedAt,store.session.activeRoute?.current?.isStop==true else {
            fail("actual explicit next-stop action missing; action=\(stopIntent.action) started=\(store.session.startedAt != nil) stop=\(store.session.activeRoute?.current?.isStop==true)");return
        }
        let firstHistory=store.session.history
        guard await bridge.wait(seconds:10,condition:{Date.now.timeIntervalSince(stopStart)>=3}),
              let advance=FocusStopoverAdvanceIntent(session:store.session),
              store.endStopoverEarly(ifUnchanged:advance,confirmed:true),
              let finalStart=store.session.startedAt,let finalCutoff=store.session.deadline,
              let shortened=store.session.activeRoute?.actualShortenedStop(at:1),shortened>=3,shortened<60,
              finalCutoff==finalStart.addingTimeInterval(60),store.session.history==firstHistory,
              store.currentCompletedRouteReceipt==nil,originalCover(),bridge.publish("journey-real-shortened"),
              await bridge.wait(seconds:80,condition:{
                  store.session.finishedCountdown && store.session.activeRoute?.isLast==true
              }),let finalRecord=store.session.history?.last,finalRecord.start==finalStart,finalRecord.end==finalCutoff,
              let terminal=store.arrivalSnapshot,terminal.kind == .routeFinal,
              let receipt=store.currentCompletedRouteReceipt,receipt.arrival==terminal,
              receipt.legs.map({$0.kind})==[.study,.shortenedStop,.study],
              receipt.studySeconds==120,abs(receipt.stopSeconds-shortened)<0.025,
              receipt.legs.map({$0.completedAt})==[firstCutoff,finalStart,finalCutoff],
              receipt.stations==2,terminal.durationSeconds==60,originalCover(),
              bridge.publish("journey-terminal-natural") else {fail("actual early stop, final recorded arrival or complete proof mismatch");return}
        let baseline=store.session,history=baseline.history,goal=store.focusIntention
        @MainActor func unchanged()->Bool {
            store.session==baseline && store.session.history==history && store.arrivalSnapshot==terminal &&
                store.currentCompletedRouteReceipt==receipt && store.focusIntention==goal && originalCover()
        }
        guard await bridge.wait(seconds:25,condition:{unchanged() && probe.canOpen(baseline) && cover.presentedViewController==nil}),
              bridge.publish("journey-entry"),probe.open(baseline) else {fail("actual terminal 44pt ticket missing");return}
        @MainActor func detail()->String {
            let requested=probe.summaryRequest
            let sheet=cover.presentedViewController
            return probe.diagnostics+" arrived=\(requested?.snapshot.phase == .arrived) receiptSame=\(requested?.completed==receipt) native=\(sheet?.viewIfLoaded?.window != nil) transition=\(sheet?.transitionCoordinator != nil) coverSame=\(root.presentedViewController===cover) unchanged=\(unchanged()) originalCover=\(originalCover())"
        }
        @MainActor func modelMatches(_ request:RouteRemainingRequest)->Bool {
            request.completed==receipt && request.snapshot.phase == .arrived
        }
        @MainActor func nativeSheet()->UIViewController? {
            guard root.presentedViewController===cover,let sheet=cover.presentedViewController,
                  sheet.viewIfLoaded?.window != nil,sheet.transitionCoordinator==nil,
                  !sheet.isBeingDismissed,!sheet.isBeingPresented else {return nil}
            return sheet
        }
        guard await bridge.wait(seconds:35,condition:{
            guard let summary=probe.summaryRequest else {return false}
            return modelMatches(summary) && nativeSheet() != nil && unchanged()
        }),let sheet=nativeSheet(),let summary=probe.summaryRequest,
              bridge.publish("journey-model-native") else {
            fail("actual complete journey native sheet/model missing: "+detail());return
        }
        @MainActor func ready()->Bool {
            guard let request=probe.mountedSnapshot,request.id==summary.id else {return false}
            return modelMatches(request) && nativeSheet()===sheet && unchanged()
        }
        guard await bridge.wait(seconds:25,condition:{ready()}),
              let request=probe.mountedSnapshot,bridge.publish("journey-ready") else {
            fail("actual complete journey rows or 44pt Close missing: "+detail());return
        }
        guard await bridge.wait(seconds:120,condition:{bridge.received("journey-captured")}),
              ready(),probe.mountedSnapshot?.id==request.id,bridge.publish("journey-accepted"),
              probe.close(request) else {
            fail("actual complete journey capture or explicit Close changed state: "+detail());return
        }
        let completedPlanClock=ContinuousClock()
        let completedPlanLimit=completedPlanClock.now.advanced(by:.seconds(35))
        guard await bridge.wait(seconds:35,condition:{
            cover.presentedViewController==nil && probe.absent && probe.canOpen(baseline) && unchanged()
        }),bridge.publish("journey-complete") else {
            fail("actual complete journey close did not restore exact original owner/state: "+detail());return
        }

        // Keep the original complete receipt independently archived first.
        // Reopen only on the new explicit host request, using the remainder
        // of the same postcapture closure budget.
        let planProof=CompletedPlanTicketNativeSmoke.shared
        let originalTickets=store.focusRouteTickets,defaults=UserDefaults.standard
        let originalBytes=defaults.data(forKey:FocusRouteTicket.storageKey)
        @MainActor func remaining(_ condition:()->Bool) async->Bool {
            let delta=completedPlanClock.now.duration(to:completedPlanLimit).components
            let seconds=Double(delta.seconds)+Double(delta.attoseconds)/1e18
            guard seconds>0 else {return false}
            return await bridge.wait(seconds:seconds,condition:{
                completedPlanClock.now<completedPlanLimit && condition()
            })
        }
        @MainActor func reject(_ reason:String) {
            let actual="originalReceipt=\(unchanged()) storage=\(store.routeTicketStorageMatchesCurrent()) sameTickets=\(store.focusRouteTickets==originalTickets)"
            bridge.diagnostic("completed-plan-rejected",reason+"; "+actual+"; "+detail())
            _=bridge.publish("completed-plan-rejected")
        }
        guard await remaining({bridge.received("completed-plan-start")}),
              unchanged(),store.routeTicketStorageMatchesCurrent(),originalTickets.count<FocusRouteTicket.maximumCount,
              !originalTickets.contains(where:{$0.plan==plan}),planProof.absent,
              probe.canOpen(baseline),probe.open(baseline),
              await remaining({probe.mountedSnapshot?.completed==receipt && nativeSheet() != nil && unchanged()}),
              let newSheet=nativeSheet(),let newRequest=probe.mountedSnapshot,newRequest.id != request.id,
              let window=newSheet.viewIfLoaded?.window,
              await remaining({planProof.action(.entry,window:window,sheet:newSheet,reveal:true) != nil}),
              let previewAction=planProof.action(.entry,window:window,sheet:newSheet),
              previewAction(),!previewAction() else {
            reject("actual independent receipt reopen or visible plan-preview action unavailable");return
        }
        let expectedCaptions=plan.studyMinutes.enumerated().map {index,minutes in
            "第 \(index+1) 站"+(plan.stationName(at:index+1).map {" · "+$0} ?? "")+" · 计划 \(minutes) 分钟"
        }+["每次计划停靠 \(plan.stopMinutes) 分钟","计划合计 \(plan.totalMinutes) 分钟"]
        @MainActor func previewReady()->CompletedRoutePlanTicketIntent? {
            guard nativeSheet()===newSheet,unchanged(),
                  store.focusRouteTickets==originalTickets,store.routeTicketStorageMatchesCurrent(),
                  defaults.data(forKey:FocusRouteTicket.storageKey)==originalBytes,
                  planProof.action(.save,window:window,sheet:newSheet,reveal:true) != nil,
                  let actual=planProof.visiblePreview(window:window,sheet:newSheet),actual.0.plan==plan,
                  actual.0.originalTickets==originalTickets,actual.1==expectedCaptions else {return nil}
            return actual.0
        }
        var fixtureIntent:CompletedRoutePlanTicketIntent?
        defer {
            // Failure cleanup only for this exact newly saved fixture and
            // its unchanged collection. It does not satisfy the UI Undo gate.
            if let fixtureIntent,store.focusRouteTickets==originalTickets+[fixtureIntent.ticket],
               store.routeTicketStorageMatchesCurrent() {
                _=store.undoCompletedRoutePlan(fixtureIntent)
            }
            if store.focusRouteTickets==originalTickets,store.routeTicketStorageMatchesCurrent(),
               let current=defaults.data(forKey:FocusRouteTicket.storageKey),
               FocusRouteTicket.decodedStorage(current)==originalTickets {
                if let originalBytes {defaults.set(originalBytes,forKey:FocusRouteTicket.storageKey)}
                else if originalTickets.isEmpty {defaults.removeObject(forKey:FocusRouteTicket.storageKey)}
            }
        }
        guard await remaining({previewReady() != nil}),let intent=previewReady() else {
            reject("actual plan review fields or visible native save control unavailable");return
        }
        fixtureIntent=intent
        guard bridge.publish("completed-plan-ready"),
              await remaining({bridge.received("completed-plan-captured")}),
              previewReady()==intent,bridge.publish("completed-plan-accepted"),
              let save=planProof.action(.save,window:window,sheet:newSheet),save(),!save(),
              store.focusRouteTickets==originalTickets+[intent.ticket],store.routeTicketStorageMatchesCurrent(),
              unchanged(),bridge.publish("completed-plan-saved"),
              await remaining({planProof.action(.undo,window:window,sheet:newSheet,reveal:true) != nil}),
              let undo=planProof.action(.undo,window:window,sheet:newSheet),undo(),!undo(),!save(),!previewAction(),
              unchanged(),store.focusRouteTickets==originalTickets,store.routeTicketStorageMatchesCurrent() else {
            reject("actual planned preview, explicit save, exact undo or stale controls");return
        }
        // As in the original route-ticket fixture, restore only the exact
        // original bytes after the genuine UI undo restored its collection.
        if let current=defaults.data(forKey:FocusRouteTicket.storageKey),
           FocusRouteTicket.decodedStorage(current)==originalTickets {
            if let originalBytes {defaults.set(originalBytes,forKey:FocusRouteTicket.storageKey)}
            else if originalTickets.isEmpty {defaults.removeObject(forKey:FocusRouteTicket.storageKey)}
        }
        guard defaults.data(forKey:FocusRouteTicket.storageKey)==originalBytes,unchanged(),
              bridge.publish("completed-plan-undone"),
              await remaining({planProof.revealSummary(window:window,sheet:newSheet) &&
                  probe.mountedSnapshot?.id==newRequest.id && unchanged()}),
              probe.close(newRequest),
              await remaining({cover.presentedViewController==nil && probe.absent && planProof.absent && unchanged()}),
              bridge.publish("completed-plan-complete") else {
            reject("actual exact collection, original byte or terminal receipt restoration");return
        }
    }

    @MainActor private func verifyActualDayTrace() async {
        guard !dayTraceSmokeStarted,
              let bridge=PureControlsCaptureBridge(argument:"--day-trace-token",directoryPrefix:"day-trace-") else {return}
        dayTraceSmokeStarted=true
        let category="DayTraceSmoke",probe=DayTraceNativeSmoke.shared,cabin=CabinToneSmoke.shared
        @MainActor func fail(_ reason:String) {bridge.fail(reason,category:category)}
        guard await bridge.wait(seconds:30,condition:{
            guard let root=arrivalRestPresenter else {return false}
            return workspace == .focus && !immersive && !quietWindow && root.presentedViewController==nil
        }),sound.prepareMixerPreview(scene:scene) else {fail("real focus root or local dual sound fixture missing");return}
        sound.volume=0.36;sound.blendFraction=0.35
        sound.startSleepTimer(minutes:30,scene:scene)
        guard await bridge.wait(seconds:18,condition:{sound.previewSleepControlAudio() != nil && sound.sleepTimer.isActive}),
              let audio=sound.previewSleepControlAudio() else {fail("real dual players and sleep cutoff missing");return}
        // Only real production Store start/pause/resume, at the actual
        // elapsed times. Never seed a FocusRecord or create a fake history.
        let sleep=sound.sleepTimer,revision=sound.sleepScheduleRevision
        // The recorded and live intervals must both belong to the actual
        // current local calendar day. When CI starts seconds before midnight,
        // wait for that real boundary (never construct/backdate a record).
        let traceCalendar=Calendar.current
        let traceNow=Date.now
        guard let initialDay=traceCalendar.dateInterval(of:.day,for:traceNow) else {
            fail("actual local day boundary unavailable");return
        }
        let remainingToday=initialDay.end.timeIntervalSince(traceNow)
        if remainingToday>=0 && remainingToday<=60 {
            guard await bridge.wait(seconds:min(65,remainingToday+4),condition:{
                traceCalendar.dateInterval(of:.day,for:.now).map{$0.start != initialDay.start}==true
            }),sound.sleepTimer==sleep,sound.sleepScheduleRevision==revision,
                sound.previewSleepControlAudio()==audio else {
                fail("actual midnight wait or original independent audio changed");return
            }
        }
        store.resetTimer()
        guard store.startProgram(.classic,intention:"今日真实专注",taskSelection:.unlinked),
              let started=store.session.startedAt,
              await bridge.wait(seconds:10,condition:{Date.now.timeIntervalSince(started)>=3}),
              store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)),
              let recorded=store.session.history?.last,recorded.start==started,
              recorded.end.timeIntervalSince(recorded.start)>=3,!store.session.isRunning,
              bridge.publish("trace-recorded") else {fail("real first recorded interval could not be created");return}
        // A genuine paused interval leaves an unrecorded gap; the trace
        // must not invent a rest record for it.
        guard await bridge.wait(seconds:10,condition:{Date.now.timeIntervalSince(recorded.end)>=1}),
              store.performPrimaryControl(FocusPrimaryControlIntent(session:store.session)),
              let resumed=store.session.startedAt,resumed>recorded.end,
              await bridge.wait(seconds:10,condition:{Date.now.timeIntervalSince(resumed)>=3}),
              store.session.isRunning,store.session.history?.last==recorded,
              let deadline=store.session.deadline,bridge.publish("trace-active") else {
            fail("actual resumed focus and real saved interval missing");return
        }
        let baseline=store.session,arrival=store.arrivalSnapshot,tasks=store.tasks,goal=store.focusIntention
        let originalScene=sceneKey,originalQuiet=focusQuiet,originalStill=focusStill,originalDefault=sleepMinutes
        @MainActor func unchanged()->Bool {
            store.session==baseline && store.arrivalSnapshot==arrival && store.tasks==tasks && store.focusIntention==goal &&
                store.session.deadline==deadline && sound.sleepTimer==sleep && sound.sleepScheduleRevision==revision &&
                sound.previewSleepControlAudio()==audio && sceneKey==originalScene && focusQuiet==originalQuiet &&
                focusStill==originalStill && sleepMinutes==originalDefault && utility == .progress &&
                workspace == .focus && !immersive
        }
        selectUtility(.progress)
        guard await bridge.wait(seconds:30,condition:{
            probe.canOpen(baseline) && probe.musicID != nil && cabin.mounted?.aperture.portrait==true && unchanged()
        }),let music=probe.musicID,let exterior=cabin.mounted,
              cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective),
              let root=arrivalRestPresenter,root.presentedViewController==nil,
              bridge.publish("trace-entry"),probe.open(baseline) else {
            fail("actual progress entry, original sound, window photograph or music owner missing");return
        }
        @MainActor func originalExterior()->Bool {
            probe.musicID==music && cabin.matches(tone:exterior.tone,aperture:exterior.aperture,
                landscape:false,perspective:exterior.perspective)
        }
        @MainActor func actualTrace(_ request:FocusDayTraceRequest)->Bool {
            let trace=request.trace
            guard let expected=baseline.dayTrace(at:trace.reference,calendar:trace.calendar),
                  expected==trace,trace.reference>=resumed,trace.reference<deadline,
                  trace.recordedSeconds>0,trace.currentSeconds>0 else {return false}
            let actualStart=max(trace.day.start,recorded.start)
            let actualEnd=min(trace.reference,recorded.end)
            let activeStart=max(trace.day.start,resumed)
            guard actualEnd>actualStart else {return false}
            let saved=trace.segments.contains{$0.kind == .recorded && $0.start<=actualStart && $0.end>=actualEnd}
            let active=trace.segments.contains{$0.kind == .current && $0.start==activeStart && $0.end==trace.reference}
            return saved && active && trace.segments.allSatisfy{$0.start>=trace.day.start && $0.end<=trace.reference}
        }
        @MainActor func details(_ request:FocusDayTraceRequest?)->String {
            let traceOK=request.map{actualTrace($0)} ?? false
            let sameData=request.map{baseline.dayTrace(at:$0.trace.reference,calendar:$0.trace.calendar)==$0.trace} ?? false
            let native=root.presentedViewController
            let dates="recordStart=\(recorded.start) recordEnd=\(recorded.end) resumed=\(resumed) traceDay=\(String(describing:request?.trace.day.start)) reference=\(String(describing:request?.trace.reference))"
            return probe.diagnostics(request)+" requested=\(dayTraceRequest != nil) actualTrace=\(traceOK) snapshotSame=\(sameData) recorded=\((request?.trace.recordedSeconds ?? 0)>0) current=\((request?.trace.currentSeconds ?? 0)>0) native=\(native?.viewIfLoaded?.window != nil) transition=\(native?.transitionCoordinator != nil) unchanged=\(unchanged()) exteriorSame=\(originalExterior()) "+dates
        }
        guard await bridge.wait(seconds:15,condition:{dayTraceRequest != nil}),
              let request=dayTraceRequest,bridge.publish("trace-requested") else {
            fail("real progress action did not present a trace request: "+details(dayTraceRequest));return
        }
        // Distinguish an honest coverage projection from native mount
        // and host acknowledgement. Keep all original arithmetic checks.
        guard actualTrace(request),unchanged(),originalExterior(),bridge.publish("trace-model-verified") else {
            fail("actual clipped saved/live coverage or original state missing: "+details(request));return
        }
        @MainActor func nativeSheet()->UIViewController? {
            guard let current=dayTraceRequest,current.id==request.id,
                  let sheet=root.presentedViewController,sheet.viewIfLoaded?.window != nil,
                  !sheet.isBeingPresented,!sheet.isBeingDismissed,sheet.transitionCoordinator==nil else {return nil}
            return sheet
        }
        guard await bridge.wait(seconds:25,condition:{nativeSheet() != nil}),
              let sheet=nativeSheet(),bridge.publish("trace-sheet-mounted") else {
            fail("actual native trace sheet did not mount on the same presenter: "+details(request));return
        }
        @MainActor func ready()->Bool {
            guard let mounted=probe.mountedRequest,mounted.id==request.id,nativeSheet()===sheet else {return false}
            return actualTrace(mounted) && unchanged() && originalExterior()
        }
        guard await bridge.wait(seconds:35,condition:{ready()}),bridge.publish("trace-ready") else {
            fail("actual trace summary/chart/rows/44pt Close or exact unchanged state missing: "+details(request));return
        }
        guard await bridge.wait(seconds:120,condition:{bridge.received("trace-captured")}),ready(),
              bridge.publish("trace-accepted"),probe.close(request) else {
            fail("actual trace capture or exact mounted Close rejected: "+details(request));return
        }
        guard await bridge.wait(seconds:30,condition:{
            dayTraceRequest==nil && root.presentedViewController==nil && probe.sheetAbsent && probe.canOpen(baseline) &&
                unchanged() && originalExterior()
        }),bridge.publish("trace-complete") else {
            fail("actual native trace Close changed original state or did not clear its owner: "+details(request));return
        }
    }
    #endif

    private var dayTraceAction:(@MainActor (FocusSession)->Void)? {
        guard workspace == .focus,!quietWindow,!immersive,utility == .progress else {return nil}
        return {requestDayTrace($0)}
    }

    private func requestDayTrace(_ displayed:FocusSession) {
        // Revalidate the current real progress surface and exact session.
        // Do not tick, reconcile, export, or write any underlying history.
        guard workspace == .focus,actualArrivalRestWorkspace(.focus),utility == .progress,
              !quietWindow,!immersive,!destinationEditorOpen,!hasPendingCoverNavigation,
              UIApplication.shared.applicationState == .active,
              let root=arrivalRestPresenter,root.presentedViewController==nil,
              displayed==store.session,let trace=store.session.dayTrace(at:.now) else {return}
        dayTraceRequest=FocusDayTraceRequest(trace:trace)
    }

    private func selectUtility(_ item:WorkspaceUtility?) {
        withAnimation(elaborateMotion ? .spring(response:0.30,dampingFraction:0.94):nil) {utility=item}
    }
    private func utilityPanel(_ item:WorkspaceUtility,availableHeight:CGFloat?=nil)->some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Label(item.title,systemImage:item.symbol).font(.headline)
                Spacer()
                if compact {utilityClock}
                Button {
                    selectUtility(nil)
                } label: {Image(systemName:"xmark").frame(width:44,height:44)}
                    .buttonStyle(.glass).accessibilityLabel("返回计时")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if item == .plan,UtilityPlanNativeSmoke.requested {
                            NativeControlMountProbe {id,view in
                                UtilityPlanNativeSmoke.shared.observe(id:id,view:view)
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                        if item == .ambience,StudyDeskPerspectiveNativeSmoke.requested {
                            NativeControlMountProbe {id,view in
                                StudyDeskPerspectiveNativeSmoke.shared.observe(.close,id:id,view:view) {
                                    guard utility == .ambience,workspace == .focus,!immersive else {return false}
                                    selectUtility(nil)
                                    return true
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
            }
            ScrollView {
                VStack(spacing:12) {
                    switch item {
                    case .preparation: focusPreparation
                    case .ambience: environmentCard
                    case .plan: planRail
                    case .progress:
                        FocusStatsCard(session:store.session,tasks:store.tasks,goal:goalMinutes,accent:scene.accent,
                            onOpenDayTrace:dayTraceAction)
                            .environment(\.workspaceReadoutVisible,!immersive && dayTraceRequest==nil)
                    case .night:
                        SleepSetupPanel(sound:sound,scene:scene,compact:compact,elaborate:elaborateMotion)
                    }
                }.frame(maxWidth:.infinity)
            }.scrollIndicators(.hidden).frame(height:availableHeight.map{max(36,$0-76)} ?? (compact ? 420:460))
        }
        .padding(availableHeight != nil ? 8:14)
        .background(.black.opacity(0.48),in:RoundedRectangle(cornerRadius:24))
        .overlay {RoundedRectangle(cornerRadius:24).strokeBorder(.white.opacity(0.15),lineWidth:1).allowsHitTesting(false)}
        .onAppear {
            #if DEBUG
            if item == .plan,ProcessInfo.processInfo.arguments.contains("--preview-utility-plan") {
                Logger(subsystem:"com.focushaven.study",category:"FocusStageSmoke").notice("plan utility visibly mounted")
                #if targetEnvironment(simulator)
                if UtilityPlanNativeSmoke.requested {UtilityPlanNativeSmoke.shared.appeared=true}
                #endif
            }
            if item == .ambience,ProcessInfo.processInfo.arguments.contains("--preview-mixer") {
                Logger(subsystem:"com.focushaven.study",category:"MixerSmoke").notice("mixer ambience utility mounted")
            }
            #endif
        }
    }

    private var utilityClock:some View {
        let running=workspace == .focus ? store.session.isRunning:sound.sleepTimer.isActive
        return Group {
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:!immersive,foreground:scenePhase == .active,needsTime:running) {
                TimelineView(.periodic(from:.now,by:1)) {time in utilityClockLabel(at:time.date)}
            } else {
                utilityClockLabel(at:.now)
            }
        }
    }

    private func utilityClockLabel(at now:Date)->some View {
        let sleepSeconds = sound.sleepTimer.isActive ? sound.sleepTimer.remaining(at:now)
            : sound.sleepCompletedAt != nil ? 0:Double(SleepRoutine.clampedMinutes(sleepMinutes)*60)
        let seconds = workspace == .focus ? store.session.displaySeconds(at:now):SleepRoutine.displaySeconds(sleepSeconds)
        let label=WindowlineFocusReadout.label(seconds)
        return Text(label).font(.system(.title3,design:.rounded).weight(.medium)).monospacedDigit()
            .foregroundStyle(scene.accent)
            .accessibilityLabel(workspace == .sleep ? "助眠计时器":(store.session.mode == .stopwatch ? "已计时":"剩余时间"))
            .accessibilityValue(TimerAccessibilityText.duration(seconds:seconds))
    }

    private var resetProtectionPreviewDeadline:Date? {
        #if DEBUG
        return previewFlags.resetProtectionDeadline
        #else
        return nil
        #endif
    }

    private func focusHero(wide:Bool,short:Bool=false) -> some View {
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
            focusHeroContent(wide:wide,short:short)
        }
    }

    @MainActor private func focusHeroContent(wide:Bool,short:Bool)->WindowlineFocusHero {
        let extensionAction:(@MainActor (FocusCountdownExtensionIntent,Int)->Bool)?
        if workspace == .focus && !immersive && !quietWindow && !destinationEditorOpen {
            extensionAction=performFocusCountdownExtension
        } else {
            extensionAction=nil
        }
        return WindowlineFocusHero(session:store.session,intention:store.focusIntention,
                            taskTitle:store.selectedTask?.title,accent:scene.accent,wide:wide,
                            quiet:quietWindow,elaborate:elaborateMotion && !immersive,
                            style:ImmersiveDialStyle(rawValue:focusDialKey) ?? .journey,
                            completion:store.completionMessage,arrival:store.arrivalSnapshot,
                            sleepActive:sound.sleepTimer.isActive,onPrepareSleep:requestHomeward,
                            pulseID:store.completionPulseID,
                            pulseAt:store.completionPulseAt,onPrimary:{store.performPrimaryControl($0)},
                            onReset:{store.resetTimer(ifUnchanged:$0,confirmed:$1)},onSkipRest:{store.performRestSkip($0)},
                            onAdvanceStop:{store.endStopoverEarly(ifUnchanged:$0,confirmed:$1)},
                            onAdjustUpcomingStudy:{request,minutes in
                                guard workspace == .focus,!immersive,continuationRequest==nil else {return false}
                                return store.adjustUpcomingStudy(request,minutes:minutes)
                            },
                            onEditContinuation:requestContinuation,short:short,
                            resetPreviewDeadline:resetProtectionPreviewDeadline,departurePulse:store.departurePulse,
                            departureOwnerVisible:workspace == .focus && !immersive && !destinationEditorOpen,
                            onOpenRemaining:requestRemainingRoute,hasCompletedRouteReceipt:store.currentCompletedRouteReceipt != nil,
                            arrivalRestChoices:arrivalRestChoices,
                            onPrepareArrivalRest:requestArrivalRest,
                            onExtendCountdown:extensionAction,onAdjustUpcomingStop:dashboardUpcomingStopAction,
                            upcomingSwapRevision:store.upcomingStationSwapAvailable ? store.nextStopRevision:nil,
                            onSwapUpcomingStations:dashboardUpcomingSwapAction,
                            stopwatchNextRevision:store.nextStopRevision,onPrepareStopwatchNext:dashboardStopwatchNextAction,
                            pausedAdjustmentContext:FocusPausedCountdownContext(revision:store.nextStopRevision,task:store.selectedTask,intention:store.focusIntention),
                            onAdjustPausedCountdown:dashboardPausedAdjustmentAction)
    }

    private var dashboardPausedAdjustmentAction:(@MainActor (FocusPausedCountdownOffer,Int)->Bool)? {
        // Keep the offer present while this control's own review is shown.
        // The child checks its exact actual top entry/sheet before acting.
        guard workspace == .focus,!quietWindow,!immersive,utility==nil,!destinationEditorOpen,
              FocusPausedCountdownAdjustmentIntent(session:store.session,at:.now) != nil,
              let root=arrivalRestPresenter else {return nil}
        let owner=ObjectIdentifier(root)
        let context=FocusPausedCountdownContext(revision:store.nextStopRevision,task:store.selectedTask,intention:store.focusIntention)
        return {request,delta in
            guard request.context==context,workspace == .focus,actualArrivalRestWorkspace(.focus),
                  !quietWindow,!immersive,utility==nil,!destinationEditorOpen,continuationRequest==nil,
                  remainingRouteRequest==nil,!hasPendingCoverNavigation,!UserDefaults.standard.bool(forKey:"focus.quietWindow"),
                  let actual=arrivalRestPresenter,ObjectIdentifier(actual)==owner,
                  actual.presentedViewController != nil,
                  UIApplication.shared.applicationState == .active else {return false}
            return store.adjustPausedCountdown(request.intent,delta:delta,expectedRevision:context.revision,
                expectedTask:context.task,expectedIntention:context.intention)
        }
    }

    private var dashboardStopwatchNextAction:(@MainActor (FocusStopwatchNextJourneyIntent,UUID)->Bool)? {
        guard workspace == .focus,!quietWindow,!immersive,utility==nil,!destinationEditorOpen,
              FocusStopwatchNextJourneyIntent(session:store.session) != nil,let root=arrivalRestPresenter,
              root.presentedViewController==nil else {return nil}
        let owner=ObjectIdentifier(root),revision=store.nextStopRevision,task=store.selectedTask,intention=store.focusIntention
        return {request,displayedRevision in
            guard displayedRevision==revision,workspace == .focus,actualArrivalRestWorkspace(.focus),
                  !quietWindow,!immersive,utility==nil,!destinationEditorOpen,continuationRequest==nil,
                  !hasPendingCoverNavigation,!UserDefaults.standard.bool(forKey:"focus.quietWindow"),
                  let actual=arrivalRestPresenter,ObjectIdentifier(actual)==owner,
                  actual.presentedViewController==nil else {return false}
            return store.prepareNextJourneyFromStopwatch(request,expectedRevision:revision,
                expectedTask:task,expectedIntention:intention)
        }
    }

    private var dashboardUpcomingSwapAction:(@MainActor (FocusUpcomingStationSwapIntent,UUID)->Bool)? {
        guard workspace == .focus,!quietWindow,!immersive,utility==nil,!destinationEditorOpen,
              store.upcomingStationSwapAvailable,let root=arrivalRestPresenter,
              root.presentedViewController==nil else {return nil}
        let owner=ObjectIdentifier(root),revision=store.nextStopRevision
        return {request,displayedRevision in
            guard displayedRevision==revision,workspace == .focus,actualArrivalRestWorkspace(.focus),
                  !quietWindow,!immersive,utility==nil,!destinationEditorOpen,continuationRequest==nil,
                  !hasPendingCoverNavigation,!UserDefaults.standard.bool(forKey:"focus.quietWindow"),
                  let actual=arrivalRestPresenter,ObjectIdentifier(actual)==owner,
                  actual.presentedViewController==nil else {return false}
            return store.swapUpcomingStations(request,expectedRevision:revision)
        }
    }

    private var dashboardUpcomingStopAction:(@MainActor (FocusNextStopAdjustmentIntent,Int)->Bool)? {
        guard workspace == .focus,!quietWindow,!immersive,utility==nil,!destinationEditorOpen,
              let receipt=store.arrivalSnapshot,receipt.kind == .routeStudy,receipt.isCurrent(for:store.session),
              let root=arrivalRestPresenter,root.presentedViewController==nil else {return nil}
        let owner=ObjectIdentifier(root),revision=store.nextStopRevision
        return {request,minutes in
            guard workspace == .focus,actualArrivalRestWorkspace(.focus),!quietWindow,!immersive,
                  utility==nil,!destinationEditorOpen,continuationRequest==nil,!hasPendingCoverNavigation,
                  store.arrivalSnapshot==receipt,
                  let actual=arrivalRestPresenter,ObjectIdentifier(actual)==owner,actual.presentedViewController==nil else {return false}
            return store.adjustUpcomingStop(request,minutes:minutes,expectedRevision:revision)
        }
    }

    @MainActor private func performFocusCountdownExtension(_ request:FocusCountdownExtensionIntent, _ minutes:Int)->Bool {
        guard workspace == .focus,!immersive,!quietWindow,!destinationEditorOpen,
              (FocusWorkspaceMode(rawValue:UserDefaults.standard.string(forKey:"workspace.mode") ?? "") ?? .focus) == .focus,
              !UserDefaults.standard.bool(forKey:"focus.quietWindow"),
              continuationRequest==nil,remainingRouteRequest==nil,
              UIApplication.shared.applicationState == .active else {return false}
        return store.extendCountdown(request,minutes:minutes)
    }

    private func requestRemainingRoute(_ displayed:FocusSession) {
        guard workspace == .focus,!immersive,!quietWindow,scenePhase == .active,
              !destinationEditorOpen,displayed==store.session,
              let snapshot=FocusRouteRemainingSnapshot(session:store.session,at:.now) else {return}
        remainingRouteRequest=RouteRemainingRequest(snapshot:snapshot,completed:store.currentCompletedRouteReceipt)
    }

    private func requestContinuation(_ request:FocusSession) {
        guard workspace == .focus,!immersive,continuationRequest == nil,
              request == store.session,request.canEditContinuationCue else {return}
        continuationRequest=request
    }

    private var focusPreparation:some View {
        VStack(alignment:.leading,spacing:5) {
            WindowlineFocusPreparation(session:store.session,task:store.selectedTask,accent:scene.accent,
                elaborate:elaborateMotion,onRoutine:{focusRoutine=true},arrival:store.arrivalSnapshot,
                onConfiguration:requestTimerConfiguration,onCustom:requestCustomDuration,
                onClearTask:{store.selectTask(nil)})
            if quickTimerRejected {
                Text("当前旅途已变化，未更改计时。").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }

    private var environmentCard:some View {
        EnvironmentControlsView(sound:sound,sceneKey:$sceneKey,useRainVideo:$useRainVideo,
            useBilibili:$useBilibili,rainVideoFilename:rainVideoFilename,bilibiliURL:bilibiliURL,
            compact:compact,elaborateMotion:elaborateMotion,quietWindow:quietWindow,
            automaticSleepWindow:automaticSleepWindow,manualSleepQuiet:sleepQuiet,
            quietBinding:quietBinding,stillBinding:stillBinding,immersive:immersive,importingVideo:importingVideo,
            onPresets:{presetLibrary=true},onImportVideo:requestLocalMovieImport,
            onRemoveVideo:requestLocalMovieRemoval,
            onImportCompanion:requestLocalMovieCompanion,onRemoveCompanion:requestLocalMovieCompanionRemoval,
            onBilibiliPicker:requestBilibiliPicker,showsTrainChoice:workspace == .focus)
    }

    private var bilibiliSelectionSnapshot:BilibiliPickerIntent.Snapshot {
        BilibiliPickerIntent.Snapshot(workspaceKey:workspace.rawValue,sceneKey:scene.rawValue,
            reference:bilibiliURL,localFilename:rainVideoFilename,usesLocal:useRainVideo,usesOnline:useBilibili,
            localPairRaw:moviePairRaw)
    }
    private var dynamicRainPicker:Bool {scene == .rain && !quietWindow && !stillScene && !immersive}
    private func requestBilibiliPicker() {
        guard !showBilibiliPicker,dynamicRainPicker,scenePhase == .active else {return}
        // Explicitly opening a different media editor supersedes an earlier
        // local picker that might be waiting in another window.
        cancelLocalMovieImport()
        movieFiles.revokeImportIntent()
        bilibiliPickerIntent=BilibiliPickerIntent(snapshot:bilibiliSelectionSnapshot)
        showBilibiliPicker=true
    }
    private func canApplyBilibiliPicker(_ intent:BilibiliPickerIntent)->Bool {
        intent.permits(active:bilibiliPickerIntent,current:bilibiliSelectionSnapshot,
            presented:showBilibiliPicker,dynamic:dynamicRainPicker,foreground:scenePhase == .active)
    }
    private func applyBilibiliPicker(_ reference:BilibiliVideoReference,intent:BilibiliPickerIntent)->Bool {
        guard canApplyBilibiliPicker(intent) else {return false}
        // Only this currently authorized explicit choice changes the original
        // shared media preference. Navigation or stale resolution never does.
        bilibiliURL=reference.webURL.absoluteString
        useRainVideo=false
        useBilibili=true
        return true
    }

    private var localMovieOwnerEligible:Bool {
        // The system file sheet can temporarily make this window inactive.
        // Only a true background transition or a changed visual owner revokes.
        dynamicRainPicker && scenePhase != .background &&
            UIApplication.shared.applicationState != .background
    }

    private func permitsLocalMovie(_ id:UUID,phase:LocalMovieImportIntent.Phase)->Bool {
        guard movieFiles.currentImportIntentID==id,let intent=localMovieImportIntent else {return false}
        return intent.permits(id:id,phase:phase,current:.capture(),eligible:localMovieOwnerEligible)
    }

    private func reconcileLocalMovieImport() {
        guard var intent=localMovieImportIntent else {return}
        if !intent.reconcile(activeID:movieFiles.currentImportIntentID,current:.capture(),eligible:localMovieOwnerEligible) {
            localMovieImportIntent=intent
            cancelLocalMovieImport(expectedID:intent.id)
        }
    }

    private func cancelLocalMovieImport(expectedID:UUID?=nil) {
        guard let intent=localMovieImportIntent,expectedID==nil || expectedID==intent.id else {return}
        localMovieImportIntent=nil
        movieFiles.releaseImportIntent(intent.id)
        if case .replace(let id)? = pendingLocalMovieAction,id==intent.id {pendingLocalMovieAction=nil}
        // Don't programmatically dismiss Files and guess its completion order.
        // Its token remains reserved until actual completion/cancellation, even
        // when the underlying intention was already revoked.
        // The existing file transaction removes only its uncommitted copy.
        // Keep the task handle until that same operation has actually unwound.
        localMovieImportTask?.cancel()
    }

    private func requestLocalMovieImport() {
        guard moviePairRaw.isEmpty else {videoImportError=LocalMovieFileTransaction.Failure.companionPresent.localizedDescription;return}
        guard !importingVideo,!showVideoImporter,localMoviePickerID==nil,localMovieImportTask==nil,
              pendingLocalMovieAction==nil,dynamicRainPicker,scenePhase == .active else {return}
        let snapshot=LocalMovieSelectionSnapshot.capture()
        guard snapshot.filename==rainVideoFilename,!snapshot.selectedSpaceQuietOrStill else {return}
        cancelLocalMovieImport()
        let replacing=RainVideoStorage.url(for:snapshot.filename) != nil
        let intent=LocalMovieImportIntent(snapshot:snapshot,replacing:replacing)
        localMovieImportIntent=intent
        movieFiles.claimImportIntent(intent.id)
        if replacing {pendingLocalMovieAction = .replace(intent.id)}
        else {presentLocalMoviePicker(id:intent.id)}
    }

    private func requestLocalMovieCompanion() {
        guard moviePairRaw.isEmpty,!importingVideo,!showVideoImporter,localMoviePickerID==nil,localMovieImportTask==nil,
              pendingLocalMovieAction==nil,dynamicRainPicker,scenePhase == .active,
              RainVideoStorage.url(for:rainVideoFilename) != nil else {return}
        let snapshot=LocalMovieSelectionSnapshot.capture()
        guard snapshot.filename==rainVideoFilename,snapshot.pairRaw.isEmpty,!snapshot.selectedSpaceQuietOrStill else {return}
        cancelLocalMovieImport()
        let intent=LocalMovieImportIntent(snapshot:snapshot,replacing:false,companion:true)
        localMovieImportIntent=intent
        movieFiles.claimImportIntent(intent.id)
        presentLocalMoviePicker(id:intent.id)
    }

    private func requestLocalMovieCompanionRemoval() {
        guard !importingVideo,!moviePairRaw.isEmpty,dynamicRainPicker,scenePhase == .active else {return}
        let snapshot=LocalMovieSelectionSnapshot.capture()
        guard snapshot.filename==rainVideoFilename,snapshot.pairRaw==moviePairRaw,
              !snapshot.selectedSpaceQuietOrStill else {return}
        cancelLocalMovieImport();movieFiles.revokeImportIntent()
        pendingLocalMovieAction = .removeCompanion(snapshot)
    }

    private func requestLocalMovieRemoval() {
        guard moviePairRaw.isEmpty else {videoImportError=LocalMovieFileTransaction.Failure.companionPresent.localizedDescription;return}
        guard !importingVideo,RainVideoStorage.url(for:rainVideoFilename) != nil else {return}
        cancelLocalMovieImport()
        movieFiles.revokeImportIntent()
        pendingLocalMovieAction = .remove(rainVideoFilename)
    }

    private func presentLocalMoviePicker(id:UUID) {
        guard localMoviePickerID==nil,permitsLocalMovie(id,phase:.picker) else {return}
        localMoviePickerID=id
        showVideoImporter=true
    }

    private func completeLocalMovieCancellation(pickerID:UUID?) {
        guard let id=pickerID,localMoviePickerID==id else {return}
        localMoviePickerID=nil
        cancelLocalMovieImport(expectedID:id)
    }

    private func completeLocalMoviePicker(_ result:Result<[URL],Error>,pickerID:UUID?) {
        guard let id=pickerID,localMoviePickerID==id else {return}
        localMoviePickerID=nil
        guard var intent=localMovieImportIntent,
              permitsLocalMovie(id,phase:.picker) else {
            cancelLocalMovieImport(expectedID:id);return
        }
        switch result {
        case .success(let urls):
            guard urls.count==1,let url=urls.first,
                  intent.beginCopy(id:intent.id,current:.capture(),eligible:localMovieOwnerEligible) else {
                cancelLocalMovieImport(expectedID:intent.id);return
            }
            localMovieImportIntent=intent
            let expected=intent.expected,removeConfirmed=intent.removeConfirmed,companion=intent.companion
            let originWorkspace=intent.snapshot.workspace
            localMovieImportTask=Task { @MainActor in
                defer {
                    if localMovieImportIntent?.id==id {localMovieImportIntent=nil}
                    movieFiles.releaseImportIntent(id)
                    localMovieImportTask=nil
                }
                do {
                    let warning:String?
                    if companion {
                        try await movieFiles.attachCompanion(from:url,expected:expected,
                            authorized:{_ in !Task.isCancelled && permitsLocalMovie(id,phase:.copy)}) {raw in
                            localMovieImportIntent=nil
                            movieFiles.releaseImportIntent(id)
                            // One atomic companion association. Do not change
                            // the original primary, framing or media choice.
                            moviePairRaw=raw
                        }
                        warning=nil
                    } else {
                        warning=try await movieFiles.replace(from:url,expected:expected,removeConfirmed:removeConfirmed,
                            authorized:{_ in !Task.isCancelled && permitsLocalMovie(id,phase:.copy)}) { filename in
                            // Commit the original AppStorage pointer before any
                            // explicitly authorized old-copy deletion.
                            localMovieImportIntent=nil
                            movieFiles.releaseImportIntent(id)
                            rainVideoFilename=filename
                            localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
                            useBilibili=false
                            useRainVideo=true
                        }
                    }
                    // Do not disturb a different workspace with a late alert.
                    if localMovieOwnerEligible,LocalMovieSelectionSnapshot.capture().workspace==originWorkspace {
                        videoImportError=warning
                    }
                } catch is CancellationError {
                    // Owner or selection changed: no alert in the new space.
                } catch {
                    if permitsLocalMovie(id,phase:.copy) {videoImportError=error.localizedDescription}
                }
            }
        case .failure(let error):
            let nsError=error as NSError
            if nsError.domain != NSCocoaErrorDomain || nsError.code != NSUserCancelledError {
                videoImportError=error.localizedDescription
            }
            cancelLocalMovieImport(expectedID:intent.id)
        }
    }

    private func confirmLocalMovieAction(_ action: PendingLocalMovieAction) {
        switch action {
        case .replace(let id):
            guard var intent=localMovieImportIntent,permitsLocalMovie(id,phase:.confirmation),
                  intent.confirm(id:id,current:.capture(),eligible:localMovieOwnerEligible) else {
                cancelLocalMovieImport(expectedID:id);return
            }
            localMovieImportIntent=intent
            presentLocalMoviePicker(id:id)
        case .removeCompanion(let snapshot):
            guard localMovieOwnerEligible,UIApplication.shared.applicationState == .active,
                  snapshot==LocalMovieSelectionSnapshot.capture(),
                  snapshot.filename==rainVideoFilename,snapshot.pairRaw==moviePairRaw else {
                if workspace.rawValue==snapshot.workspace {
                    videoImportError=LocalMovieFileTransaction.Failure.changedSelection.localizedDescription
                }
                return
            }
            do {
                videoImportError=try movieFiles.removeCompanion(expected:snapshot.filename,expectedRaw:snapshot.pairRaw) {moviePairRaw=""}
            } catch {videoImportError=error.localizedDescription}
        case .remove(let expected):
            do {
                try movieFiles.remove(expected: expected) {
                    rainVideoFilename = ""
                    useRainVideo = false
                }
            } catch { videoImportError = error.localizedDescription }
        }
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

    private var quickTimerOwnerIsCurrent:Bool {
        workspace == .focus && !immersive && scenePhase == .active
    }

    private func invalidateQuickTimerEditors() {
        pendingTimerConfiguration=nil
        pendingCustomConfiguration=nil
        customDurationPanel=false
        // Keep a mounted editor's identity until the actual dismissal
        // callback; a request that never mounted has no callback to await.
        if customDurationRequest?.mounted != true {customDurationRequest=nil}
    }

    private func requestCustomDuration(_ context:TimerQuickConfigurationContext) {
        guard quickTimerOwnerIsCurrent,customDurationRequest==nil,pendingTimerConfiguration==nil else {return}
        store.tick()
        guard context.durationRange != nil,
              context.matches(current:store.session,arrival:store.arrivalSnapshot) else {
            quickTimerRejected=true;return
        }
        quickTimerRejected=false
        customDurationRequest=CustomTimerDurationRequest(context:context)
        customDurationPanel=true
    }

    private func finishCustomDuration() {
        guard !customDurationPanel else {return}
        let submitted=pendingCustomConfiguration
        let request=customDurationRequest
        pendingCustomConfiguration=nil
        customDurationRequest=nil
        if let submitted,let request,submitted.context==request.context {
            requestTimerConfiguration(submitted)
        }
    }

    private func requestTimerConfiguration(_ intent:TimerQuickConfigurationIntent) {
        guard quickTimerOwnerIsCurrent else {return}
        let now=Date.now
        store.tick(now:now)
        guard intent.permits(current:store.session,arrival:store.arrivalSnapshot,confirmed:true,at:now) else {
            quickTimerRejected=true;return
        }
        quickTimerRejected=false
        if intent.requiresConfirmation {pendingTimerConfiguration=intent}
        else {applyTimerConfiguration(intent,confirmed:false,at:now)}
    }

    private func applyTimerConfiguration(_ intent:TimerQuickConfigurationIntent,confirmed:Bool,at now:Date = .now) {
        guard quickTimerOwnerIsCurrent else {return}
        let success=withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0):nil) {
            store.applyQuickTimerConfiguration(intent,confirmed:confirmed,at:now)
        }
        quickTimerRejected = !success
    }

}
