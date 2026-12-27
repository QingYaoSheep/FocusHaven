import SwiftUI
#if DEBUG
/// Observes the actual existing Text in an already mounted sound/night tool.
/// The fixture injects a cause into the common safety stop, not hardware.
@MainActor final class AmbientSafetyStopPreviewEvidence {
    static let shared=AmbientSafetyStopPreviewEvidence()
    private(set) var observed:AmbientSafetyStopNotice?
    private(set) var observedLevel:AmbientOutputReadout?
    func begin() {observed=nil}
    func beginLevel() {observedLevel=nil}
    func observe(_ presentation:AmbientOutputReadout) {
        observedLevel=presentation
        if case .safetyStopped(let notice) = presentation.status {observed=notice}
    }
}
#endif

/// One unobtrusive line in expanded audio/night controls. It never provides an
/// output-selection button and does not describe Apple Music or system audio.
struct AmbientOutputStatusLine:View {
    let readout:AmbientOutputReadout
    var body:some View {
        Text(readout.title)
            .font(.caption2.weight(.medium)).foregroundStyle(.secondary)
            .frame(maxWidth:.infinity,alignment:.leading)
            .fixedSize(horizontal:false,vertical:true)
            .accessibilityLabel("静屿环境音输出状态")
            .accessibilityValue(readout.title)
            #if DEBUG
            .onChange(of:readout,initial:true) {_,value in
                if ProcessInfo.processInfo.arguments.contains("--preview-night-timeline") {
                    AmbientSafetyStopPreviewEvidence.shared.observe(value)
                }
            }
            #endif
    }
}

/// The environment utility owns only display preferences and visual controls.
/// Dashboard retains every presenter/importer and the shared audio owner.
struct EnvironmentControlsView: View {
    @Bindable var sound:AmbientSound
    @Binding var sceneKey:String
    @Binding var useRainVideo:Bool
    @Binding var useBilibili:Bool
    let rainVideoFilename:String
    let bilibiliURL:String
    let compact:Bool
    let elaborateMotion:Bool
    let quietWindow:Bool
    let automaticSleepWindow:Bool
    let manualSleepQuiet:Bool
    let quietBinding:Binding<Bool>
    let stillBinding:Binding<Bool>
    let immersive:Bool
    let importingVideo:Bool
    let onPresets:()->Void
    let onImportVideo:()->Void
    let onRemoveVideo:()->Void
    let onImportCompanion:()->Void
    let onRemoveCompanion:()->Void
    let onBilibiliPicker:()->Void
    var showsTrainChoice=false
    @AppStorage("appearance.trainJourney") private var trainJourney=true
    @AppStorage("appearance.sleepSnowBedroom") private var snowBedroom=false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("appearance.economyRendering") private var economy=false
    // These existing system events are observed only while the expanded
    // controls are mounted. No separate renderer, media state or polling.
    @State private var lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var thermalState=ProcessInfo.processInfo.thermalState
    @AppStorage("rain.bundledVideo") private var bundledVideo = true
    @AppStorage("rain.localMoviePresentation") private var localMoviePresentationKey=LocalMoviePresentation.complete.rawValue
    @AppStorage(LocalMoviePairSelection.defaultsKey) private var moviePairRaw=""
    private var localMoviePresentation:LocalMoviePresentation {LocalMoviePresentation(stored:localMoviePresentationKey)}
    private var localPresentationChoice:Binding<String> {
        Binding(get:{(showsTrainChoice ? localMoviePresentation:localMoviePresentation.ordinary).rawValue},
            set:{ raw in
                let chosen=LocalMoviePresentation(stored:raw)
                if showsTrainChoice {
                    localMoviePresentationKey=chosen.rawValue
                    // Choosing the cabin is the explicit user action, never
                    // inherited from a newly imported film.
                    if chosen.wantsCabin {trainJourney=true}
                } else {
                    // Sleep can set the shared image fitting without entering
                    // a focus cabin or discarding the existing focus choice.
                    localMoviePresentationKey=(localMoviePresentation.wantsCabin ? chosen.inCabin:chosen.ordinary).rawValue
                }
            })
    }
    private var localPresentationText:String {
        if localMoviePresentation.wantsCabin && showsTrainChoice && !trainJourney {
            return "列车窗景关闭，所选画幅按全景使用。"+localMoviePresentation.explanation
        }
        return localMoviePresentation.explanation
    }
    @AppStorage("appearance.photoScenes") private var photoScenes = true
    @AppStorage("appearance.liveSceneVideos") private var liveSceneVideos = true
    @AppStorage("appearance.hdScenes") private var hdScenes = true
    @AppStorage("rain.intensity") private var rainIntensity = 1
    @AppStorage("appearance.rainLighting") private var rainLighting=PhotographicRainLight.overcast.rawValue
    @Namespace private var sceneGlass
    private var scene: AmbientScene { AmbientScene(rawValue:sceneKey) ?? .rain }
    private var bilibiliReference: BilibiliVideoReference? { BilibiliVideoReference(bilibiliURL) }
    private var showingBilibili: Bool { scene == .rain && useBilibili && bilibiliReference != nil }
    private var localVideoSelected:Bool {useRainVideo && RainVideoStorage.url(for:rainVideoFilename) != nil}
    private var rainSelectionTitle:String {
        if showingBilibili {return "B 站视频 · 联网"}
        if localVideoSelected {
            return "本地视频 · "+localMoviePresentation.title(cabinAvailable:showsTrainChoice && trainJourney)
        }
        if !photoScenes {return "原生绘制 · 离线"}
        if bundledVideo {return "自适应动态雨林 · 离线"}
        return hdScenes ? "高清雾林 · 实时降雨":"阴雨摄影 · 实时天气"
    }
    private var rainRequestsNativeVideo:Bool {
        // The adaptive selection may use the native portrait photo/weather
        // rather than video at its actual window size. This is only a
        // selected mode, not an assertion that a decoder is mounted.
        !showingBilibili && (localVideoSelected || photoScenes && bundledVideo && !useBilibili)
    }
    private func selectionTitle(_ title:String,requestsNativeVideo:Bool)->String {
        BackgroundRenderBudget.nativeVideoSelectionTitle(title,requestsNativeVideo:requestsNativeVideo,
            active:!immersive && scenePhase == .active && (showsTrainChoice || sound.sleepCompletedAt==nil),
            reduceMotion:reduceMotion,economy:economy,lowPower:lowPower,
            thermalPressure:thermalState == .serious || thermalState == .critical)
    }

    var body: some View {
        let displayedPlayback = sound.playbackControlIntent
        VStack(alignment: .leading, spacing: compact ? 11 : 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(quietWindow ? "静听环境":(stillBinding.wrappedValue ? "静景环境":"沉浸环境")).font(.headline)
                    Text(sound.sourcePresentation(visual:scene).summary).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                 if automaticSleepWindow {
                     if manualSleepQuiet {QuietWindowButton(enabled:quietBinding,accent:scene.accent)}
                     else {SleepNightWindowRestoreButton(sound:sound,accent:scene.accent)}
                 } else {
                     WindowSceneModeMenu(quiet:quietBinding,still:stillBinding,accent:scene.accent)
                 }
                Button {onPresets()} label: {
                    Image(systemName:"bookmark").font(.headline).frame(width:42,height:42)
                }.buttonStyle(.glass).accessibilityLabel("音景收藏")
                Button { _ = sound.performPlaybackControl(displayedPlayback, scene: scene) } label: {
                    Image(systemName: displayedPlayback.action == .cancelResume ? "speaker.badge.exclamationmark" :
                            (displayedPlayback.action == .stop ? "speaker.wave.2.fill" : "speaker.slash.fill"))
                        .font(.title3).frame(width: 44, height: 44)
                }.buttonStyle(.glass).accessibilityLabel(displayedPlayback.action.label)
            }
            AmbientOutputStatusLine(readout:sound.outputReadout)
            if scene == .rain && localVideoSelected && !showingBilibili && moviePairRaw.isEmpty &&
                !quietWindow && !stillBinding.wrappedValue && !immersive && !importingVideo {
                LocalMovieInspectionEntry(workspace:showsTrainChoice ? .focus:.sleep,eligible:true,accent:scene.accent)
            }
            if !quietWindow && !immersive {
                VisualOnlyWindowMenu(sound:sound,sceneKey:$sceneKey,owner:showsTrainChoice ? .focus:.sleep)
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
            if showsTrainChoice {
                Toggle(isOn:$trainJourney) {
                    Label("列车窗景与竖直旅途",systemImage:"tram.fill").font(.subheadline.weight(.medium))
                }.tint(scene.accent)
                TrainSeatPerspectiveMenu(scene:scene,hasLocal:localVideoSelected)
            }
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
            if !showsTrainChoice && scene == .snow {
                Button(snowBedroom ? "恢复雪夜全景":"卧室窗景",systemImage:snowBedroom ? "photo":"window.vertical.closed") {
                    snowBedroom.toggle()
                }.font(.caption).tint(scene.accent)
                  .accessibilityHint("只更改画面，不影响原有声音或计时")
            }
            if stillBinding.wrappedValue {
                Text(scene == .rain && localVideoSelected && !useBilibili ?
                    "本地影片静帧；读取期间或不可用时显示内置静景。不持续播放、保留画幅与原声音。" :
                    "仅显示当前场景的静态照片；动态视频、实时天气与联网播放器停止，原背景设置保留。")
                    .font(.caption2).foregroundStyle(.secondary)
            } else if scene == .rain {
                HStack {
                    Label(selectionTitle(rainSelectionTitle,requestsNativeVideo:rainRequestsNativeVideo),systemImage:"viewfinder")
                        .font(.caption).foregroundStyle(scene.accent)
                    Spacer()
                    if importingVideo { ProgressView().scaleEffect(0.8) }
                    Menu {
                        Button("自适应动态雨林 · 离线",systemImage:"play.rectangle.fill") { photoScenes=true;bundledVideo=true;useRainVideo=false;useBilibili=false }
                        Button("高清雾林 · 实时降雨",systemImage:"cloud.rain") {hdScenes=true;photoScenes=true;bundledVideo=false;useRainVideo=false;useBilibili=false}
                        Button("阴雨摄影 · 标准天气",systemImage:"camera.aperture") {hdScenes=false;photoScenes=true;bundledVideo=false;useRainVideo=false;useBilibili=false}
                        Button("原生绘制 · 实时雨林",systemImage:"leaf") { photoScenes=false;useRainVideo=false;useBilibili=false }
                        if RainVideoStorage.url(for: rainVideoFilename) != nil {
                            Button("已导入静音视频", systemImage: "play.rectangle") { useBilibili = false; useRainVideo = true }
                            if useRainVideo {
                                Picker("本地视频画幅",selection:localPresentationChoice) {
                                    ForEach(LocalMoviePresentation.allCases.filter{showsTrainChoice || !$0.wantsCabin}) { presentation in
                                        Text(presentation.title).tag(presentation.rawValue)
                                    }
                                }
                            }
                        }
                        Button("导入本地雨林视频", systemImage: "folder") { onImportVideo() }
                            .disabled(!moviePairRaw.isEmpty)
                        if !moviePairRaw.isEmpty {
                            Button(role:.destructive) {onRemoveCompanion()} label: {
                                Label("移除补充画幅",systemImage:"rectangle.portrait.slash")
                            }
                        } else if RainVideoStorage.url(for:rainVideoFilename) != nil {
                            Button("添加另一画幅…",systemImage:"rectangle.on.rectangle") {onImportCompanion()}
                            Button(role: .destructive) { onRemoveVideo() } label: {
                                Label("移除导入的视频副本", systemImage: "trash")
                            }
                        }
                        if bilibiliReference != nil {
                            Button("已添加的 B 站视频",systemImage:"play.rectangle") { useRainVideo=false;useBilibili=true }
                        }
                        Button("选择 B 站雨声视频",systemImage:"link") { onBilibiliPicker() }
                    } label: {
                        Label("背景模式", systemImage: "chevron.down").font(.caption.weight(.medium))
                    }.disabled(importingVideo).tint(scene.accent)
                }
                if showingBilibili, BackgroundRenderBudget.sceneLayersAllowed(quiet:quietWindow,visible:!immersive), let reference = bilibiliReference {
                    BilibiliVideoPanel(reference:reference,active:!immersive && scenePhase == .active)
                    HStack {
                        Button("更换视频") { onBilibiliPicker() }.font(.caption)
                        Spacer()
                        Button("恢复离线背景") { useBilibili=false;photoScenes=true;bundledVideo=true }.font(.caption)
                    }.foregroundStyle(scene.accent)
                } else if useRainVideo && RainVideoStorage.url(for:rainVideoFilename) != nil {
                    Text(localPresentationText+" 影片保持静音，环境音独立。")
                        .font(.caption2).foregroundStyle(.secondary)
                    if !moviePairRaw.isEmpty {
                        let valid=LocalMoviePairSelection.decode(moviePairRaw,primary:rainVideoFilename) != nil
                        Text(valid ? "双画幅搭配 · 按实际窗口选择一段影片；补充片不可用时仍使用主片。解除搭配后才可替换主片。" :
                             "双画幅关联无效，可明确解除；不会删除不明文件。")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                } else if !useRainVideo {
                    if photoScenes && bundledVideo {
                        Text("所选模式支持横屏实拍雨林、竖屏高清摄影与实时雨雾；视频受系统动态和节能限制，保持静音及原画比例。").font(.caption2).foregroundStyle(.secondary)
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
            } else if !showsTrainChoice && scene == .snow && snowBedroom {
                Label(selectionTitle("窗外原雪夜实拍 · 离线",requestsNativeVideo:true),systemImage:"viewfinder")
                    .font(.caption).foregroundStyle(scene.accent)
            } else if photoScenes {
                HStack {
                    Label(selectionTitle(liveSceneVideos ? (HDScenePolicy.video(sceneKey:scene.rawValue,enabled:hdScenes) ? "原生 4K 实拍 · 离线":"真实动态实拍 · 离线") : "摄影底图 · 实时光影",
                                         requestsNativeVideo:liveSceneVideos),systemImage:"viewfinder")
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
                Slider(value:$sound.volume,in:0...1).tint(scene.accent)
                    .accessibilityLabel("环境音设定音量").accessibilityValue(sound.masterLevel.percentageLabel)
                Text(sound.masterLevel.percentageLabel).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
            HStack {
                AmbientSourceControl(sound:sound,scene:scene)
                Spacer(minLength:0)
                SleepTimerControl(sound:sound,scene:scene)
            }
        }.padding(compact ? 15 : 19).modifier(Panel())
        .onReceive(NotificationCenter.default.publisher(for:.NSProcessInfoPowerStateDidChange)) { _ in
            lowPower=ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onReceive(NotificationCenter.default.publisher(for:ProcessInfo.thermalStateDidChangeNotification)) { _ in
            thermalState=ProcessInfo.processInfo.thermalState
        }
    }
}
