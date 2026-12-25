import ActivityKit
import SwiftUI
import WidgetKit

private let accent = Color(red: 0.67, green: 0.93, blue: 0.82)

private struct RunningTimeText: View {
    let state: FocusActivityAttributes.ContentState
    let stale: Bool

    var body: some View {
        Group {
            if state.isFinished || (stale && state.deadline != nil) {
                Text("00:00")
            } else if state.isRunning, let end = state.deadline, let start = state.rangeStart, start < end {
                Text(timerInterval: start...end, countsDown: true, showsHours: true)
            } else if state.isRunning, let origin = state.countUpOrigin {
                Text(origin, style: .timer)
            } else {
                let value = max(0, state.seconds)
                Text(value >= 3600 ? String(format: "%d:%02d:%02d", value / 3600, value / 60 % 60, value % 60) : String(format: "%02d:%02d", value / 60, value % 60))
            }
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.5).multilineTextAlignment(.trailing)
        .accessibilityLabel("专注计时")
    }
}

struct FocusHavenLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(accent.opacity(0.13))
                    Image(systemName: "leaf.fill").font(.title2.weight(.medium)).foregroundStyle(accent)
                }.frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 4) {
                    Text(context.attributes.appName).font(.caption).foregroundStyle(accent)
                    Text(context.isStale && context.state.deadline != nil ? "计时结束" : context.state.phaseTitle).font(.headline)
                    Text(context.state.isRunning ? "正在进行" : "已暂停").font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                RunningTimeText(state: context.state, stale: context.isStale)
                    .font(.system(size: 27, weight: .light, design: .rounded))
                    .frame(maxWidth: 112, alignment: .trailing)
                    .foregroundStyle(accent)
            }.padding(16)
                .activityBackgroundTint(Color(red: 0.07, green: 0.15, blue: 0.16))
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.appName, systemImage: "leaf.fill").foregroundStyle(accent).font(.caption.weight(.semibold))
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RunningTimeText(state: context.state, stale: context.isStale)
                        .font(.headline).foregroundStyle(accent)
                        .frame(maxWidth: 85)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.isStale && context.state.deadline != nil ? "计时结束" : context.state.phaseTitle)
                        Spacer()
                        Text(context.state.isRunning ? "点按返回静屿" : "已暂停")
                            .font(.caption2).foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.isRunning ? "leaf.fill" : "pause.fill").foregroundStyle(accent)
            } compactTrailing: {
                RunningTimeText(state: context.state, stale: context.isStale)
                    .font(.caption.weight(.medium)).foregroundStyle(accent).frame(width: 57)
            } minimal: {
                Image(systemName: "timer").foregroundStyle(accent)
            }.keylineTint(accent)
        }
    }
}

@main struct FocusHavenWidgetBundle: WidgetBundle {
    var body: some Widget { FocusHavenLiveActivity() }
}
