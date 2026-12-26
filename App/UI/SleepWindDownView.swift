import SwiftUI

/// The background gradually darkens from the one shared sound deadline.
/// No UIScreen brightness change, system settings or separate wake timer.
struct SleepDimmingLayer:View {
    @Bindable var sound:AmbientSound
    @AppStorage("appearance.sleepDim") private var base=0.24
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimFinal") private var final=0.78
    @AppStorage("sleep.dimLead") private var lead=10
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @AppStorage("appearance.economyRendering") private var economy=false
    @AppStorage("appearance.cinematicMotion") private var cinematic=true
    var body:some View {
        Group {
            if let start=SleepWindDownPolicy.firstDimmingUpdate(deadline:sound.sleepTimer.deadline,now:.now,
                           enabled:autoDim,foreground:phase == .active,fadeMinutes:lead) {
                // A future periodic schedule draws once now and starts regular
                // updates only at the actual visual fade boundary.
                TimelineView(.periodic(from:start,by:1)) {time in
                    shade(remaining:sound.sleepTimer.remaining(at:time.date),completed:false)
                }
            } else {
                shade(remaining:sound.sleepTimer.isActive ? sound.sleepTimer.remaining(at:.now):nil,
                      completed:sound.sleepCompletedAt != nil)
            }
        }.ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
    }
    private func shade(remaining:Double?,completed:Bool)->some View {
        let visual=SleepWindDownPolicy.visual(base:base,final:final,enabled:autoDim,fadeMinutes:lead,
                                               remaining:remaining,completed:completed)
        return Color.black.opacity(visual.dim)
            .animation(MotionPolicy.allowsElaborate(enabled:cinematic,reduceMotion:reduceMotion,economy:economy,
                                                    lowPower:ProcessInfo.processInfo.isLowPowerModeEnabled)
                       ? .easeInOut(duration:0.8):nil,value:visual.dim)
    }
}

struct SleepWindDownSettings:View {
    let sound:AmbientSound
    let accent:Color
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimFinal") private var final=0.78
    @AppStorage("sleep.dimLead") private var lead=10
    @AppStorage("sleep.blankOnComplete") private var blank=false
    var body:some View {
        DisclosureGroup {
            VStack(alignment:.leading,spacing:10) {
                Toggle("助眠最后阶段自动渐暗",isOn:$autoDim).tint(accent)
                if autoDim {
                    Picker("最后阶段",selection:$lead) {
                        ForEach(SleepWindDownPolicy.fadeOptions,id:\.self) {v in Text("\(v) 分钟").tag(v)}
                    }
                    HStack {
                        Text("最终暗度").font(.caption)
                        Slider(value:$final,in:0.5...0.85).tint(accent).accessibilityLabel("助眠最终背景暗度")
                        Text("\(Int(final*100))%").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                }
                SleepNightWindowPicker(sound:sound).tint(accent)
                Text("夜旅静听只关闭背景渲染，继续播放环境音；可为本次恢复背景，不改变手动静听。")
                    .font(.caption2).foregroundStyle(.secondary)
                Toggle("结束时进入纯黑屏",isOn:$blank).tint(accent)
                Text("结束黑屏仅在助眠全屏生效，轻触恢复。不会锁定设备，也不改系统亮度。")
                    .font(.caption2).foregroundStyle(.secondary)
            }.padding(.top,7)
        } label: {
            Label("渐暗与结束方式",systemImage:"moon.haze.fill")
                .font(.subheadline.weight(.medium))
        }.tint(accent)
    }
}

struct SleepNightWindowPicker:View {
    let sound:AmbientSound
    var body:some View {
        Picker("夜旅自动静听",selection:Binding(get:{sound.sleepNightWindowMinutes},
                                                   set:{sound.setSleepNightWindowMinutes($0)})) {
            ForEach(SleepNightWindowState.leadOptions,id:\.self) { minutes in
                Text(minutes == 0 ? "关闭": "最后 \(minutes) 分钟").tag(minutes)
            }
        }
    }
}

/// An automatic window can be dismissed for this deadline without writing
/// the manual quiet preference or changing playback.
struct SleepNightWindowRestoreButton:View {
    let sound:AmbientSound
    let accent:Color
    var body:some View {
        Button {sound.restoreSleepNightWindow()} label: {
            Image(systemName:"photo").font(.headline).frame(width:42,height:42)
                .foregroundStyle(accent)
        }.buttonStyle(.glass)
            .accessibilityLabel("本次恢复背景")
    }
}

struct SleepWindDownQuickMenu:View {
    let accent:Color
    @AppStorage("sleep.autoDim") private var autoDim=true
    @AppStorage("sleep.dimLead") private var lead=10
    @AppStorage("sleep.blankOnComplete") private var blank=false
    var body:some View {
        Menu {
            Toggle("自动渐暗",isOn:$autoDim)
            Picker("渐暗阶段",selection:$lead) {
                ForEach(SleepWindDownPolicy.fadeOptions,id:\.self) {v in Text("\(v) 分钟").tag(v)}
            }
            Toggle("结束时纯黑屏",isOn:$blank)
        } label: {
            Image(systemName:"moon.haze.fill").font(.caption)
                .foregroundStyle(autoDim ? accent:.white.opacity(0.65)).padding(8)
        }.buttonStyle(.plain).glassEffect(.regular.interactive(),in:Capsule())
            .accessibilityLabel("渐暗与结束方式")
    }
}

/// Explicit opt-in. The black app screen is only shown for a naturally
/// completed deadline, and a single touch dismisses that exact event.
struct SleepCompletionCurtain:View {
    let dismiss:()->Void
    var body:some View {
        Button(action:dismiss) {
            Color.black.ignoresSafeArea().overlay {
                Text("轻触恢复").font(.caption2).foregroundStyle(.white.opacity(0.15))
            }
        }.buttonStyle(.plain).ignoresSafeArea()
            .accessibilityLabel("助眠已结束，恢复界面")
            .accessibilityHint("仅恢复显示，不会重新播放环境音")
            .accessibilityAddTraits([.isButton,.isModal])
    }
}
