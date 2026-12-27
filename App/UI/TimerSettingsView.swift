import SwiftUI
import UIKit
import UserNotifications

struct TimerSettings: View {
    var store: StudyStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft:TimerSettingsDraft
    @State private var openedSession:FocusSession
    @State private var openedArrival:FocusArrivalSnapshot?
    @State private var pendingSave:TimerSettingsSaveIntent?
    @State private var saveRejected=false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    init(store:StudyStore) {
        self.store=store
        _draft=State(initialValue:TimerSettingsDraft(session:store.session))
        _openedSession=State(initialValue:store.session)
        _openedArrival=State(initialValue:store.arrivalSnapshot)
    }
    @AppStorage("focus.dailyGoalMinutes") private var goalMinutes = 120
    @AppStorage("appearance.panelFrost") private var panelFrost = 0.42
    @AppStorage("appearance.sceneDim") private var sceneDim = 0.05
    @AppStorage("appearance.photoScenes") private var photoScenes = true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos = true
    @AppStorage("appearance.hdScenes") private var hdScenes = true
    @AppStorage("appearance.economyRendering") private var economyRendering = false
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion = true
    @AppStorage("appearance.trainJourney") private var trainJourney=true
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
                    Toggle("列车窗景与竖直旅途",isOn:$trainJourney)
                    Text("专注雨林显示原创车厢、窗外原动态背景；旅程计时样式采用侧边真实站点。关闭回到原景；静听、其他场景和官方视频保持各自模式。")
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
                Section {
                    Text(saveDescription).font(.caption).foregroundStyle(.secondary)
                    if saveRejected {
                        Text("当前旅途或设置已变化，未修改计时。")
                            .font(.caption.weight(.medium)).foregroundStyle(.orange)
                    }
                }
            }.navigationTitle("计时设置")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("保存") {requestSave()}
                    }
                }
                .task {await store.refreshNotificationSettings()}
                .confirmationDialog("应用时长并重置当前计时？",
                    isPresented:Binding(get:{pendingSave != nil},set:{if !$0 {pendingSave=nil}}),
                    titleVisibility:.visible,presenting:pendingSave) {intent in
                        Button("应用并重置",role:.destructive) {apply(intent,confirmed:true)}
                        Button("取消",role:.cancel) {pendingSave=nil}
                    } message:{intent in
                        if !intent.opened.isRunning,
                           intent.opened.finishedCountdown || intent.openedArrival != nil {
                            Text("当前阶段已自然结束。应用将重置当前显示，已记录的真实专注时间仍保留；只修改本次选定的计时参数。")
                        } else {
                            Text(FocusResetIntent(session:intent.opened).message+" 修改只应用本次明确编辑的计时参数。")
                        }
                    }
                .onChange(of:scenePhase) {_,value in
                    if value == .background {pendingSave=nil}
                }
        }
    }

    private var displayedIntent:TimerSettingsSaveIntent {
        TimerSettingsSaveIntent(opened:openedSession,openedArrival:openedArrival,edited:draft)
    }

    private var saveDescription:String {
        let intent=displayedIntent
        if !intent.hasEdits {return "未修改计时参数，保存不会重置计时；外观等设置单独生效。"}
        switch intent.resolution(current:store.session,arrival:store.arrivalSnapshot,at:.now) {
        case .unchanged:return "已是本次选择的设置，不重置计时。"
        case .stale:return "当前旅途或计时参数已变化，请重新打开设置后修改。"
        case .apply(_,let reset,let confirmation):
            if !reset {return "只修改所选衔接规则，保留当前真实计时。"}
            return confirmation ? "应用前需确认重置当前计时；已实际记录的专注时间保留。":
                "更改时长或组轮数会重置当前空闲计时。"
        }
    }

    private func requestSave() {
        let intent=displayedIntent
        guard scenePhase == .active else {return}
        if !intent.hasEdits {dismiss();return}
        let now=Date.now
        store.tick(now:now)
        switch intent.resolution(current:store.session,arrival:store.arrivalSnapshot,at:now) {
        case .stale:saveRejected=true
        case .unchanged:apply(intent,confirmed:false,at:now)
        case .apply(_,_,let confirmation):
            saveRejected=false
            if confirmation {pendingSave=intent}
            else {apply(intent,confirmed:false,at:now)}
        }
    }

    private func apply(_ intent:TimerSettingsSaveIntent,confirmed:Bool,at now:Date = .now) {
        pendingSave=nil
        guard scenePhase == .active,intent==displayedIntent,
              store.applyTimerSettings(intent,confirmed:confirmed,at:now) else {
            saveRejected=true;return
        }
        dismiss()
    }
}

enum TimerDurationEditorPurpose:Equatable {
    case currentConfiguration,departureDraft
}

#if DEBUG && targetEnvironment(simulator)
enum RoutineDurationSmokeChoice:Equatable {
    case apply(Int),cancelAfterEdit(Int)
    var target:Int {
        switch self {case .apply(let value),.cancelAfterEdit(let value):return value}
    }
}
#endif

struct TimerDurationEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var minutes:Int
    let range:ClosedRange<Int>
    let purpose:TimerDurationEditorPurpose
    let save:(Int)->Void
    #if DEBUG && targetEnvironment(simulator)
    @State private var renderedSmokeMinutes:Int?
    @State private var didVerifySmoke=false
    @Environment(\.scenePhase) private var smokePhase
    private var smokeChoice:RoutineDurationSmokeChoice?
    private var smokeVerified:(@MainActor (RoutineDurationSmokeChoice)->Void)?
    func previewDepartureChoice(_ choice:RoutineDurationSmokeChoice?,
                                verified:@escaping @MainActor (RoutineDurationSmokeChoice)->Void)->Self {
        var copy=self;copy.smokeChoice=choice;copy.smokeVerified=verified;return copy
    }
    #endif
    init(minutes:Int,range:ClosedRange<Int>,purpose:TimerDurationEditorPurpose = .currentConfiguration,
         save:@escaping (Int)->Void) {
        self.range=range;self.purpose=purpose;self.save=save
        _minutes=State(initialValue:min(range.upperBound,max(range.lowerBound,minutes)))
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("计时长度") {
                    HStack(alignment:.firstTextBaseline) {
                        Text("\(minutes)").font(.system(size:42,weight:.light,design:.rounded)).monospacedDigit()
                            #if DEBUG && targetEnvironment(simulator)
                            .onChange(of:minutes,initial:true) {_,actual in
                                if smokeChoice != nil {renderedSmokeMinutes=actual}
                            }
                            #endif
                        Text("分钟").foregroundStyle(.secondary)
                    }
                    Slider(value: Binding(get: { Double(minutes) }, set: { minutes = Int($0.rounded()) }),
                           in: Double(range.lowerBound)...Double(range.upperBound), step: 1)
                    Stepper("精确调整",value:$minutes,in:range)
                }
                Section {
                    Text(purpose == .departureDraft ?
                        "只准备本次单段时长，应用不会开始计时或播放声音。" :
                        "改变暂停计时时长时，已记录的专注时长会保留。")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.navigationTitle(purpose == .departureDraft ? "本次单段时长":"自定义计时").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                    ToolbarItem(placement:.confirmationAction) {Button("应用") {applyMinutes()}}
                }
        }
        #if DEBUG && targetEnvironment(simulator)
        .task {await verifyDepartureDurationEditor()}
        #endif
    }

    private func applyMinutes() {save(minutes);dismiss()}

    #if DEBUG && targetEnvironment(simulator)
    @MainActor private func verifyDepartureDurationEditor() async {
        guard purpose == .departureDraft,let choice=smokeChoice,!didVerifySmoke,
              ProcessInfo.processInfo.arguments.contains("--departure-board-token"),
              range.contains(choice.target) else {return}
        didVerifySmoke=true
        let initial=minutes
        for _ in 0..<50 {
            if renderedSmokeMinutes==initial && smokePhase == .active {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return}
        }
        guard renderedSmokeMinutes==initial,smokePhase == .active else {return}
        // The same state bound to the real Slider and Stepper, then wait
        // for the actual value Text in the presented editor to update.
        minutes=choice.target
        for _ in 0..<50 {
            if renderedSmokeMinutes==choice.target && smokePhase == .active {break}
            do {try await Task.sleep(for:.milliseconds(100))} catch {return}
        }
        guard renderedSmokeMinutes==choice.target,smokePhase == .active else {return}
        smokeVerified?(choice)
        switch choice {
        case .apply:applyMinutes()
        case .cancelAfterEdit:dismiss()
        }
    }
    #endif
}
