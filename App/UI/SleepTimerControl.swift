import SwiftUI

struct SleepTimerControl: View {
    @Bindable var sound: AmbientSound
    let scene: AmbientScene
    var body: some View {
        Menu {
            ForEach([15, 30, 45, 60, 90, 120], id: \.self) { minutes in
                Button("\(minutes) 分钟") { sound.startSleepTimer(minutes: minutes, scene: scene) }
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
        .accessibilityHint("选择时间，到时环境音会渐弱并停止")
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
