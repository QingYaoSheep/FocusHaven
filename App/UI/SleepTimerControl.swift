import SwiftUI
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

struct AmbientMixSheet:View {
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicType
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
                    let layout=dynamicType.isAccessibilitySize ?
                        AnyLayout(VStackLayout(alignment:.leading,spacing:4)):
                        AnyLayout(HStackLayout(spacing:8))
                    layout {
                        if let configuredLayer {
                            Text(configuredPrimaryTitle+" "+(setting.primaryShare ?? "未知"))
                            if !dynamicType.isAccessibilitySize {Spacer(minLength:4)}
                            Text(configuredLayer.title+" "+(setting.secondaryShare ?? "未知"))
                        } else {
                            Text("仅选择主音景 · "+configuredPrimaryTitle)
                        }
                    }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .accessibilityElement(children:.combine)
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
                .toolbar {ToolbarItem(placement:.confirmationAction) {Button("完成") {dismiss()}}}
        }.presentationDetents([.large])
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
            if await sound.validateMixerPreview(scene:scene),!Task.isCancelled,
               await sound.validateMixerSettingPreview(scene:scene,verify:{visual,stage in
                   await verifyMountedBlend(visual:visual,stage:stage)
               }),!Task.isCancelled {
                log.notice("mixer sheet verified playback and remains mounted")
            } else {previewBlendVisual=nil}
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
