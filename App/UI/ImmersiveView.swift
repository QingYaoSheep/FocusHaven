import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

#if DEBUG && targetEnvironment(simulator)
/// Instance-scoped evidence of the actual dock lifecycle, never a new product
/// state. The stable token belongs to this mounted modifier, not its parent.
struct PreviewVisibleDockMount: ViewModifier {
    @State private var id=UUID()
    let report:(UUID,Bool)->Void

    func body(content:Content)->some View {
        content.onAppear {report(id,true)}
            .onDisappear {report(id,false)}
    }
}
#endif

/// A responsive, distraction-free timer. Online video remains an interactive official player;
/// controls never cover its playback chrome. Native and local backgrounds stay edge-to-edge.
struct ImmersiveView: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    let presets:ScenePresetStore
    let onPrepareSleep:(FocusArrivalSnapshot)->Void
    let onPrepareDestination:(FocusDestinationNavigationIntent)->Void
    @State private var presetLibrary=false
    // This previously lived inside the responsive dock. A rotation, plan
    // reflow or keyboard resize must not replace an in-progress draft.
    @State private var continuationRequest:FocusSession?
    // Fixed device idiom, never a changing orientation/size class. The
    // native phone full-screen editor supports true rotation; iPad keeps
    // the existing medium/large sheet for a short note.
    private var continuationUsesFullScreen:Bool {UIDevice.current.userInterfaceIdiom == .phone}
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
    #if DEBUG && targetEnvironment(simulator)
    @State private var pureFocusMounted:FocusPureControlIntent.Action?
    // ViewThatFits measures/replaces more than one real dock candidate.
    // A different candidate's disappearance must not erase the live one.
    @State private var previewFocusDockIDs=Set<UUID>()
    private var previewFocusDockMounted:Bool {!previewFocusDockIDs.isEmpty}
    @State private var previewToolbarStress=false
    @State private var previewContinuationPlanBaseline:[Bool]?
    @State private var previewContinuationEditorVerified=false
    #endif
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
        #if DEBUG && targetEnvironment(simulator)
        .task {await runPureFocusCapture()}
        #endif
        .sheet(isPresented:$presetLibrary) {
            ScenePresetSheet(presets:presets,sound:sound,scene:scene,workspace:.focus)
        }
        .sheet(isPresented:Binding(get:{!continuationUsesFullScreen && continuationRequest != nil},
                                   set:{if !$0 && !continuationUsesFullScreen {continuationRequest=nil}}),
               onDismiss:continuationDidDismiss) {
            continuationEditor.presentationDetents([.medium,.large])
        }
        .background {
            if continuationUsesFullScreen {
                PhoneContinuationPresentation(request:continuationRequest,onSave:{store.updateContinuationCue($0,ifUnchanged:$1)},
                    onVerified:continuationEditorDidVerify,onDismiss:{
                        continuationRequest=nil
                        continuationDidDismiss()
                    }).frame(width:0,height:0).accessibilityHidden(true)
            }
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
                #if targetEnvironment(simulator)
                Task { @MainActor in
                    if let bridge=PureControlsCaptureBridge() {_=bridge.publish("focus-clean-stage")}
                }
                #endif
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

    private var toolbarStressCategory:String? {
        #if DEBUG && targetEnvironment(simulator)
        return previewToolbarStress ? "FocusStageSmoke":nil
        #else
        return nil
        #endif
    }
    private func header(wide:Bool) -> some View {
        WindowlineImmersiveToolbar(stressCategory:toolbarStressCategory) {
            Button {dismiss()} label: {
                Image(systemName:"arrow.down.right.and.arrow.up.left").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
            }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel("退出沉浸模式")
        } center: {
            if showChrome {scenePicker} else {sceneTitle}
        } trailing: {
            HStack(spacing:5) {
                if showChrome {
                    Button {togglePlan(wide:wide)} label: {
                        Image(systemName:"list.bullet.clipboard").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
                            .foregroundStyle((wide ? widePlanVisible:compactPlanVisible) ? scene.accent:.white)
                    }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
                        .accessibilityLabel((wide ? widePlanVisible:compactPlanVisible) ? "隐藏学习计划":"显示学习计划")
                }
                if !showChrome,let intent=FocusPureControlIntent(session:store.session) {
                    pureFocusAction(intent)
                }
                if showChrome || quiet {QuietWindowButton(enabled:$quiet,accent:scene.accent)}
                Button {
                    withAnimation(elaborateMotion ? .spring(response:0.40,dampingFraction:1.0):nil) {showChrome.toggle()}
                } label: {
                    Image(systemName:showChrome ? "eye.slash":"eye").font(.system(size:18,weight:.medium)).frame(width:44,height:44)
                        .contentTransition(elaborateMotion ? .symbolEffect(.replace):.identity)
                }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle()).accessibilityLabel(showChrome ? "开启纯净模式":"显示计时和声音控件")
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        // The actual toolbar alone receives AX5 and a constrained real
        // width. The ordinary image and live readout remain separate.
        .environment(\.dynamicTypeSize,previewToolbarStress ? .accessibility5:dynamicType)
        .frame(width:previewToolbarStress ? 220:nil)
        #endif
    }

    private func pureFocusAction(_ intent:FocusPureControlIntent)->some View {
        Button {store.performPureControl(intent)} label: {
            Image(systemName:intent.action == .pause ? "pause.fill":"play.fill")
                .font(.system(size:18,weight:.semibold)).frame(width:44,height:44)
                .foregroundStyle(scene.accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Circle())
            .accessibilityLabel(intent.action == .pause ? "暂停当前计时":"继续当前计时")
            .accessibilityHint("保留当前旅途与音景")
            #if DEBUG && targetEnvironment(simulator)
            .task(id:intent.action) {
                if PureControlsCaptureBridge.requested {pureFocusMounted=intent.action}
            }
            .onDisappear {pureFocusMounted=nil}
            #endif
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func runPureFocusCapture() async {
        guard ProcessInfo.processInfo.arguments.contains("--preview-clean-stage"),
              let bridge=PureControlsCaptureBridge() else {return}
        let category="FocusStageSmoke"
        let log=Logger(subsystem:"com.focushaven.study",category:category)
        // Capture only after the actual normal dock and running Pause are
        // mounted; a disappearing ViewThatFits candidate cannot clear another
        // instance's evidence. The same real session must survive the host ack.
        guard await bridge.wait(seconds:60,condition:{
            showChrome && previewFocusDockMounted && store.session.isRunning &&
                FocusPureControlIntent(session:store.session)?.action == .pause &&
                bridge.received("focus-clean-stage") && bridge.received("focus-clean-cabin") &&
                bridge.received("focus-visible-clock") && bridge.received("focus-covered-clock")
        }) else {
            log.error("normal focus readiness: chrome=\(showChrome) docks=\(previewFocusDockIDs.count) running=\(store.session.isRunning)")
            bridge.fail("original actual focus dock or running Pause did not mount",category:category);return
        }
        let original=store.session
        let originalScene=sceneKey,originalQuiet=quiet,originalStill=still
        guard bridge.publish("focus-original-ready"),
              await bridge.wait(seconds:240,condition:{bridge.received("original-captured")}) else {
            bridge.fail("original focus screenshot acknowledgment missing",category:category);return
        }
        guard showChrome,previewFocusDockMounted,store.session==original,store.session.isRunning,
              FocusPureControlIntent(session:store.session)?.action == .pause,
              sceneKey==originalScene,quiet==originalQuiet,still==originalStill else {
            log.error("normal focus ack: chrome=\(showChrome) docks=\(previewFocusDockIDs.count) running=\(store.session.isRunning) sameSession=\(store.session==original)")
            bridge.fail("original focus screenshot did not preserve mounted dock and actual session",category:category);return
        }
        log.notice("original focus screenshot acknowledged with live dock and same actual running session")
        guard bridge.publish("focus-original-accepted") else {
            bridge.fail("could not preserve actual original focus evidence",category:category);return
        }
        guard sound.prepareMixerPreview(scene:scene) else {
            bridge.fail("distinct original mixer fixture unavailable",category:category);return
        }
        sound.startSleepTimer(minutes:30,scene:scene)
        guard await bridge.wait(seconds:20,condition:{sound.previewSleepControlAudio() != nil}),
              let audio=sound.previewSleepControlAudio(),sound.sleepTimer.isActive,
              store.session==original else {
            bridge.fail("independent real sleep and audio setup missing",category:category);return
        }
        let sleep=sound.sleepTimer
        func unaffected()->Bool {
            sound.sleepTimer==sleep && sound.previewSleepControlAudio()==audio &&
                sceneKey==originalScene && quiet==originalQuiet && still==originalStill
        }
        showChrome=false
        guard await bridge.wait(seconds:25,condition:{
            !showChrome && !previewFocusDockMounted && pureFocusMounted == .pause
        }),store.session==original,unaffected(),
              let pause=FocusPureControlIntent(session:store.session),pause.action == .pause else {
            bridge.fail("actual hidden focus pause action missing",category:category);return
        }
        let pausedAt=Date.now
        var paused=original
        paused.pause(at:pausedAt)
        guard store.performPureControl(pause,at:pausedAt),store.session==paused,!paused.isRunning,
              !paused.finishedCountdown,paused.elapsed>0,unaffected(),
              await bridge.wait(seconds:25,condition:{
                  pureFocusMounted == .resume && !previewFocusDockMounted && !showChrome &&
                      bridge.received("focus-paused-readout")
              }),bridge.publish("pure-ready") else {
            bridge.fail("actual hidden focus pause or resume action invalid",category:category);return
        }
        log.notice("pure focus actual hidden dock and mounted resume reflect exact real pause")
        guard await bridge.wait(seconds:120,condition:{bridge.received("pure-captured")}),
              store.session==paused,unaffected(),!showChrome,!previewFocusDockMounted,
              pureFocusMounted == .resume else {
            bridge.fail("pure focus screenshot did not preserve real paused stage",category:category);return
        }
        if ProcessInfo.processInfo.arguments.contains("--pure-toolbar-stress") {
            previewToolbarStress=true
            guard await bridge.wait(seconds:25,condition:{
                bridge.received("toolbar-stress-layout") && pureFocusMounted == .resume &&
                    !previewFocusDockMounted && !showChrome
            }),store.session==paused,unaffected(),bridge.publish("stress-ready"),
                  await bridge.wait(seconds:120,condition:{bridge.received("stress-captured")}),
                  previewToolbarStress,pureFocusMounted == .resume,store.session==paused,unaffected() else {
                bridge.fail("focus AX5 narrow toolbar capture was not real paused stage",category:category);return
            }
            previewToolbarStress=false
            guard await bridge.wait(seconds:25,condition:{pureFocusMounted == .resume && !showChrome}),
                  store.session==paused,unaffected() else {
                bridge.fail("focus normal size did not preserve paused stage",category:category);return
            }
            log.notice("pure focus AX5 constrained toolbar screenshot acknowledged without changing real paused session")
            guard bridge.publish("focus-stress-accepted") else {
                bridge.fail("could not preserve actual focus AX5 evidence",category:category);return
            }
        }
        guard let resume=FocusPureControlIntent(session:store.session),resume.action == .resume else {
            bridge.fail("actual pure focus resume intent absent",category:category);return
        }
        let resumedAt=Date.now
        var resumed=paused
        resumed.start(at:resumedAt)
        guard store.performPureControl(resume,at:resumedAt),store.session==resumed,
              resumed.isRunning,unaffected(),
              await bridge.wait(seconds:25,condition:{
                  pureFocusMounted == .pause && !showChrome &&
                      bridge.received("calm-focus-\(resumedAt.timeIntervalSinceReferenceDate)")
              }) else {
            bridge.fail("actual pure focus resume changed timer or independent night",category:category);return
        }
        showChrome=true
        guard await bridge.wait(seconds:25,condition:{previewFocusDockMounted && pureFocusMounted==nil}),
              store.session==resumed,unaffected() else {
            bridge.fail("restoring original focus controls changed state",category:category);return
        }
        log.notice("pure focus actual pause and resume kept independent sleep audio scene and restored normal dock")
        guard bridge.publish("focus-resume-accepted"),bridge.publish("complete") else {
            bridge.fail("could not preserve actual restored focus evidence",category:category);return
        }
    }
    #endif

    @ViewBuilder private var continuationEditor:some View {
        if let request=continuationRequest {
            FocusContinuationEditor(request:request,onSave:{store.updateContinuationCue($0,ifUnchanged:$1)})
                #if DEBUG && targetEnvironment(simulator)
                .previewResize(onVerified:{previewContinuationEditorVerified=true})
                #endif
        }
    }

    private func continuationEditorDidVerify() {
        #if DEBUG && targetEnvironment(simulator)
        previewContinuationEditorVerified=true
        #endif
    }

    private func continuationDidDismiss() {
        #if DEBUG && targetEnvironment(simulator)
        if previewContinuationEditorVerified,
           previewContinuationPlanBaseline == [showChrome,widePlanVisible,compactPlanVisible,soundDetails] {
            store.previewContinuationModalVerified=true
        }
        #endif
    }

    private func requestContinuation(_ request:FocusSession) {
        guard showChrome,continuationRequest == nil,request == store.session,
              request.canEditContinuationCue else {return}
        continuationRequest=request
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
            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
            .lineLimit(dynamicType.isAccessibilitySize ? 3:2)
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
                    bilibiliRain:{useRainVideo=false;useBilibili=true;selectScene(.rain)},showsTrainChoice:true,
                    visualOnlyMenu:VisualOnlyWindowMenu(sound:sound,sceneKey:$sceneKey,owner:.focus))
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
            tight:tight,contextVisible:showChrome,immersiveSurface:true,onPrepareDestination:{intent in
                guard showChrome,!presetLibrary,continuationRequest==nil else {return}
                onPrepareDestination(intent)
            })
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
        #if DEBUG && targetEnvironment(simulator)
        .modifier(PreviewVisibleDockMount { id, mounted in
            guard PureControlsCaptureBridge.requested else {return}
            if mounted {previewFocusDockIDs.insert(id)}
            else {previewFocusDockIDs.remove(id)}
        })
        #endif
    }

    private var focusDockContents:some View {
        let displayedPlayback = sound.playbackControlIntent
        return VStack(spacing:8) {
            WindowlineFocusActions(session:store.session,accent:scene.accent,elaborate:elaborateMotion,
                onPrimary:{store.performPrimaryControl($0)},onReset:{store.resetTimer(ifUnchanged:$0,confirmed:$1)},onSkipRest:{store.performRestSkip($0)},
                onAdvanceStop:{store.endStopoverEarly(ifUnchanged:$0,confirmed:$1)},
                onEditContinuation:requestContinuation,
                onContinuationMounted:{ displayed in
                    #if DEBUG
                    store.reportPreviewContinuationMounted(displayed)
                    #if targetEnvironment(simulator)
                    if ProcessInfo.processInfo.arguments.contains("--preview-continuation-resize"),
                       previewContinuationPlanBaseline == nil,displayed == store.session,
                       displayed.canEditContinuationCue,displayed.finishedCountdown,
                       displayed.activeRoute?.segmentIndex == 0 {
                        previewContinuationPlanBaseline=[showChrome,widePlanVisible,compactPlanVisible,soundDetails]
                        Task { @MainActor in
                            await Task.yield()
                            guard !Task.isCancelled else {return}
                            requestContinuation(displayed)
                        }
                    }
                    #endif
                    #endif
                })
            HStack(spacing:8) {
                Button {_ = sound.performPlaybackControl(displayedPlayback,scene:scene)} label: {
                    Image(systemName:displayedPlayback.action == .cancelResume ? "speaker.badge.exclamationmark" :
                            (displayedPlayback.action == .stop ? "speaker.wave.2.fill":"speaker.slash.fill"))
                        .frame(width:44,height:44)
                }.buttonStyle(.glass).accessibilityLabel(displayedPlayback.action.label)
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
                    Slider(value:$sound.volume).tint(scene.accent)
                        .accessibilityLabel("环境音设定音量").accessibilityValue(sound.masterLevel.percentageLabel)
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


/// A real full-window UIKit presentation for the phone's native draft
/// editor. The previous nested SwiftUI cover exposed an inner adapted
/// controller whose mask was not the scene's effective orientation mask.
/// Hold one hosting controller and one original request until real dismissal.
@MainActor private final class PhoneContinuationHost:UIHostingController<AnyView> {
    override var supportedInterfaceOrientations:UIInterfaceOrientationMask {.allButUpsideDown}
    override var shouldAutorotate:Bool {true}
}

@MainActor private final class PhoneContinuationPresenter:UIViewController {
    private var request:FocusSession?
    private var hosted:PhoneContinuationHost?
    private var closing=false
    private var onSave:((String?,FocusSession)->Bool)?
    private var onVerified:(()->Void)?
    private var onDismiss:(()->Void)?

    override func loadView() {
        view=UIView(frame:.zero)
        view.backgroundColor = .clear
        view.isUserInteractionEnabled=false
    }

    override func viewDidAppear(_ animated:Bool) {
        super.viewDidAppear(animated)
        reconcile()
    }

    func update(request:FocusSession?,onSave:@escaping (String?,FocusSession)->Bool,
                onVerified:@escaping ()->Void,onDismiss:@escaping ()->Void) {
        self.request=request;self.onSave=onSave;self.onVerified=onVerified;self.onDismiss=onDismiss
        // Avoid UIKit presentation while SwiftUI is updating this anchor.
        // Reconcile the latest value, never a captured obsolete request.
        Task { @MainActor [weak self] in
            await Task.yield()
            self?.reconcile()
        }
    }

    private func reconcile() {
        if request==nil {
            if hosted != nil {close()}
            return
        }
        guard hosted==nil,!closing,let request,onSave != nil,
              let anchor=viewIfLoaded,let window=anchor.window,
              var presenter=window.rootViewController else {return}
        while let next=presenter.presentedViewController {presenter=next}
        guard let visible=presenter.viewIfLoaded,visible.window===window,
              anchor.isDescendant(of:visible),!presenter.isBeingDismissed else {return}
        if presenter.isBeingPresented,let transition=presenter.transitionCoordinator {
            transition.animate(alongsideTransition:nil) { [weak self] _ in
                Task { @MainActor in self?.reconcile() }
            }
            return
        }
        let editor=FocusContinuationEditor(request:request,onSave:{ [weak self] text,snapshot in
            guard let self,self.request==snapshot,!self.closing,self.hosted != nil,
                  let action=self.onSave else {return false}
            return action(text,snapshot)
        },onClose:{ [weak self] in self?.close() })
        #if DEBUG && targetEnvironment(simulator)
        let content=AnyView(editor.previewResize(onVerified:{ [weak self] in self?.onVerified?() }))
        #else
        let content=AnyView(editor)
        #endif
        let controller=PhoneContinuationHost(rootView:content)
        controller.modalPresentationStyle = .fullScreen
        // Match the existing Dashboard's explicit dark appearance; native
        // UIKit presentation does not necessarily inherit SwiftUI's scheme.
        controller.overrideUserInterfaceStyle = .dark
        // Actual visible presentation, native form/keyboard, same request.
        // No system orientation lock or forced change in the user build.
        hosted=controller
        presenter.present(controller,animated:true)
    }

    private func close() {
        guard let controller=hosted,!closing else {return}
        closing=true
        controller.dismiss(animated:true) { [weak self,weak controller] in
            Task { @MainActor in
                guard let self,let controller,self.hosted===controller else {return}
                self.hosted=nil;self.request=nil;self.closing=false
                self.onDismiss?()
            }
        }
    }

    func abandon() {
        request=nil;onSave=nil;onVerified=nil;onDismiss=nil
        if hosted != nil {close()}
    }
}

@MainActor private struct PhoneContinuationPresentation:UIViewControllerRepresentable {
    let request:FocusSession?
    let onSave:(String?,FocusSession)->Bool
    let onVerified:()->Void
    let onDismiss:()->Void

    func makeUIViewController(context:Context)->PhoneContinuationPresenter {
        PhoneContinuationPresenter()
    }
    func updateUIViewController(_ controller:PhoneContinuationPresenter,context:Context) {
        controller.update(request:request,onSave:onSave,onVerified:onVerified,onDismiss:onDismiss)
    }
    static func dismantleUIViewController(_ controller:PhoneContinuationPresenter,coordinator:()) {
        controller.abandon()
    }
}
