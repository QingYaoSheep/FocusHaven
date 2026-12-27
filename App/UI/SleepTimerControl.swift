import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

struct SleepTimerControl: View {
    @Bindable var sound: AmbientSound
    let scene: AmbientScene
    @State private var customPanel = false
    @State private var exactPanel=false
    @State private var customRevision:UInt64?
    @State private var customRejected=false
    @State private var startRejected=false
    @AppStorage("ambient.customSleepMinutes") private var customMinutes = 30
    @Environment(\.scenePhase) private var phase
    @Environment(\.workspaceReadoutVisible) private var readoutVisible
    var body: some View {
        let observedRevision=sound.sleepScheduleRevision
        let displayedStop=sound.playbackControlIntent
        let presentation=SleepControlPresentation(intent:displayedStop,completed:sound.sleepCompletedAt != nil)
        Menu {
            if !displayedStop.includesSchedule {
                Section(displayedStop.action == .start ? "开始新的助眠定时":"为当前声音设置停声截止") {
                    ForEach([5, 10, 15, 30, 45, 60, 90, 120, 180], id: \.self) { minutes in
                        Button(displayedStop.action == .start ? "开始 \(minutes) 分钟助眠":"\(minutes) 分钟后停声") {
                            let draft=SleepRelativeStartDraft(revision:observedRevision,minutes:minutes)
                            if draft.resolvedDeadline(currentRevision:sound.sleepScheduleRevision,timer:sound.sleepTimer,now:.now) == nil {
                                startRejected=true
                            } else {_=sound.startSleepTimer(relative:draft,scene:scene)}
                        }
                    }
                    Button("自定义时长…", systemImage: "slider.horizontal.3") {
                        customRevision=observedRevision;customRejected=false;customPanel=true
                    }
                    Button("按具体时刻停止…",systemImage:"clock") {exactPanel=true}
                }
            } else if let endpoint=JourneyEndpoint.sleep(sound.sleepTimer) {
                Text(endpoint.label(relativeTo:.now))
                Text("仅取消定时后可重新设置")
            }
            Toggle("柔和起声 · 8 秒（下次新助眠）",isOn:$sound.gentleSleepOnsetEnabled)
            Picker("结束渐弱", selection: $sound.sleepFadeSeconds) {
                ForEach(AmbientSound.supportedSleepFades, id: \.self) { seconds in
                    Text(seconds == 0 ? "到时立即停止" : "\(seconds) 秒").tag(seconds)
                }
            }
            if let deadline=sound.sleepTimer.deadline {
                let title=sound.isAwaitingResume ? "仅取消定时（仍等待恢复）":
                    (sound.isPlaying ? "仅取消定时（继续环境音）":"仅取消定时")
                Button(title,systemImage:"timer") {
                    SleepControlActions.cancelOnly(sound,deadline:deadline,revision:observedRevision)
                }
            }
            if displayedStop.action != .start {
                Button(presentation.stopTitle,systemImage:"stop.fill",role:.destructive) {
                    _=SleepControlActions.stopNow(sound,intent:displayedStop)
                }
            }
        } label: {
            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:readoutVisible,foreground:phase == .active,
                                                           needsTime:sound.sleepTimer.isActive) {
                TimelineView(.periodic(from:.now,by:1)) { timeline in timerLabel(at:timeline.date) }
            } else {timerLabel(at:.now)}
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .accessibilityLabel("环境音助眠定时")
        .accessibilityHint("选择时间和渐弱方式，到时停止环境音")
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-settings") {
                customRevision=sound.sleepScheduleRevision;customRejected=false;customPanel=true
            }
            #endif
        }
        .alert("助眠定时已变化",isPresented:$startRejected) {
            Button("好",role:.cancel) {}
        } message: {Text("没有替换当前定时。请重新打开菜单，或仅取消当前定时后再设置。")}
        .sheet(isPresented:$exactPanel) {SleepExactCutoffSheet(sound:sound,scene:scene)}
        .sheet(isPresented: $customPanel) {
            NavigationStack {
                Form {
                    Section("时长") {
                        HStack(alignment: .firstTextBaseline) {
                            Text("\(min(180, max(1, customMinutes)))")
                                .font(.system(size: 42, weight: .light, design: .rounded)).monospacedDigit()
                            Text("分钟").foregroundStyle(.secondary)
                        }
                        Slider(value: Binding(get: { Double(min(180, max(1, customMinutes))) },
                                              set: { customMinutes = Int($0.rounded()) }),
                               in: 1...180, step: 1).tint(scene.accent).accessibilityLabel("自定义助眠分钟数")
                        Stepper("精确调整", value: Binding(get: { min(180, max(1, customMinutes)) },
                                                            set: { customMinutes = $0 }), in: 1...180)
                        if customRejected || sound.sleepTimer.isActive || customRevision != sound.sleepScheduleRevision {
                            Text("当前定时已变化，不会替换。请关闭后重新打开。")
                                .font(.caption).foregroundStyle(.red)
                        }
                    }
                    Section("结束方式") {
                        Picker("渐弱时长", selection: $sound.sleepFadeSeconds) {
                            ForEach(AmbientSound.supportedSleepFades, id: \.self) { seconds in
                                Text(seconds == 0 ? "立即停止" : "\(seconds) 秒").tag(seconds)
                            }
                        }
                        Text("仅停止静屿环境音，不暂停 Apple Music 或专注计时。")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("自定义助眠定时").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { customPanel = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(SleepControlPresentation(intent:sound.playbackControlIntent,
                                                        completed:sound.sleepCompletedAt != nil).timedStartTitle) {
                            guard let customRevision else {customRejected=true;return}
                            let draft=SleepRelativeStartDraft(revision:customRevision,minutes:SleepRoutine.clampedMinutes(customMinutes))
                            guard draft.resolvedDeadline(currentRevision:sound.sleepScheduleRevision,timer:sound.sleepTimer,now:.now) != nil else {
                                customRejected=true;return
                            }
                            if sound.startSleepTimer(relative:draft,scene:scene) {customPanel=false}
                        }.disabled(sound.sleepTimer.isActive || customRevision != sound.sleepScheduleRevision)
                    }
                }
            }.presentationDetents([.medium, .large])
        }
    }

    private func timerLabel(at date:Date)->some View {
        let seconds=sound.sleepTimer.remaining(at:date)
        return HStack(spacing:7) {
            Image(systemName:sound.sleepTimer.isActive ? "moon.zzz.fill":"moon.zzz")
            Text(sound.sleepTimer.isActive ? "助眠 · "+SleepRoutine.label(seconds:seconds):"助眠定时")
                .monospacedDigit().lineLimit(1)
            Image(systemName:"chevron.down").font(.caption2)
        }.font(.caption.weight(.medium)).padding(.horizontal,12).padding(.vertical,9)
            .foregroundStyle(sound.sleepTimer.isActive ? scene.accent:Color.white.opacity(0.8))
    }
}


/// Shared explicit one-shot editor used by the existing audio menu and
/// expanded night settings. Editing and cancelling do not affect any timer.
struct SleepExactCutoffSheet:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    @State private var draft:SleepExactCutoffDraft
    @State private var rejected=false
    @Environment(\.dismiss) private var dismiss

    init(sound:AmbientSound,scene:AmbientScene,revision:UInt64?=nil) {
        self.sound=sound;self.scene=scene
        _draft=State(initialValue:SleepExactCutoffDraft(revision:revision ?? sound.sleepScheduleRevision,
                                                        selected:SleepExactCutoffDraft.suggested(at:.now)))
    }
    var body:some View {
        NavigationStack {
            Form {
                Section("环境音停止时刻") {
                    DatePicker("当地日期与时间",selection:$draft.selected,
                               displayedComponents:[.date,.hourAndMinute])
                        .datePickerStyle(.compact)
                    Text("只能选现在起 1–180 分钟内的具体时间。跨午夜请选次日，不会自动顺延或重复。")
                        .font(.caption).foregroundStyle(.secondary)
                    if rejected || sound.sleepTimer.isActive {
                        Text(sound.sleepTimer.isActive ? "已有正在运行的定时，不会替换。" :
                             "这个时间已不在有效范围，或定时已经变化。请重新选择；若已有其他操作，请关闭后重新打开。")
                            .font(.caption).foregroundStyle(.red)
                    }
                }
                Section("本次结束方式") {
                    Text(sound.sleepFadeSeconds == 0 ? "在所选时刻立即停止环境音" : "按现有设置渐弱 \(sound.sleepFadeSeconds) 秒，并在所选时刻停止")
                    Text("开始后仅控制静屿环境音，不影响 Apple Music、专注计时或系统闹钟。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("按时刻开始助眠").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {Button("取消"){dismiss()}}
                ToolbarItem(placement:.confirmationAction) {
                    Button(SleepControlPresentation(intent:sound.playbackControlIntent,
                                                    completed:sound.sleepCompletedAt != nil).timedStartTitle) {
                        if sound.startSleepTimer(exact:draft,scene:scene) {dismiss()}
                        else {rejected=true}
                    }.disabled(sound.sleepTimer.isActive)
                }
            }
            .onChange(of:draft.selected) {_,_ in rejected=false}
            .tint(scene.accent)
        }.presentationDetents([.medium,.large])
    }
}


struct AmbientSourceControl: View {
    @Bindable var sound: AmbientSound
    let scene: AmbientScene
    // Sleep fullscreen supplies a stable native sheet owner so the
    // completion blackout never dismisses a user-opened mixer.
    var onOpenMixer:(()->Void)?=nil
    @State private var mixerPresented=false
    private var presentation:AmbientSourcePresentation {sound.sourcePresentation(visual:scene)}
    #if DEBUG
    @State private var didPreviewMixer=false
    #endif
    var body: some View {
        Menu {
            Button {
                sound.setSoundSource(nil,visual:scene)
            } label: {
                Label("跟随背景",systemImage:sound.overrideScene == nil ? "checkmark":"link")
            }
            ForEach(AmbientScene.allCases) { item in
                Button { sound.setSoundSource(item,visual:scene) } label: {
                    Label(item.title,systemImage:sound.overrideScene == item ? "checkmark":item.symbol)
                }
            }
            Divider()
            Button("双层混音…",systemImage:"slider.horizontal.3") {openMixer()}
        } label: {
            Label(presentation.stage == .idle && presentation.secondary == nil && sound.overrideScene == nil
                    ? "音景 · 跟随":presentation.menuTitle,systemImage:"waveform")
                .font(.caption.weight(.medium)).lineLimit(1).padding(.horizontal,11).padding(.vertical,9)
                .foregroundStyle(scene.accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
            .accessibilityLabel("环境声音来源")
            .accessibilityValue(presentation.summary)
            .sheet(isPresented:$mixerPresented) { AmbientMixSheet(sound:sound,scene:scene) }
            .onAppear {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--preview-mixer"), !didPreviewMixer {
                    didPreviewMixer=true
                    Task { @MainActor in
                        await Task.yield()
                        guard !Task.isCancelled else {return}
                        let log=Logger(subsystem:"com.focushaven.study",category:"MixerSmoke")
                        guard sound.prepareMixerPreview(scene:scene) else {
                            log.error("mixer source control could not prepare distinct silent sources");return
                        }
                        log.notice("mixer source control prepared distinct silent sources")
                        openMixer()
                    }
                }
                #endif
            }
    }
    private func openMixer() {
        if let onOpenMixer {onOpenMixer()} else {mixerPresented=true}
    }
}

/// A weak real native owner for each one-time audition sheet. A stale
/// dismissal/layout from another native view cannot relinquish a new owner.
@MainActor private final class MixerAuditionOwnerAnchor {
    private var id:UUID?
    private(set) weak var view:UIView?
    var registered=false
    func report(id:UUID,view:UIView?)->Bool {
        if let view {
            if self.id==id,self.view===view {return false}
            self.id=id;self.view=view
        } else {
            guard self.id==id else {return false}
            self.id=nil;self.view=nil
        }
        return true
    }
}
#if DEBUG && targetEnvironment(simulator)
/// Same mounted menu/action used by the actual sheet, never a separate
/// fixture-only control or direct gain setter.
@MainActor private final class MixerAuditionMount {
    static let shared=MixerAuditionMount()
    private struct Entry {
        let owner:UUID
        let request:AmbientSound.MixerAuditionRequest
        let choice:AmbientAuditionChoice
        weak var view:UIView?
        let action:@MainActor (AmbientAuditionChoice)->Bool
    }
    private var entries:[UUID:Entry]=[:]
    func observe(id:UUID,owner:UUID,request:AmbientSound.MixerAuditionRequest?,choice:AmbientAuditionChoice,
                 view:UIView?,action:@escaping @MainActor (AmbientAuditionChoice)->Bool) {
        if let request,let view {
            entries[id]=Entry(owner:owner,request:request,choice:choice,view:view,action:action)
        } else {entries[id]=nil}
    }
    func active(owner:UUID,request:AmbientSound.MixerAuditionRequest,choice:AmbientAuditionChoice)->Bool {
        guard entries.count==1,let entry=entries.values.first,entry.owner==owner,
              entry.request==request,entry.choice==choice,let view=entry.view,let window=view.window,
              window.windowScene?.activationState == .foregroundActive,
              view.bounds.width>=44,view.bounds.height>=44 else {return false}
        return window.bounds.contains(view.convert(view.bounds,to:window))
    }
    func mountedView(owner:UUID)->UIView? {
        guard entries.count==1,let entry=entries.values.first,entry.owner==owner else {return nil}
        return entry.view
    }
    func choose(_ choice:AmbientAuditionChoice,owner:UUID,request:AmbientSound.MixerAuditionRequest,
                current:AmbientAuditionChoice)->Bool {
        guard active(owner:owner,request:request,choice:current),let entry=entries.values.first else {return false}
        return entry.action(choice)
    }
}
#endif

struct AmbientMixSheet:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.scenePhase) private var auditionPhase
    @AppStorage("workspace.mode") private var auditionWorkspaceKey=FocusWorkspaceMode.focus.rawValue
    @State private var auditionOwner=UUID()
    @State private var auditionAnchor=MixerAuditionOwnerAnchor()
    @State private var originalAuditionWorkspace:FocusWorkspaceMode?
    @State private var originalAuditionVisual:AmbientScene?
    #if DEBUG && targetEnvironment(simulator)
    @Environment(StudyStore.self) private var auditionStudy:StudyStore?
    #endif
    private var auditionWorkspace:FocusWorkspaceMode {FocusWorkspaceMode(rawValue:auditionWorkspaceKey) ?? .focus}
    private func openAuditionOwner() {
        if originalAuditionWorkspace==nil {
            originalAuditionWorkspace=auditionWorkspace
            originalAuditionVisual=scene
        }
        guard originalAuditionWorkspace==auditionWorkspace,originalAuditionVisual==scene,
              auditionPhase != .background,let host=auditionAnchor.view,
              host.window?.windowScene?.activationState == .foregroundActive else {return}
        if sound.openMixerAudition(owner:auditionOwner,host:host,workspace:auditionWorkspace,visual:scene,
                                  newSheet:!auditionAnchor.registered) {
            auditionAnchor.registered=true
        }
    }
    private func chooseAudition(_ choice:AmbientAuditionChoice,request:AmbientSound.MixerAuditionRequest)->Bool {
        guard originalAuditionWorkspace==auditionWorkspace,originalAuditionVisual==scene,
              auditionAnchor.view?.window?.windowScene?.activationState == .foregroundActive,
              auditionPhase != .background,UIApplication.shared.applicationState == .active else {return false}
        return sound.selectMixerAudition(choice,request:request)
    }
    private var displayedVisual:AmbientScene {
        #if DEBUG
        return previewBlendVisual ?? scene
        #else
        return scene
        #endif
    }
    private var presentation:AmbientSourcePresentation {sound.sourcePresentation(visual:displayedVisual)}
    private var primary:AmbientScene? {presentation.primary}
    private var layer:AmbientScene? {presentation.secondary}
    // The top tiles remain the true current/held/next source presentation.
    // The slider row instead names its configured sources and shares.
    private var setting:AmbientBlendSetting {sound.blendSetting(visual:displayedVisual)}
    private var configuredLayer:AmbientScene? {setting.secondaryKey.flatMap(AmbientScene.init(rawValue:))}
    private var configuredPrimaryTitle:String {AmbientScene(rawValue:setting.primaryKey)?.title ?? "音源未确认"}
    #if DEBUG
    @State private var didValidateMixer=false
    // Read-only alternate visual argument for actual dual-player fixture.
    // No scene preference or playback setter uses this temporary value.
    @State private var previewBlendVisual:AmbientScene?
    @State private var renderedBlend:AmbientBlendSetting?
    @State private var renderedSources:AmbientSourcePresentation?
    #endif
    var body:some View {
        let displayedPlayback = sound.playbackControlIntent
        NavigationStack {
            Form {
                Section {
                    if sound.sourcePresentation(visual:scene).stage == .playing,
                       sound.sourcePresentation(visual:scene).secondary != nil {
                        auditionMenu
                    }
                    HStack(spacing:12) {
                        if let primary {mixTile(primary,role:"主音景")}
                        else {
                            VStack(spacing:8) {
                                Image(systemName:"waveform").font(.title2)
                                Text("音源未确认").font(.caption)
                            }.foregroundStyle(.secondary).frame(maxWidth:.infinity,minHeight:86)
                                .background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
                        }
                        Image(systemName:"plus").font(.callout.weight(.semibold)).foregroundStyle(.secondary)
                        if let layer {mixTile(layer,role:"叠加音景")}
                        else {
                            VStack(spacing:8) {
                                Image(systemName:"waveform.badge.plus").font(.title2)
                                Text("未叠加").font(.caption)
                            }.foregroundStyle(.secondary).frame(maxWidth:.infinity,minHeight:86)
                                .background(.thinMaterial,in:RoundedRectangle(cornerRadius:16))
                        }
                    }.listRowInsets(EdgeInsets(top:10,leading:12,bottom:10,trailing:12))
                    #if DEBUG
                    .onChange(of:presentation,initial:true) {_,actual in
                        if ProcessInfo.processInfo.arguments.contains("--preview-mixer") {renderedSources=actual}
                    }
                    #endif
                    Picker("主音景",selection:Binding<AmbientScene?>(get:{sound.overrideScene},set:{sound.setSoundSource($0,visual:scene)})) {
                        Text("跟随背景").tag(nil as AmbientScene?)
                        ForEach(AmbientScene.allCases) {item in Label(item.title,systemImage:item.symbol).tag(Optional(item))}
                    }
                    Picker("叠加音景",selection:Binding<AmbientScene?>(get:{sound.layerScene},set:{sound.setLayer($0)})) {
                        Text("无").tag(nil as AmbientScene?)
                        ForEach(AmbientScene.allCases) {item in Label(item.title,systemImage:item.symbol).tag(Optional(item))}
                    }
                    if sound.layerScene != nil && configuredLayer == nil {
                        Text("主音景和叠加音景相同，已自动去除重复声音。").font(.caption).foregroundStyle(.secondary)
                    }
                } header: {Text(presentation.stageTitle)} footer: {Text("两种声音来自离线自然实录，不需要联网。")}
                Section {
                    configuredBlendSummary
                        #if DEBUG
                        .onChange(of:setting,initial:true) {_,actual in
                            if ProcessInfo.processInfo.arguments.contains("--preview-mixer") {renderedBlend=actual}
                        }
                        #endif
                    Slider(value:$sound.blendFraction,in:0...1).tint(scene.accent)
                        .disabled(configuredLayer == nil).accessibilityLabel("叠加音景设定比例")
                        .accessibilityValue(setting.secondaryShare ?? "未选择叠加音景")
                } header: {Text("设定混音比例")} footer: {
                    Text(setting.explanation)
                }
                Section("设定总音量 · "+sound.masterLevel.percentageLabel) {
                    Slider(value:$sound.volume,in:0...1).tint(scene.accent)
                        .accessibilityLabel("环境音设定总音量").accessibilityValue(sound.masterLevel.percentageLabel)
                    Button {_ = sound.performPlaybackControl(displayedPlayback,scene:scene)} label: {
                        Label(displayedPlayback.action.label,
                              systemImage:displayedPlayback.action == .start ? "speaker.wave.2.fill":"speaker.slash.fill")
                    }
                    Text(sound.masterLevel.isZero ?
                         "音量设为0%不是停止操作，原播放请求和定时不变；不影响 Apple Music 或学习计时。" :
                         "助眠定时会同时渐弱并停止两种环境音，不影响 Apple Music 或学习计时。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle("双层音景").navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.confirmationAction) {Button("完成") {closeMixer()}}}
        }.presentationDetents([.large])
        .background(alignment:.topLeading) {
            NativeControlMountProbe(minimum:1) {id,view in
                guard auditionAnchor.report(id:id,view:view) else {return}
                // Native layout may precede SwiftUI appearance. The signal
                // uses the current weak anchor, not a retained old UIView.
                Task { @MainActor in
                    if auditionAnchor.view==nil {
                        sound.invalidateMixerAudition(owner:auditionOwner,relinquish:true)
                    } else {openAuditionOwner()}
                }
            }.frame(width:1,height:1).allowsHitTesting(false).accessibilityHidden(true)
        }
        .onAppear {openAuditionOwner()}
        .onDisappear {sound.invalidateMixerAudition(owner:auditionOwner,relinquish:true)}
        .onChange(of:auditionPhase) {_,phase in
            if phase == .active {openAuditionOwner()}
            else {sound.invalidateMixerAudition(owner:auditionOwner,relinquish:true)}
        }
        .onChange(of:auditionWorkspaceKey) {_,_ in
            sound.invalidateMixerAudition(owner:auditionOwner,relinquish:true)
        }
        .onChange(of:scene) {_,_ in sound.invalidateMixerAudition(owner:auditionOwner,relinquish:true)}
        #if DEBUG
        .onChange(of:presentation) {_,value in
            // Mounted real sheet must receive the actual source projection.
            // Separate service-side evidence verifies both real player IDs.
            if ProcessInfo.processInfo.arguments.contains("--preview-mixer"),
               value.stage == .playing,value.primary != nil,value.secondary != nil {
                Logger(subsystem:"com.focushaven.study",category:"MixerSmoke")
                    .notice("actual mixer sheet mounted current source presentation for both recordings")
            }
        }
        .task {
            guard ProcessInfo.processInfo.arguments.contains("--preview-mixer"),!didValidateMixer else {return}
            didValidateMixer=true
            let log=Logger(subsystem:"com.focushaven.study",category:"MixerSmoke")
            guard layer != nil,!sound.hasPlaybackRequest else {
                log.error("mixer sheet mounted without distinct silent sources");return
            }
            log.notice("mixer sheet mounted with distinct offline sources")
            #if targetEnvironment(simulator)
            if ProcessInfo.processInfo.arguments.contains("--mixer-audition-token") {
                await runAuditionCapture()
                return
            }
            #endif
            if await sound.validateMixerPreview(scene:scene),!Task.isCancelled,
               await sound.validateMixerSettingPreview(scene:scene,verify:{visual,stage in
                   await verifyMountedBlend(visual:visual,stage:stage)
               }),!Task.isCancelled {
                log.notice("mixer sheet verified playback and remains mounted")
            } else {previewBlendVisual=nil}
        }
        #endif
    }

    private func closeMixer() {
        sound.invalidateMixerAudition(owner:auditionOwner,relinquish:true)
        dismiss()
    }

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func runAuditionCapture() async {
        guard let bridge=PureControlsCaptureBridge(argument:"--mixer-audition-token",directoryPrefix:"mixer-audition-") else {return}
        let category="MixerAuditionSmoke",probe=MixerAuditionMount.shared
        let cabin=CabinToneSmoke.shared,musicProbe=DayTraceNativeSmoke.shared
        @MainActor func fail(_ message:String) {bridge.fail(message,category:category);sound.stop()}
        guard let store=auditionStudy,!sound.hasPlaybackRequest,!sound.sleepTimer.isActive,
              sound.mixerAuditionRequest(owner:auditionOwner)==nil,
              await bridge.wait(seconds:25,condition:{
                  musicProbe.musicID != nil && cabin.mounted?.aperture.portrait==true
              }),let music=musicProbe.musicID,let exterior=cabin.mounted,
              cabin.captureBaseline(tone:exterior.tone,landscape:false,perspective:exterior.perspective),
              bridge.publish("audition-idle") else {fail("silent setup or actual original exterior/music missing");return}
        store.resetTimer()
        guard store.startProgram(.classic,intention:"雨夜学习",taskSelection:.unlinked),
              let focusDeadline=store.session.deadline,store.session.isRunning else {fail("actual focus start missing");return}
        let focus=store.session,tasks=store.tasks,arrival=store.arrivalSnapshot,goal=store.focusIntention
        sound.startSleepTimer(minutes:30,scene:scene)
        guard await bridge.wait(seconds:20,condition:{sound.previewSleepControlAudio() != nil}),
              let original=sound.previewSleepControlAudio(),sound.sleepTimer.isActive,
              let deadline=sound.sleepTimer.deadline else {fail("actual two original AV players or sleep cutoff missing");return}
        let timer=sound.sleepTimer,revision=sound.sleepScheduleRevision,owner=auditionOwner
        let playback=sound.playbackControlIntent
        @MainActor func focusAndExteriorSame()->Bool {
            store.session==focus && store.session.deadline==focusDeadline && store.tasks==tasks &&
                store.arrivalSnapshot==arrival && store.focusIntention==goal &&
                musicProbe.musicID==music &&
                cabin.matches(tone:exterior.tone,aperture:exterior.aperture,landscape:false,perspective:exterior.perspective)
        }
        @MainActor func unchanged(_ choice:AmbientAuditionChoice)->Bool {
            focusAndExteriorSame() && sound.sleepTimer==timer && sound.sleepTimer.deadline==deadline &&
                sound.sleepScheduleRevision==revision && sound.playbackControlIntent==playback &&
                sound.previewMixerAuditionMatches(choice,original:original)
        }
        @MainActor func mounted(_ choice:AmbientAuditionChoice)->Bool {
            guard let request=sound.mixerAuditionRequest(owner:owner) else {return false}
            return probe.active(owner:owner,request:request,choice:choice) && unchanged(choice)
        }
        @MainActor func choose(_ wanted:AmbientAuditionChoice,from originalChoice:AmbientAuditionChoice)->Bool {
            guard let request=sound.mixerAuditionRequest(owner:owner) else {return false}
            return probe.choose(wanted,owner:owner,request:request,current:originalChoice)
        }
        guard await bridge.wait(seconds:20,condition:{mounted(.mixed)}),
              let old=sound.mixerAuditionRequest(owner:owner),bridge.publish("audition-dual"),
              choose(.primary,from:.mixed),
              await bridge.wait(seconds:12,condition:{mounted(.primary)}),
              !sound.selectMixerAudition(.secondary,request:old),unchanged(.primary),
              sound.mixerAuditionRequest(owner:UUID())==nil,bridge.publish("audition-primary-ready"),
              await bridge.wait(seconds:80,condition:{bridge.received("audition-primary-captured")}),
              mounted(.primary),bridge.publish("audition-primary-accepted"),
              choose(.secondary,from:.primary),
              await bridge.wait(seconds:12,condition:{mounted(.secondary)}),
              bridge.publish("audition-secondary"),
              choose(.mixed,from:.secondary),
              await bridge.wait(seconds:12,condition:{mounted(.mixed)}),
              bridge.publish("audition-original"),
              choose(.primary,from:.mixed),
              await bridge.wait(seconds:12,condition:{mounted(.primary)}),
              let stale=sound.mixerAuditionRequest(owner:owner),
              let view=probe.mountedView(owner:owner) else {
            fail("actual audition owner, real gain constraints, capture, switch or restoration failed");return
        }
        // The actual toolbar handler closes the native sheet. Verify the
        // original mounted menu loses its UIWindow, not just its request.
        // This bounded DEBUG task outlives the dismissed sheet task.
        Task { @MainActor in
            guard await bridge.wait(seconds:25,condition:{
                view.window==nil && unchanged(.mixed)
            }),sound.mixerAuditionRequest(owner:owner)==nil,
                  !sound.selectMixerAudition(.secondary,request:stale),
                  unchanged(.mixed),bridge.publish("audition-dismissed"),
                  sound.performPlaybackControl(playback,scene:scene),
                  sound.previewSleepControlStopped(),sound.auditionChoice == .mixed,
                  focusAndExteriorSame(),bridge.publish("audition-stopped"),
                  bridge.publish("audition-complete") else {
                fail("actual native dismissal did not restore both original gains, or original Stop failed");return
            }
        }
        closeMixer()
    }
    #endif

    /// Keep the configured blend row out of the large Form result builder.
    /// Source and share labels are unchanged; individual strings have
    /// concrete types before Text and adaptive layout construction.
    private var configuredBlendSummary:some View {
        let layout=dynamicType.isAccessibilitySize ?
            AnyLayout(VStackLayout(alignment:.leading,spacing:4)):
            AnyLayout(HStackLayout(spacing:8))
        let primaryTitle:String=configuredPrimaryTitle
        let primaryShare:String=setting.primaryShare ?? "未知"
        let secondaryShare:String=setting.secondaryShare ?? "未知"
        let primaryText:String=primaryTitle+" "+primaryShare
        let singleText:String="仅选择主音景 · "+primaryTitle
        return layout {
            if let configuredLayer {
                let secondaryText:String=configuredLayer.title+" "+secondaryShare
                Text(primaryText)
                if !dynamicType.isAccessibilitySize {Spacer(minLength:4)}
                Text(secondaryText)
            } else {
                Text(singleText)
            }
        }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            .accessibilityElement(children:.combine)
    }

    private var auditionMenu:some View {
        let selection=sound.mixerAuditionChoice(owner:auditionOwner)
        let request=sound.mixerAuditionRequest(owner:auditionOwner)
        return Menu {
            if let request {
                ForEach(AmbientAuditionChoice.allCases,id:\.rawValue) {choice in
                    Button {
                        _=chooseAudition(choice,request:request)
                    } label: {
                        if choice==selection {Label(choice.title,systemImage:"checkmark")}
                        else {Text(choice.title)}
                    }
                }
            }
        } label: {
            VStack(alignment:.leading,spacing:3) {
                HStack {
                    Label(selection == .mixed ? "临时试听":selection.title,systemImage:"ear")
                        .font(.subheadline.weight(.medium))
                    Spacer(minLength:4)
                    Image(systemName:"chevron.up.chevron.down").font(.caption2).foregroundStyle(.secondary)
                }
                Text(selection == .mixed ? "只听一层，不改变设定混音":"另一层暂时静音 · 可随时恢复原混音")
                    .font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth:.infinity,minHeight:44,alignment:.leading).contentShape(Rectangle())
        }.disabled(request==nil)
            .accessibilityLabel("临时试听")
            .accessibilityValue(selection.title)
            .accessibilityHint("保留原混音音量、助眠截止和播放请求；退出或开始渐弱即恢复")
            #if DEBUG && targetEnvironment(simulator)
            .background {
                if ProcessInfo.processInfo.arguments.contains("--mixer-audition-token") {
                    NativeControlMountProbe {id,view in
                        MixerAuditionMount.shared.observe(id:id,owner:auditionOwner,request:request,
                            choice:selection,view:view) {choice in
                                guard let request else {return false}
                                return chooseAudition(choice,request:request)
                            }
                    }.allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            #endif
    }

    #if DEBUG
    @MainActor private func verifyMountedBlend(visual:AmbientScene,stage:AmbientSourcePresentation.Stage) async ->Bool {
        previewBlendVisual=visual==scene ? nil:visual
        let actual=sound.sourcePresentation(visual:visual)
        let expected=sound.blendSetting(visual:visual)
        guard actual.stage==stage else {return false}
        switch stage {
        case .playing:
            guard expected.relation == .playingDifferent,expected.primaryKey != actual.primaryKey else {return false}
        case .awaitingResume:
            guard expected.relation == .pending,expected.primaryKey != actual.primaryKey else {return false}
        case .idle:
            guard expected.relation == .nextPlayback else {return false}
        }
        for _ in 0..<40 {
            if renderedBlend==expected,renderedSources==actual,displayedVisual==visual,
               sound.sourcePresentation(visual:visual)==actual,sound.blendSetting(visual:visual)==expected {
                return true
            }
            do {try await Task.sleep(for:.milliseconds(100))} catch {return false}
        }
        return false
    }
    #endif
    private func mixTile(_ item:AmbientScene,role:String)->some View {
        VStack(spacing:5) {
            Image(systemName:item.symbol).font(.title2).foregroundStyle(item.accent)
            Text(item.title).font(.subheadline.weight(.semibold))
            Text(role).font(.caption2).foregroundStyle(.secondary)
        }.frame(maxWidth:.infinity,minHeight:86)
            .background(item.accent.opacity(0.12),in:RoundedRectangle(cornerRadius:16))
            .overlay {RoundedRectangle(cornerRadius:16).strokeBorder(item.accent.opacity(0.24),lineWidth:1)}
            .accessibilityElement(children:.combine)
    }
}
