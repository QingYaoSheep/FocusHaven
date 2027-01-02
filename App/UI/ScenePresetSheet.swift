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
    /// The new review is only valid in the actual top native sheet; a
    /// covered old owner cannot issue a retained replacement command.
    var reviewActive:Bool {
        guard active,let view,let window=view.window,var top=window.rootViewController else {return false}
        while let next=top.presentedViewController {top=next}
        guard !top.isBeingPresented,!top.isBeingDismissed,let root=top.viewIfLoaded else {return false}
        return view.isDescendant(of:root)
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
/// Only actually mounted review controls and current displayed snapshots.
/// An offscreen candidate may be revealed by its existing real scroll view;
/// it must become fully visible in the same presented native sheet.
@MainActor final class FavoriteReplacementNativeSmoke {
    static let shared=FavoriteReplacementNativeSmoke()
    static var requested:Bool {ProcessInfo.processInfo.arguments.contains("--preview-soundscapes")}
    enum Part:Equatable {case entry,original,current,keep,confirm}
    struct Mount {
        let part:Part
        let request:ScenePresetCoordinator.FavoriteReplacementRequest
        let lease:UUID
        weak var view:UIView?
        let action:@MainActor ()->Bool
    }
    private var entries:[UUID:Mount]=[:]
    func observe(_ part:Part,id:UUID,view:UIView?,request:ScenePresetCoordinator.FavoriteReplacementRequest,
                 lease:UUID,action:@escaping @MainActor ()->Bool) {
        if let view {entries[id]=Mount(part:part,request:request,lease:lease,view:view,action:action)}
        else {entries[id]=nil}
    }
    func attached(_ part:Part,request:ScenePresetCoordinator.FavoriteReplacementRequest,
                  window:UIWindow,owner:UIViewController)->Mount? {
        guard window.isKeyWindow,!window.isHidden,window.windowScene?.activationState == .foregroundActive,
              window.rootViewController?.presentedViewController===owner,
              !owner.isBeingDismissed,!owner.isBeingPresented,let root=owner.viewIfLoaded else {return nil}
        let matches=entries.values.filter {item in
            item.part==part && item.request==request && item.view?.window===window &&
                item.view?.isDescendant(of:root)==true
        }
        return matches.count==1 ? matches.first:nil
    }
    func visible(_ part:Part,request:ScenePresetCoordinator.FavoriteReplacementRequest,
                 window:UIWindow,owner:UIViewController)->Mount? {
        guard let item=attached(part,request:request,window:window,owner:owner),
              let view=item.view,NativeSmokeScrollVisibility.reveal(view),
              NativeSmokeScrollVisibility.visible(view) else {return nil}
        return item
    }
    var reviewAbsent:Bool {
        entries.values.allSatisfy{$0.part == .entry || $0.view?.window==nil}
    }
    func scroll(_ item:Mount)->UIScrollView? {
        var ancestor=item.view?.superview
        while let view=ancestor {
            if let scroll=view as? UIScrollView,scroll.isScrollEnabled {return scroll}
            ancestor=view.superview
        }
        return nil
    }
    var diagnostic:String {
        entries.values.map{"\($0.part):"+NativeSmokeScrollVisibility.describe($0.view)}.sorted().joined(separator:"; ")
    }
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
    @State private var favoriteReview:ScenePresetCoordinator.FavoriteReplacementRequest?
    @State private var favoriteReviewLease=UUID()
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
        .onDisappear {nightOwner.clear();nightLease=UUID();clearFavoriteReview()}
        .onChange(of:scenePhase) {_,_ in nightLease=UUID();clearFavoriteReview()}
        .onChange(of:presets.saved) {_,_ in clearFavoriteReview()}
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
        let replacement=saved ? ScenePresetCoordinator.favoriteReplacementRequest(preset,owner:workspace,
            visual:scene,presets:presets,sound:sound):nil
        let replacementLease=favoriteReviewLease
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
                    Button {_=openFavoriteReview(replacement,lease:replacementLease)} label: {
                        Text("更新")
                            .font(.caption.weight(.semibold)).frame(minWidth:44,minHeight:44)
                    }.buttonStyle(.plain).disabled(replacement==nil || favoriteReview != nil)
                        .accessibilityLabel("用当前设置更新\(preset.name)")
                        .accessibilityHint("先审核原组合与当前设置，只更新收藏，不开始播放")
                        #if DEBUG && targetEnvironment(simulator)
                        .background {
                            favoriteProbe(.entry,request:replacement,lease:replacementLease) {
                                openFavoriteReview(replacement,lease:replacementLease)
                            }
                        }
                        #endif
                    Button(role:.destructive) {clearFavoriteReview();deleteTarget=preset} label: {
                        Image(systemName:"trash").font(.caption).frame(width:44,height:44)
                    }.buttonStyle(.plain).accessibilityLabel("移除\(preset.name)")
                }
            }
            // Curated and saved cards can share an ID in an existing
            // collection. Only the actual saved record owns its review.
            if saved,let review=favoriteReview,review.old.id==preset.id {
                favoriteReviewPanel(review,lease:replacementLease)
            }
            let arrangement=dynamicType.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing:8)):AnyLayout(HStackLayout(spacing:8))
            arrangement {
                Button {clearFavoriteReview();apply(preset,startSleep:false)} label: {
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
            }.disabled(favoriteReview != nil)
            if workspace == .sleep && sound.sleepTimer.isActive {
                Text("已有助眠计时，使用组合不会重置截止时间。").font(.caption2).foregroundStyle(.secondary)
            }
        }.padding(13).modifier(Panel())
    }
    private func clearFavoriteReview() {
        favoriteReview=nil
        favoriteReviewLease=UUID()
    }
    @discardableResult private func openFavoriteReview(_ requested:ScenePresetCoordinator.FavoriteReplacementRequest?,
                                                        lease:UUID)->Bool {
        guard lease==favoriteReviewLease,favoriteReview==nil,nightOwner.reviewActive,scenePhase == .active,
              ownerWorkspaceIsCurrent,let requested,
              ScenePresetCoordinator.favoriteReplacementRequest(requested.old,owner:workspace,
                  visual:scene,presets:presets,sound:sound)==requested else {return false}
        favoriteReviewLease=UUID()
        favoriteReview=requested
        return true
    }
    @discardableResult private func keepFavorite(_ request:ScenePresetCoordinator.FavoriteReplacementRequest,
                                                lease:UUID)->Bool {
        guard lease==favoriteReviewLease,favoriteReview==request,nightOwner.reviewActive else {return false}
        clearFavoriteReview()
        return true
    }
    @discardableResult private func replaceFavorite(_ request:ScenePresetCoordinator.FavoriteReplacementRequest,
                                                   lease:UUID)->Bool {
        guard lease==favoriteReviewLease,favoriteReview==request else {return false}
        guard nightOwner.reviewActive,scenePhase == .active,ownerWorkspaceIsCurrent,
              ScenePresetCoordinator.replaceFavorite(request,presets:presets,sound:sound) else {
            clearFavoriteReview()
            error="当前设置或收藏已变化，未更新收藏。请重新审核。"
            return false
        }
        clearFavoriteReview()
        return true
    }
    private func favoriteSummary(_ p:ScenePreset)->some View {
        let visual=AmbientScene(rawValue:p.sceneKey) ?? .rain
        let primary=AmbientScene(rawValue:p.independentKey ?? p.sceneKey) ?? visual
        let secondary=p.layerKey.flatMap(AmbientScene.init(rawValue:))
        let primaryMode=p.independentKey==nil ? "跟随窗景":"独立声音"
        let recordings=primary.title+(secondary.map{ $0==primary ? " · 同源叠加不重复播放":" + "+$0.title } ?? "")
        let mix="总音量 \(Int((p.master*100).rounded()))% · 叠加 \(Int((p.blend*100).rounded()))%"
        return VStack(alignment:.leading,spacing:4) {
            Text(visual.title+" · "+p.visualSelectionTitle+(p.hd ? " · 高清":" · 标准"))
            Text(primaryMode+" · "+recordings+" · "+mix)
            Text("背景暗度 \(Int((p.dim*100).rounded()))%")
            if p.workspace == .sleep {
                Text("准备 \(p.sleepMinutes) 分钟 · 渐弱 \(p.fadeSeconds) 秒")
                if let auto=p.sleepAutoDim {
                    if auto {
                        let final=p.sleepFinalDim.map{"最终 \(Int(($0*100).rounded()))%"} ?? "最终暗度保留当前"
                        let lead=p.sleepDimLead.map{"提前 \($0) 分钟"} ?? "渐暗提前量保留当前"
                        Text("自动渐暗 · "+final+" · "+lead)
                    } else {Text("不自动渐暗")}
                } else {Text("渐暗保留使用时的设置")}
            }
        }.font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
    }
    private func favoriteReviewPanel(_ request:ScenePresetCoordinator.FavoriteReplacementRequest,lease:UUID)->some View {
        VStack(alignment:.leading,spacing:9) {
            Text("审核收藏更新").font(.subheadline.weight(.semibold))
            Text("原收藏").font(.caption.weight(.semibold))
            favoriteSummary(request.old)
                #if DEBUG && targetEnvironment(simulator)
                .background {favoriteProbe(.original,request:request,lease:lease,action:{false})}
                #endif
            Divider()
            Text("当前准备 · 将替换原收藏").font(.caption.weight(.semibold)).foregroundStyle(scene.accent)
            favoriteSummary(request.replacement)
                #if DEBUG && targetEnvironment(simulator)
                .background {favoriteProbe(.current,request:request,lease:lease,action:{false})}
                #endif
            Text(request.old.workspace == .focus ? "原名称、位置与已存助眠安排保留；不改变当前窗景、声音或计时。":"原名称与位置保留；不改变当前窗景、声音或计时。")
                .font(.footnote).foregroundStyle(.secondary)
            Button {_=keepFavorite(request,lease:lease)} label: {
                Text("保留原收藏").frame(maxWidth:.infinity,minHeight:44)
            }.buttonStyle(.glass)
                #if DEBUG && targetEnvironment(simulator)
                .background {favoriteProbe(.keep,request:request,lease:lease) {keepFavorite(request,lease:lease)}}
                #endif
            Button {_=replaceFavorite(request,lease:lease)} label: {
                Text("确认更新收藏").fontWeight(.semibold).frame(maxWidth:.infinity,minHeight:44)
            }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                #if DEBUG && targetEnvironment(simulator)
                .background {favoriteProbe(.confirm,request:request,lease:lease) {replaceFavorite(request,lease:lease)}}
                #endif
        }.padding(12).background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:16))
    }

    #if DEBUG && targetEnvironment(simulator)
    @ViewBuilder private func favoriteProbe(_ part:FavoriteReplacementNativeSmoke.Part,
            request:ScenePresetCoordinator.FavoriteReplacementRequest?,lease:UUID,
            action:@escaping @MainActor ()->Bool)->some View {
        if FavoriteReplacementNativeSmoke.requested,let request {
            NativeScrollableControlProbe {id,view in
                FavoriteReplacementNativeSmoke.shared.observe(part,id:id,view:view,request:request,lease:lease,action:action)
            }.allowsHitTesting(false).accessibilityHidden(true)
        }
    }
    #endif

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
