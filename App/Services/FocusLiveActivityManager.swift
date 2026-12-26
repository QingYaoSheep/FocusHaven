import ActivityKit
import Foundation
import Observation
import UIKit

@MainActor @Observable final class FocusLiveActivityManager {
    private(set) var errorMessage: String?
    private(set) var supported = ActivityAuthorizationInfo().areActivitiesEnabled
    @ObservationIgnored private var pending: Request?
    @ObservationIgnored private var worker: Task<Void, Never>?

    private struct Request {
        var enabled: Bool
        var isRunning: Bool
        var state: FocusActivityAttributes.ContentState?
    }

    func sync(_ session: FocusSession, enabled: Bool, now: Date = .now) {
        supported = ActivityAuthorizationInfo().areActivitiesEnabled
        let activeOrPaused = session.isRunning || (session.elapsedAt(now) > 0 && !session.finishedCountdown)
        let state: FocusActivityAttributes.ContentState? = activeOrPaused ? .init(
            phaseTitle: session.activeRoute != nil ? (session.isStudyPhase ? "专注旅途" : "中途停靠") :
                (session.mode == .pomodoro ? session.phase.title : session.mode.title),
            rangeStart: session.deadline.map { $0.addingTimeInterval(-session.duration) },
            deadline: session.deadline,
            countUpOrigin: session.mode == .stopwatch && session.isRunning ? now.addingTimeInterval(-session.elapsedAt(now)) : nil,
            seconds: session.displaySeconds(at: now),
            isRunning: session.isRunning,
            isFinished: false
        ) : nil
        pending = Request(enabled: enabled && supported, isRunning: session.isRunning, state: state)
        // Coalesce rapid updates and serialize ActivityKit calls so pauses or resets
        // always win over previous state changes.
        guard worker == nil else { return }
        worker = Task { [weak self] in
            guard let self else { return }
            while let request = self.pending {
                self.pending = nil
                await self.apply(request)
            }
            self.worker = nil
        }
    }

    private func apply(_ request: Request) async {
        let allActivities = Activity<FocusActivityAttributes>.activities
        guard request.enabled, let state = request.state else {
            let finished = FocusActivityAttributes.ContentState(
                phaseTitle: "计时结束", rangeStart: nil, deadline: nil, countUpOrigin: nil,
                seconds: 0, isRunning: false, isFinished: true)
            for activity in allActivities {
                await activity.end(ActivityContent(state: finished, staleDate: nil), dismissalPolicy: .immediate)
            }
            errorMessage = nil
            return
        }
        let content = ActivityContent(state: state, staleDate: state.deadline, relevanceScore: 0.8)
        if let first = allActivities.first {
            await first.update(content)
            for duplicate in allActivities.dropFirst() {
                await duplicate.end(ActivityContent(state: state, staleDate: nil), dismissalPolicy: .immediate)
            }
            errorMessage = nil
        } else if request.isRunning, UIApplication.shared.applicationState == .active {
            do {
                _ = try Activity<FocusActivityAttributes>.request(
                    attributes: FocusActivityAttributes(appName: "静屿"),
                    content: content,
                    pushType: nil
                )
                errorMessage = nil
            } catch {
                errorMessage = "无法创建实时活动，请检查系统锁屏实时活动设置。"
            }
        }
    }
}
