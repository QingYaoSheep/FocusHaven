import SwiftUI
import MusicKit
import UIKit

/// Only system MusicKit metadata and control APIs are used. We do not download,
/// proxy, save, synthesize or otherwise reproduce Apple Music songs.
private func trackDuration(_ entry: MusicPlayer.Queue.Entry?) -> TimeInterval? {
    guard let entry, let item = entry.item else { return nil }
    // Custom queue ranges have ambiguous playbackTime origins; don't offer a seek.
    if let start = entry.startTime, start > 0 { return nil }
    let duration: TimeInterval?
    switch item {
    case .song(let song): duration = song.duration
    case .musicVideo(let video): duration = video.duration
    @unknown default: duration = nil
    }
    if let end = entry.endTime, end.isFinite, end > 0 {
        return duration.map { min($0, end) } ?? end
    }
    return duration
}

private struct MusicCover: View {
    let artwork: Artwork?
    let size: CGFloat
    var body: some View {
        Group {
            if let artwork {
                ArtworkImage(artwork, width: size, height: size)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.22).fill(.white.opacity(0.085))
                    Image(systemName: "music.note").font(.system(size: size * 0.36, weight: .light))
                }.frame(width: size, height: size)
            }
        }.clipShape(RoundedRectangle(cornerRadius: size * 0.22))
            .accessibilityHidden(true)
    }
}

struct NowPlayingBar: View {
    var immersive = false
    var quiet = false
    var summaryOnly = false
    // Only the user's temporary unattended seat hides private song metadata.
    // The existing SystemMusicPlayer owner and authorization are retained.
    var privateSummary = false
    // Preserve the native panel and authorization owner when the sleep
    // completion curtain removes the ordinary bar's rendering subtree.
    var showsBar=true
    @State private var authorization = MusicAuthorization.currentStatus
    @State private var queue = SystemMusicPlayer.shared.queue
    @State private var state = SystemMusicPlayer.shared.state
    @State private var error: String?
    @State private var expanded = false
    @State private var requestingAccess = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("appearance.cinematicMotion") private var cinematicMotion = true
    @AppStorage("appearance.economyRendering") private var economyMotion = false
    @Environment(\.openURL) private var openURL
    private let player = SystemMusicPlayer.shared

    private var compact: Bool { horizontalSizeClass == .compact }
    private var coverSize: CGFloat { immersive ? 38 : (compact ? 44 : 52) }
    private var entry: MusicPlayer.Queue.Entry? { authorization == .authorized ? queue.currentEntry : nil }

    private var presentation: MusicBarPresentation {
        MusicBarPresentation.resolve(immersive: immersive, summaryOnly: summaryOnly,
                                     authorized: authorization == .authorized, hasEntry: entry != nil)
    }

    private var unavailableTitle: String {
        switch authorization {
        case .authorized: return "Apple Music · 尚未播放歌曲"
        case .notDetermined: return "Apple Music · 未连接"
        case .denied: return "Apple Music · 未获授权"
        case .restricted: return "Apple Music · 访问受限"
        @unknown default: return "Apple Music · 访问不可用"
        }
    }

    /// Only actual absent metadata takes this smaller, quiet presentation.
    /// No cover, progress view, fabricated track or playback action is mounted.
    private var unavailableImmersiveBar: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            HStack(spacing: 7) {
                Image(systemName: "music.note").accessibilityHidden(true)
                Text(unavailableTitle).fixedSize(horizontal: false, vertical: true)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.white.opacity(0.88))
            .accessibilityElement(children: .combine)
            if authorization == .authorized {
                Button { expanded = true } label: {
                    Text("打开").font(.caption.weight(.semibold)).frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(.white)
                .accessibilityLabel("打开 Apple Music 播放界面")
            } else {
                accessAction(compactPresentation: true)
            }
        }
        .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 3)
        .frame(maxWidth: 400)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
    }

    @ViewBuilder private func accessAction(compactPresentation: Bool) -> some View {
        if authorization == .notDetermined {
            let connect = Button {
                guard !requestingAccess else { return }
                requestingAccess = true
                Task {
                    authorization = await MusicAuthorization.request()
                    requestingAccess = false
                }
            } label: {
                if requestingAccess {
                    ProgressView()
                        .frame(minWidth: compactPresentation ? 44 : nil, minHeight: compactPresentation ? 44 : nil)
                } else {
                    Text("连接")
                        .frame(minWidth: compactPresentation ? 44 : nil, minHeight: compactPresentation ? 44 : nil)
                        .contentShape(Rectangle())
                }
            }
            .disabled(requestingAccess)
            .accessibilityLabel("连接 Apple Music")
            .accessibilityValue(Text(requestingAccess ? "正在请求访问" : ""))
            if compactPresentation {
                connect.buttonStyle(.plain).font(.caption.weight(.semibold)).foregroundStyle(.white)
            } else {
                connect.buttonStyle(.glass)
            }
        } else if authorization == .denied {
            let settings = Button {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            } label: {
                Text("设置")
                    .frame(minWidth: compactPresentation ? 44 : nil, minHeight: compactPresentation ? 44 : nil)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("打开系统设置中的 Apple Music 访问")
            if compactPresentation {
                settings.buttonStyle(.plain).font(.caption.weight(.semibold)).foregroundStyle(.white)
            } else {
                settings.buttonStyle(.glass)
            }
        }
    }

    // Keep the unauthorised state legible instead of applying disabled-button
    // contrast to an informational label. The real connect button is unchanged.
    private var trackDescription:some View {
        HStack(spacing:compact ? 10:13) {
            MusicCover(artwork:entry?.artwork,size:coverSize)
                .id(entry?.id ?? "no-entry").transition(.opacity)
            VStack(alignment:.leading,spacing:4) {
                if !immersive && authorization == .authorized {
                    Text("APPLE MUSIC").font(.system(size:9,weight:.semibold,design:.monospaced))
                        .tracking(1.6).foregroundStyle(.white.opacity(0.65))
                }
                if authorization == .authorized {
                    Text(entry?.title ?? "尚未播放歌曲").font(.subheadline.bold()).lineLimit(1)
                    Text(entry?.subtitle ?? "在 Apple Music 开始播放").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    Text("Apple Music").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Text(authorization == .denied || authorization == .restricted ? "请在系统设置允许音乐访问":"连接后显示播放歌曲")
                        .font(.caption).foregroundStyle(.white.opacity(0.76)).lineLimit(2)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }

    var body: some View {
        ZStack {
            if showsBar {
                Group {
                    if privateSummary {
                        HStack(spacing:8) {
                            Image(systemName:"music.note").accessibilityHidden(true)
                            Text(authorization == .authorized && entry != nil && state.playbackStatus == .playing ?
                                 "Apple Music · 播放中 · 曲目信息隐藏":"Apple Music · 曲目信息隐藏")
                                .lineLimit(2)
                        }.font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.79))
                            .padding(.horizontal,12).padding(.vertical,5)
                            .background(.black.opacity(0.42),in:Capsule())
                            .accessibilityElement(children:.combine)
                            #if DEBUG && targetEnvironment(simulator)
                            .modifier(MusicBarPrivacyEvidenceMount(enabled:immersive,privateSummary:true))
                            #endif
                    } else {
                        barContents
                            #if DEBUG && targetEnvironment(simulator)
                            .modifier(MusicBarPrivacyEvidenceMount(enabled:immersive,privateSummary:false))
                            #endif
                    }
                }
                #if DEBUG && targetEnvironment(simulator)
                .modifier(WindDownVisualMount(part:.music))
                #endif
            } else {
                Color.clear.frame(width:0,height:0)
                    .accessibilityHidden(true).allowsHitTesting(false)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { authorization = MusicAuthorization.currentStatus }
        }
        .onChange(of:privateSummary) {_,hidden in
            if hidden {expanded=false}
        }
        .sheet(isPresented: $expanded) { MusicPlaybackPanel().presentationDetents([.large]) }
        .alert("Apple Music", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("好", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
        #if DEBUG && targetEnvironment(simulator)
        .modifier(WindDownVisualMount(part:.musicOwner))
        #endif
    }
    private var barContents:some View {
        Group {
            if presentation == .summary {
                HStack(spacing:8) {
                    Image(systemName:"music.note").accessibilityHidden(true)
                    Text(entry?.title ?? (authorization == .authorized ? "尚未播放歌曲":"Apple Music 未连接"))
                        .lineLimit(1)
                    if let artist=entry?.subtitle,!artist.isEmpty {
                        Text("· "+artist).lineLimit(1).foregroundStyle(.secondary)
                    }
                }.font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.79))
                    .padding(.horizontal,12).padding(.vertical,5)
                    .background(.black.opacity(0.42),in:Capsule())
                    .accessibilityElement(children:.combine)
            } else if presentation == .compactUnavailable {
                unavailableImmersiveBar
            } else {
                VStack(spacing: 7) {
                    HStack(spacing: compact ? 10 : 13) {
                        if authorization == .authorized {
                            Button {expanded=true} label: {trackDescription}
                                .buttonStyle(.plain)
                                .animation(!quiet && cinematicMotion && !reduceMotion && !economyMotion && !ProcessInfo.processInfo.isLowPowerModeEnabled ? .easeOut(duration:0.22):nil,value:entry?.id)
                                .accessibilityHint("打开完整播放界面")
                        } else {
                            trackDescription.accessibilityElement(children:.combine)
                        }
                        if authorization == .authorized, entry != nil {
                            if !compact && !immersive {
                                Button { Task { await skip(previous: true) } } label: {
                                    Image(systemName: "backward.end.fill").frame(width: 38, height: 44)
                                }.buttonStyle(.plain).accessibilityLabel("上一首")
                            }
                            Button { Task { await togglePlayback() } } label: {
                                Image(systemName: state.playbackStatus == .playing ? "pause.fill" : "play.fill")
                                    .font(.title3).frame(width: 44, height: 44)
                            }.buttonStyle(.glass).accessibilityLabel(state.playbackStatus == .playing ? "暂停音乐" : "播放音乐")
                            Button { Task { await skip(previous: false) } } label: {
                                Image(systemName: "forward.end.fill").frame(width: 38, height: 44)
                            }.buttonStyle(.plain).accessibilityLabel("下一首")
                        } else {
                            accessAction(compactPresentation: false)
                        }
                    }
                    if !immersive,!quiet, let entry, let duration = trackDuration(entry) {
                        // The expanded sheet owns live progress while visible.
                        // Other system playback changes remain reflected by
                        // the same player sample, never a fabricated clock.
                        if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:!expanded,foreground:scenePhase == .active,needsTime:true) {
                            TimelineView(.periodic(from: .now, by: 1)) { _ in progressBar(duration:duration) }
                        } else {progressBar(duration:duration)}
                    }
                }
                .padding(immersive ? 8 : (compact ? 10 : 13)).glassEffect(.regular, in: RoundedRectangle(cornerRadius:immersive ? 20:24))
            }
        }
    }

    @ViewBuilder private func progressBar(duration:TimeInterval)->some View {
        if let progress=PlaybackProgress(current:player.playbackTime,duration:duration) {
            ProgressView(value:progress.fraction).tint(.white.opacity(0.80))
                .accessibilityLabel("歌曲播放进度")
                .accessibilityValue("\(PlaybackProgress.label(progress.current)) / \(PlaybackProgress.label(progress.duration))")
        }
    }

    private func togglePlayback() async {
        do {
            if state.playbackStatus == .playing { player.pause() } else { try await player.play() }
            error = nil
        } catch {
            self.error = "无法控制当前播放"
        }
    }
    private func skip(previous: Bool) async {
        do {
            if previous { try await player.skipToPreviousEntry() } else { try await player.skipToNextEntry() }
            error = nil
        } catch {
            self.error = "无法切换歌曲"
        }
    }
}

struct MusicPlaybackPanel: View {
    @State private var queue = SystemMusicPlayer.shared.queue
    @State private var state = SystemMusicPlayer.shared.state
    @State private var authorization = MusicAuthorization.currentStatus
    @State private var scrubFraction: Double?
    @State private var scrubEntryID: String?
    @State private var error: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    private let player = SystemMusicPlayer.shared
    private var entry: MusicPlayer.Queue.Entry? { authorization == .authorized ? queue.currentEntry : nil }

    var body: some View {
        NavigationStack {
            GeometryReader { geometry in
                let size = min(310, min(geometry.size.width - 64, geometry.size.height * 0.45))
                ScrollView {
                    VStack(spacing: 22) {
                        MusicCover(artwork: entry?.artwork, size: max(120,size))
                            .shadow(color:.black.opacity(0.32),radius:18,y:10)
                        VStack(spacing: 7) {
                            Text(entry?.title ?? "暂无播放").font(.title2.weight(.semibold))
                                .multilineTextAlignment(.center)
                            Text(entry?.subtitle ?? "请先在 Apple Music 开始播放")
                                .font(.subheadline).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        if let entry, let duration = trackDuration(entry) {
                            if ReadoutRefreshPolicy.allowsPeriodicUpdates(visible:true,foreground:scenePhase == .active,needsTime:true) {
                                TimelineView(.periodic(from: .now, by: 0.5)) { _ in progressControls(entry:entry,duration:duration) }
                            } else {progressControls(entry:entry,duration:duration)}
                        } else {
                            Text("播放进度暂不可用").font(.caption).foregroundStyle(.secondary)
                        }
                        GlassEffectContainer(spacing: 20) {
                            HStack(spacing: 20) {
                                Button { Task { await skip(previous: true) } } label: {
                                    Image(systemName: "backward.end.fill").font(.title2).frame(width: 54, height: 54)
                                }.buttonStyle(.glass).accessibilityLabel("上一首")
                                Button { Task { await togglePlayback() } } label: {
                                    Image(systemName: state.playbackStatus == .playing ? "pause.fill" : "play.fill")
                                        .font(.system(size: 30, weight: .semibold)).frame(width: 65,height: 65)
                                }.buttonStyle(.glassProminent).tint(Color(red: 0.67, green: 0.93, blue: 0.82)).foregroundStyle(.black)
                                    .accessibilityLabel(state.playbackStatus == .playing ? "暂停音乐" : "播放音乐")
                                Button { Task { await skip(previous: false) } } label: {
                                    Image(systemName: "forward.end.fill").font(.title2).frame(width: 54,height: 54)
                                }.buttonStyle(.glass).accessibilityLabel("下一首")
                            }.disabled(entry == nil)
                        }
                        Text("通过系统 Apple Music 控制播放 · 环境音可同时独立播放")
                            .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    }.padding(27).frame(maxWidth: 510).frame(maxWidth: .infinity)
                }.scrollIndicators(.hidden)
            }
            .background(LinearGradient(colors: [.black, Color(red:0.08,green:0.15,blue:0.16)], startPoint:.top, endPoint:.bottom).ignoresSafeArea())
            .navigationTitle("正在播放").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
            .onChange(of: queue.currentEntry?.id) { _, _ in scrubFraction = nil; scrubEntryID = nil }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {authorization=MusicAuthorization.currentStatus}
                else {
                    // A drag interrupted by switching apps must not seek
                    // unexpectedly when the sheet later becomes visible again.
                    scrubFraction=nil; scrubEntryID=nil
                }
            }
            .alert("Apple Music", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
                Button("好", role: .cancel) { error = nil }
            } message: { Text(error ?? "") }
        }
    }

    @ViewBuilder private func progressControls(entry:MusicPlayer.Queue.Entry,duration:TimeInterval)->some View {
        if let progress = PlaybackProgress(current: player.playbackTime, duration: duration) {
            VStack(spacing: 6) {
                Slider(value: Binding(get: { scrubFraction ?? progress.fraction }, set: { value in
                    scrubFraction = value
                }), in: 0...1, onEditingChanged: { editing in
                    if editing {
                        scrubEntryID = entry.id
                        scrubFraction = progress.fraction
                    } else {
                        // Track changes while dragging must not seek the new item.
                        if let scrubEntryID, scrubEntryID == queue.currentEntry?.id,
                           authorization == .authorized, let fraction = scrubFraction,
                           let target = progress.seekTime(fraction: fraction) {
                            player.playbackTime = target
                        }
                        scrubFraction = nil
                        scrubEntryID = nil
                    }
                }).tint(.white)
                    .accessibilityLabel("播放位置")
                HStack {
                    Text(PlaybackProgress.label((scrubFraction ?? progress.fraction) * duration))
                    Spacer()
                    Text(PlaybackProgress.label(duration))
                }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        } else { Text("播放进度暂不可用").font(.caption).foregroundStyle(.secondary) }
    }

    private func togglePlayback() async {
        guard entry != nil else { return }
        do {
            if state.playbackStatus == .playing { player.pause() } else { try await player.play() }
            error = nil
        } catch { self.error = "无法控制当前播放" }
    }
    private func skip(previous: Bool) async {
        guard entry != nil else { return }
        do {
            if previous { try await player.skipToPreviousEntry() } else { try await player.skipToNextEntry() }
            error = nil
        } catch { self.error = "无法切换歌曲" }
    }
}
