import SwiftUI

/// A distraction-free timer over the very same animated scene and persisted session.
struct ImmersiveView: View {
    @Bindable var store: StudyStore
    @Bindable var sound: AmbientSound
    let scene: AmbientScene
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                SceneBackdrop(scene: scene)
                VStack(spacing: 12) {
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "arrow.down.right.and.arrow.up.left")
                                .font(.headline).frame(width: 48, height: 48)
                        }.buttonStyle(.glass).accessibilityLabel("退出沉浸模式")
                        Spacer()
                        Label(scene.title, systemImage: scene.symbol)
                            .font(.subheadline.weight(.medium)).foregroundStyle(scene.accent)
                        Spacer()
                        Button { sound.toggle(scene: scene) } label: {
                            Image(systemName: sound.isAwaitingResume ? "speaker.badge.exclamationmark" : (sound.isPlaying ? "speaker.wave.2.fill" : "speaker.slash.fill"))
                                .font(.headline).frame(width: 48, height: 48)
                        }.buttonStyle(.glass).accessibilityLabel(sound.playbackLabel)
                    }
                    Spacer(minLength: 8)
                    TimelineView(.animation(minimumInterval: 0.1, paused: !store.session.isRunning || scenePhase != .active)) { timeline in
                        let seconds = store.session.displaySeconds(at: timeline.date)
                        VStack(spacing: 13) {
                            if let task = store.selectedTask {
                                Label(task.title, systemImage: "scope").font(.caption).foregroundStyle(scene.accent).lineLimit(1)
                            }
                            Text(store.session.mode == .pomodoro ? (store.session.phase == .focus ? "专注此刻" : store.session.phase.title) : store.session.mode.title)
                                .font(.system(.headline, design: .rounded)).tracking(3).foregroundStyle(scene.accent)
                            Text(format(seconds))
                                .font(.system(size: min(148, min(geometry.size.width * 0.22, geometry.size.height * 0.27)), weight: .ultraLight, design: .rounded))
                                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                                .contentTransition(.numericText())
                                .shadow(color: .black.opacity(0.35), radius: 12)
                            if store.session.mode != .stopwatch {
                                Capsule().fill(.white.opacity(0.1))
                                    .overlay(alignment: .leading) {
                                        GeometryReader { bar in
                                            Capsule().fill(scene.accent)
                                                .frame(width: bar.size.width * store.session.progress(at: timeline.date))
                                        }
                                    }.frame(width: min(geometry.size.width * 0.52, 280), height: 4)
                            }
                            Text(store.completionMessage ?? (store.session.isRunning ? "保持平静，慢慢向前" : "准备好时再开始"))
                                .font(.subheadline).foregroundStyle(.secondary)
                        }.frame(maxWidth: .infinity)
                            .accessibilityElement(children: .combine)
                    }
                    Spacer(minLength: 8)
                    GlassEffectContainer(spacing: 16) {
                        HStack(spacing: 16) {
                            Button { store.toggleTimer() } label: {
                                Label(store.session.isRunning ? "暂停" : "开始", systemImage: store.session.isRunning ? "pause.fill" : "play.fill")
                                    .font(.headline).frame(width: 160, height: 48)
                            }.buttonStyle(.glassProminent).tint(scene.accent).foregroundStyle(.black)
                            Button { store.resetTimer() } label: {
                                Image(systemName: "arrow.counterclockwise").frame(width: 48, height: 48)
                            }.buttonStyle(.glass).accessibilityLabel("重置")
                        }
                    }
                    if sound.isAwaitingResume {
                        Text("环境音已暂停 · 点击扬声器可取消恢复").font(.caption).foregroundStyle(.secondary)
                    }
                    if sound.isPlaying {
                        HStack {
                            Image(systemName: "speaker.fill").font(.caption)
                            Slider(value: $sound.volume).tint(scene.accent).accessibilityLabel("环境音音量")
                            Image(systemName: "speaker.wave.3.fill").font(.caption)
                        }.foregroundStyle(.secondary).frame(maxWidth: 280).padding(.vertical, 8)
                    }
                    if store.session.mode == .pomodoro && store.session.phase != .focus {
                        Button("跳过休息") { store.skipRest() }.font(.caption).foregroundStyle(scene.accent)
                    }
                    SleepTimerControl(sound: sound, scene: scene)
                    Text("静屿 · 深呼吸").font(.caption).foregroundStyle(.secondary)
                }.padding(.horizontal, 24).padding(.vertical, 20)
            }
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                store.tick(allowAutoAdvance: true)
                try? await Task.sleep(for: .milliseconds(250))
            }
        }
        .alert("环境音", isPresented: Binding(get: { sound.errorMessage != nil }, set: { if !$0 { sound.errorMessage = nil } })) {
            Button("好", role: .cancel) { sound.errorMessage = nil }
        } message: { Text(sound.errorMessage ?? "") }
    }

    private func format(_ seconds: Int) -> String {
        seconds >= 3600 ? String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60) : String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
