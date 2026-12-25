import SwiftUI
import MusicKit

struct NowPlayingBar: View {
    @State private var authorization = MusicAuthorization.currentStatus
    @State private var queue = SystemMusicPlayer.shared.queue
    @State private var state = SystemMusicPlayer.shared.state
    @State private var error: String?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.scenePhase) private var scenePhase
    private let player = SystemMusicPlayer.shared
    private var compact: Bool { horizontalSizeClass == .compact }
    private var coverSize: CGFloat { compact ? 44 : 52 }

    var body: some View {
        HStack(spacing: compact ? 10 : 13) {
            Group {
                if authorization == .authorized, let artwork = queue.currentEntry?.artwork {
                    ArtworkImage(artwork, width: coverSize, height: coverSize)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: 13).fill(.white.opacity(0.10))
                        Image(systemName: "music.note").font(.title2)
                    }.frame(width: coverSize, height: coverSize)
                }
            }.clipShape(RoundedRectangle(cornerRadius: 13))
            VStack(alignment: .leading, spacing: 4) {
                Text("APPLE MUSIC").font(.system(size: 9, weight: .semibold, design: .monospaced)).tracking(1.6).foregroundStyle(.white.opacity(0.55))
                if authorization == .authorized {
                    Text(queue.currentEntry?.title ?? "尚未播放歌曲").font(.subheadline.bold()).lineLimit(1)
                    Text(queue.currentEntry?.subtitle ?? "在 Apple Music 开始播放").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                } else {
                    Text("连接 Apple Music").font(.subheadline.bold())
                    Text(authorization == .denied || authorization == .restricted ? "请在系统设置允许音乐访问" : "实时显示当前播放歌曲").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            if authorization == .authorized, queue.currentEntry != nil {
                Button {
                    Task {
                        do {
                            if state.playbackStatus == .playing { player.pause() }
                            else { try await player.play() }
                            error = nil
                        } catch { self.error = "无法控制当前播放" }
                    }
                } label: {
                    Image(systemName: state.playbackStatus == .playing ? "pause.fill" : "play.fill")
                        .font(.title3).frame(width: 44, height: 44)
                }.buttonStyle(.glass)
                    .accessibilityLabel(state.playbackStatus == .playing ? "暂停音乐" : "播放音乐")
                Button {
                    Task {
                        do { try await player.skipToNextEntry(); error = nil }
                        catch { self.error = "无法切换歌曲" }
                    }
                } label: {
                    Image(systemName: "forward.end.fill").frame(width: 38, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("下一首")
            } else if authorization == .notDetermined {
                Button("连接") { Task { authorization = await MusicAuthorization.request() } }
                    .buttonStyle(.glass)
            }
        }
        .padding(compact ? 10 : 13).glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
        .onChange(of: scenePhase) { _, phase in if phase == .active { authorization = MusicAuthorization.currentStatus } }
        .alert("Apple Music", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("好", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
    }
}
