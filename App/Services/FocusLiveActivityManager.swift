import ActivityKit
import Foundation
import Observation
import UIKit

@MainActor @Observable final class FocusLiveActivityManager {
    private(set) var errorMessage: String?
    private(set) var supported = ActivityAuthorizationInfo().areActivitiesEnabled
    @ObservationIgnored private var pending: Request?
    @ObservationIgnored private var worker: Task<Void, Never>?
    @ObservationIgnored private var didReconcileDisabled=false

    private struct Request {
        var enabled: Bool
        var canCreate: Bool
        var state: FocusActivityAttributes.ContentState?
    }

    func sync(_ session: FocusSession,arrival:FocusArrivalSnapshot?=nil,enabled: Bool, now: Date = .now) {
        // A fresh launch with the preference disabled must clean up an
        // orphaned existing activity. Subsequent disabled session changes
        // do not need ActivityKit IPC. Re-enable/disable resets this gate.
        if !enabled {
            guard !didReconcileDisabled else {return}
            didReconcileDisabled=true
        } else {didReconcileDisabled=false}
        supported = ActivityAuthorizationInfo().areActivitiesEnabled
        let projection=FocusActivitySnapshot(session:session,arrival:arrival,now:now)
        let state=projection.map { value in
            FocusActivityAttributes.ContentState(phaseTitle:value.phase.rawValue,rangeStart:value.rangeStart,
                deadline:value.deadline,countUpOrigin:value.countUpOrigin,seconds:value.seconds,
                isRunning:value.status == .running,isFinished:false,waitingForNext:value.status == .waiting)
        }
        pending = Request(enabled: enabled && supported,canCreate:projection?.canCreate == true,state:state)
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
                phaseTitle: "专注计时", rangeStart: nil, deadline: nil, countUpOrigin: nil,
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
        } else if request.canCreate,UIApplication.shared.applicationState == .active,
                  state.deadline.map({$0>Date.now}) ?? (state.countUpOrigin != nil) {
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
        } else {errorMessage=nil}
    }
}
