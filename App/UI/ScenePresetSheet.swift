import SwiftUI
import UIKit
#if DEBUG
import OSLog
#endif

/// One real sheet owner. A discarded native view cannot invalidate a newer
/// owner, and a retained closure cannot apply after the sheet disappeared.
@MainActor private final class NightPreparationSheetOwner {
    private var id:UUID?
    private weak var view:UIView?
    func report(id:UUID,view:UIView?) {
        if let view {self.id=id;self.view=view}
        else if self.id==id {self.id=nil;self.view=nil}
    }
    func clear() {id=nil;view=nil}
    var active:Bool {
        guard let view,let window=view.window,window.isKeyWindow,!window.isHidden else {return false}
        return UIApplication.shared.applicationState == .active &&
            window.windowScene?.activationState == .foregroundActive
    }
}

#if DEBUG && targetEnvironment(simulator)
/// Only the actual visible selective menu registers its current production
/// action. A missing or ambiguous native registration fails the fixture.
@MainActor final class NightPreparationMenuSmoke {
    static let shared=NightPreparationMenuSmoke()
    private struct Entry {
        let preset:UUID
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private var entries:[UUID:Entry]=[:]
    func observe(id:UUID,preset:UUID,view:UIView?,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Entry(preset:preset,view:view,action:action)}
        else {entries[id]=nil}
    }
    func mounted(_ preset:UUID)->Bool {entry(preset) != nil}
    func stillAttached(_ preset:UUID)->Bool {
        entries.values.contains{$0.preset==preset && $0.view?.window != nil}
    }
    private func entry(_ preset:UUID)->Entry? {
        let matching=entries.values.filter {item in
            guard item.preset==preset,let view=item.view,let window=view.window else {return false}
            return window.isKeyWindow && !window.isHidden &&
                window.windowScene?.activationState == .foregroundActive &&
                UIApplication.shared.applicationState == .active
        }
        return matching.count==1 ? matching.first:nil
    }
    func choose(_ preset:UUID)->Bool {entry(preset)?.action() ?? false}
}
#endif

/// Browse curated focus/sleep combinations and local favorites. Selecting a
/// preset changes settings only; playback starts solely through the explicit
/// sleep action or the existing audio controls.
struct ScenePresetSheet:View {
    @Bindable var presets:ScenePresetStore
    @Bindable var sound:AmbientSound
    let scene:AmbientScene
    let workspace:FocusWorkspaceMode
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    @AppStorage("appearance.economyRendering") private var economy=false
    @State private var name=""
    @State private var error:String?
    @State private var deleteTarget:ScenePreset?
    @State private var nightOwner=NightPreparationSheetOwner()
    @State private var nightLease=UUID()
    private var elaborate:Bool {
        MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,
                                      lowPower:ProcessInfo.processInfo.isLowPowerModeEnabled)
    }
    private var favorites:[ScenePreset] {presets.saved.filter {$0.workspace==workspace}}
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:19) {
                    VStack(alignment:.leading,spacing:7) {
                        Label(workspace == .sleep ? "今晚的声音":"专注的声音",
                              systemImage:workspace.symbol).font(.title2.weight(.semibold))
                            .foregroundStyle(scene.accent)
                        Text(workspace == .sleep ? "在自然声音里慢慢放松。选择组合不会自动开始助眠。" :
                                "为不同的专注时刻准备一组声音，不改变正在进行的计时。")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text(workspace == .sleep
                             ? "可单独使用窗景、自然声，或在无播放与定时时准备今夜安排。"
                             : "可只用窗景或自然声，另一项与计时保持原样；独立声音可手动恢复跟随。")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    VStack(alignment:.leading,spacing:9) {
                        Text("精选组合").font(.headline)
                        ForEach(ScenePresetCatalog.curated.filter {$0.workspace==workspace}) {p in presetCard(p,saved:false)}
                    }
                    VStack(alignment:.leading,spacing:10) {
                        HStack {
                            Text("我的收藏").font(.headline)
                            Spacer()
                            Text("\(presets.saved.count)/\(ScenePreset.maxSaved)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        }
                        if favorites.isEmpty {
                            Text("把喜欢的环境音、场景、光照和时长保存为一个组合。")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            ForEach(favorites) {p in presetCard(p,saved:true)}
                        }
                        HStack(spacing:8) {
                            TextField(scene.title+" · "+workspace.title,text:$name)
                                .textFieldStyle(.plain).padding(11)
                                .background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:13))
                                .accessibilityLabel("收藏名称")
                            Button {saveCurrent()} label: {
                                Label("收藏",systemImage:"plus")
                                    .font(.subheadline.weight(.semibold)).padding(.horizontal,8).padding(.vertical,5)
                            }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                        }
                        Text("收藏仅保存内置窗景、雨量光照、音景、混音和助眠偏好，不保存本地影片路径、B 站链接或作业。")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }.padding(16)
            }.scrollDismissesKeyboard(.interactively).scrollIndicators(.hidden)
                .navigationTitle("音景收藏").navigationBarTitleDisplayMode(.inline)
                .toolbar {ToolbarItem(placement:.confirmationAction) {Button("完成") {dismiss()}}}
        }
        .background(alignment:.topLeading) {
            NativeControlMountProbe(minimum:1) {id,view in
                nightOwner.report(id:id,view:view)
            }.frame(width:1,height:1).allowsHitTesting(false).accessibilityHidden(true)
        }
        .onDisappear {nightOwner.clear();nightLease=UUID()}
        .onChange(of:scenePhase) {_,_ in nightLease=UUID()}
        .presentationDetents([.large])
        .alert("音景收藏",isPresented:Binding(get:{error != nil},set:{if !$0 {error=nil}})) {
            Button("好",role:.cancel) {error=nil}
        } message:{Text(error ?? "")}
        .confirmationDialog("移除\(deleteTarget?.name ?? "收藏")？",
                            isPresented:Binding(get:{deleteTarget != nil},set:{if !$0 {deleteTarget=nil}}),
                            titleVisibility:.visible) {
            Button("移除",role:.destructive) {
                if let id=deleteTarget?.id {withAnimation(elaborate ? .snappy:nil) {presets.remove(id:id)}}
                deleteTarget=nil
            }
            Button("取消",role:.cancel) {deleteTarget=nil}
        }
    }
    private func presetCard(_ preset:ScenePreset,saved:Bool)->some View {
        let visual=AmbientScene(rawValue:preset.sceneKey) ?? .rain
        let primary=AmbientScene(rawValue:preset.independentKey ?? preset.sceneKey) ?? visual
        let secondary:AmbientScene?=preset.layerKey.flatMap(AmbientScene.init(rawValue:)).flatMap {$0 == primary ? nil:$0}
        let windowRequest=ScenePresetCoordinator.windowRequest(preset,owner:workspace,visual:scene,sound:sound)
        let natureRequest=ScenePresetCoordinator.natureRequest(preset,owner:workspace,visual:scene,sound:sound)
        let nightRequest=ScenePresetCoordinator.nightPreparationRequest(preset,owner:workspace,visual:scene,sound:sound)
        let presentedNightLease=nightLease
        return VStack(alignment:.leading,spacing:11) {
            HStack(spacing:12) {
                ZStack {
                    RoundedRectangle(cornerRadius:15).fill(LinearGradient(colors:[visual.accent.opacity(0.25),Color.black.opacity(0.22)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    Image(systemName:visual.symbol).font(.system(size:26,weight:.light)).foregroundStyle(visual.accent)
                }.frame(width:55,height:55)
                VStack(alignment:.leading,spacing:4) {
                    Text(preset.name).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Text(primary.title+(secondary.map {" + "+$0.title} ?? "")).font(.caption).foregroundStyle(visual.accent)
                    Text(preset.visualSelectionTitle+" · "+(workspace == .sleep ? "\(preset.sleepMinutes)m · 渐弱 \(preset.fadeSeconds)s":"仅切换声音与背景"))
                        .font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength:0)
                if saved {
                    Button(role:.destructive) {deleteTarget=preset} label: {Image(systemName:"trash").font(.caption).frame(width:36,height:38)}
                        .buttonStyle(.plain).accessibilityLabel("移除\(preset.name)")
                }
            }
            let arrangement=dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:8)):AnyLayout(HStackLayout(spacing:8))
            arrangement {
                Button {apply(preset,startSleep:false)} label: {
                    Text("使用组合").font(.caption.weight(.semibold)).frame(maxWidth:.infinity,minHeight:34)
                }.buttonStyle(.glass)
                Menu {
                    Button {applyWindow(preset,saved:saved,request:windowRequest)} label: {
                        Label("只用窗景",systemImage:"photo")
                    }.disabled(windowRequest==nil)
                        .accessibilityHint("保留原声音，不开始播放或改变计时")
                    Button {applyNature(preset,saved:saved,request:natureRequest)} label: {
                        Label("只用自然声",systemImage:"waveform")
                    }.disabled(natureRequest==nil)
                        .accessibilityHint("保留窗景、当前总音量和定时，不自行开始或恢复声音")
                    if workspace == .sleep {
                        Button {applyNight(preset,saved:saved,request:nightRequest,lease:presentedNightLease)} label: {
                            Label("只用今夜安排",systemImage:"moon.stars")
                        }.disabled(nightRequest==nil)
                            .accessibilityHint("仅准备下次助眠时长、渐弱和已收藏的自动渐暗，不开始播放")
                    }
                } label: {
                    Label("仅使用",systemImage:"chevron.down")
                        .font(.caption.weight(.medium)).frame(maxWidth:.infinity,minHeight:44)
                }.buttonStyle(.glass)
                    .disabled(windowRequest==nil && natureRequest==nil && nightRequest==nil)
                    .accessibilityLabel(workspace == .sleep ? "仅使用此收藏的窗景、自然声或今夜安排":"仅使用此收藏的窗景或自然声")
                    #if DEBUG && targetEnvironment(simulator)
                    .background {
                        if ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),nightRequest != nil,!saved {
                            NativeControlMountProbe {id,view in
                                NightPreparationMenuSmoke.shared.observe(id:id,preset:preset.id,view:view) {
                                    applyNight(preset,saved:saved,request:nightRequest,lease:presentedNightLease)
                                }
                            }.allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    #endif
                    #if DEBUG
                    .onChange(of:windowRequest != nil,initial:true) {_,available in
                        if ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),available {
                            Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
                                .notice("actual favorite only-window action mounted")
                        }
                    }
                    .onChange(of:natureRequest != nil,initial:true) {_,available in
                        if ProcessInfo.processInfo.arguments.contains("--preview-soundscapes"),available {
                            Logger(subsystem:"com.focushaven.study",category:"SoundscapeSmoke")
                                .notice("actual favorite selective menu mounted with only-nature action available")
                        }
                    }
                    #endif
                if workspace == .sleep {
                    Button {apply(preset,startSleep:true)} label: {
                        Label("开始 \(preset.sleepMinutes)m",systemImage:"moon.stars.fill")
                            .font(.caption.weight(.semibold)).frame(maxWidth:.infinity,minHeight:34)
                    }.buttonStyle(.glassProminent).tint(visual.accent).foregroundStyle(.black)
                        .disabled(sound.sleepTimer.isActive)
                }
            }
            if workspace == .sleep && sound.sleepTimer.isActive {
                Text("已有助眠计时，使用组合不会重置截止时间。").font(.caption2).foregroundStyle(.secondary)
            }
        }.padding(13).modifier(Panel())
    }
    private var ownerWorkspaceIsCurrent:Bool {
        let key=UserDefaults.standard.string(forKey:"workspace.mode") ?? FocusWorkspaceMode.focus.rawValue
        return (FocusWorkspaceMode(rawValue:key) ?? .focus)==workspace
    }
    private func saveCurrent() {
        // The displayed scene and editing workspace are the user's explicit
        // choice. Do not silently save different shared settings from another
        // window under a stale sheet's description.
        let sceneKey=UserDefaults.standard.string(forKey:"scene.v1") ?? AmbientScene.rain.rawValue
        guard ownerWorkspaceIsCurrent,(AmbientScene(rawValue:sceneKey) ?? .rain)==scene else {
            error="当前环境已变化，请重新打开收藏。";return
        }
        let chosen=name.trimmingCharacters(in:.whitespacesAndNewlines)
        let title=chosen.isEmpty ? scene.title+" · "+workspace.title:chosen
        guard let preset=ScenePresetCoordinator.capture(name:title,workspace:workspace,scene:scene,sound:sound),
              presets.save(preset) else {error="收藏已满或名称无效。";return}
        withAnimation(elaborate ? .snappy(duration:0.28):nil) {name=""}
    }
    private func applyWindow(_ preset:ScenePreset,saved:Bool,request:ScenePresetCoordinator.WindowRequest?) {
        guard scenePhase == .active,ownerWorkspaceIsCurrent,let request,
              request.preset==preset.normalized(),
              ScenePresetCoordinator.applyWindow(request,presets:presets,saved:saved,sound:sound) != nil else {
            error="当前窗景、声音或收藏已变化。请先恢复内置窗景并重新打开收藏。";return
        }
        dismiss()
    }

    private func applyNature(_ preset:ScenePreset,saved:Bool,request:ScenePresetCoordinator.NatureRequest?) {
        guard scenePhase == .active,ownerWorkspaceIsCurrent,let request,
              request.preset==preset.normalized(),
              ScenePresetCoordinator.applyNature(request,presets:presets,saved:saved,sound:sound) else {
            error="当前声音、窗景或收藏已变化，请重新打开收藏。";return
        }
        dismiss()
    }

    @discardableResult private func applyNight(_ preset:ScenePreset,saved:Bool,
            request:ScenePresetCoordinator.NightPreparationRequest?,lease:UUID)->Bool {
        guard lease==nightLease,scenePhase == .active,nightOwner.active,ownerWorkspaceIsCurrent,let request,
              request.preset==preset.normalized(),
              ScenePresetCoordinator.applyNightPreparation(request,presets:presets,saved:saved,sound:sound) else {
            error="当前准备、声音或收藏已变化，请重新打开收藏。";return false
        }
        nightLease=UUID()
        dismiss()
        return true
    }

    private func apply(_ preset:ScenePreset,startSleep:Bool) {
        guard ownerWorkspaceIsCurrent,preset.workspace==workspace else {
            error="当前空间已变化，请重新打开收藏。";return
        }
        if startSleep && sound.sleepTimer.isActive {return}
        guard let visual=ScenePresetCoordinator.apply(preset,sound:sound) else {error="无法读取此组合。";return}
        if startSleep {sound.startSleepTimer(minutes:preset.sleepMinutes,scene:visual)}
        dismiss()
    }
}
