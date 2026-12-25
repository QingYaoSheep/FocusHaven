import SwiftUI

struct SleepTimerControl: View {
    @Bindable var sound: AmbientSound
    let scene: AmbientScene
    @State private var customPanel = false
    @AppStorage("ambient.customSleepMinutes") private var customMinutes = 30
    var body: some View {
        Menu {
            ForEach([5, 10, 15, 30, 45, 60, 90, 120, 180], id: \.self) { minutes in
                Button("\(minutes) 分钟") { sound.startSleepTimer(minutes: minutes, scene: scene) }
            }
            Button("自定义时长…", systemImage: "slider.horizontal.3") { customPanel = true }
            Picker("结束渐弱", selection: $sound.sleepFadeSeconds) {
                ForEach(AmbientSound.supportedSleepFades, id: \.self) { seconds in
                    Text(seconds == 0 ? "到时立即停止" : "\(seconds) 秒").tag(seconds)
                }
            }
            if sound.sleepTimer.isActive {
                Button("取消助眠定时", systemImage: "xmark", role: .destructive) {
                    sound.cancelSleepTimer()
                }
            }
        } label: {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                let seconds = Int(sound.sleepTimer.remaining(at: timeline.date).rounded(.up))
                HStack(spacing: 7) {
                    Image(systemName: sound.sleepTimer.isActive ? "moon.zzz.fill" : "moon.zzz")
                    Text(sound.sleepTimer.isActive ? "助眠 · " + String(format: "%02d:%02d", seconds / 60, seconds % 60) : "助眠定时")
                        .monospacedDigit().lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption2)
                }.font(.caption.weight(.medium)).padding(.horizontal, 12).padding(.vertical, 9)
                    .foregroundStyle(sound.sleepTimer.isActive ? scene.accent : Color.white.opacity(0.8))
            }
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Capsule())
        .accessibilityLabel("环境音助眠定时")
        .accessibilityHint("选择时间和渐弱方式，到时停止环境音")
        .onAppear {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--preview-sleep-settings") { customPanel = true }
            #endif
        }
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
                        Button("开始") {
                            sound.startSleepTimer(minutes: customMinutes, scene: scene)
                            customPanel = false
                        }
                    }
                }
            }.presentationDetents([.medium, .large])
        }
    }
}


struct AmbientSourceControl: View {
    @Bindable var sound: AmbientSound
    let scene: AmbientScene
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
        } label: {
            Label(sound.overrideScene == nil ? "音景 · 跟随" : "音景 · "+sound.resolvedSource(visual:scene).title,systemImage:"waveform")
                .font(.caption.weight(.medium)).lineLimit(1).padding(.horizontal,11).padding(.vertical,9)
                .foregroundStyle(scene.accent)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
            .accessibilityLabel("环境声音来源")
            .accessibilityValue(sound.overrideScene == nil ? "跟随背景":sound.resolvedSource(visual:scene).title)
    }
}
