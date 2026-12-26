import Foundation
import UserNotifications

struct TimerNotificationSettingsSnapshot: Sendable {
    let authorizationStatus: UNAuthorizationStatus
    let soundEnabled: Bool
}

/// All calls including synchronous Objective-C entry points are made by the
/// notification worker. No UserNotificationCenter IPC is invoked on MainActor.
enum SystemTimerNotifications {
    static func makeWorker() -> TimerNotificationWorker {
        TimerNotificationWorker(remove: {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["session-complete"])
        }, add: { title, seconds, completion in
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = "静屿 · 留一点时间给自己"
            content.sound = .default
            let request = UNNotificationRequest(identifier: "session-complete", content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false))
            UNUserNotificationCenter.current().add(request) { error in
                completion(error?.localizedDescription)
            }
        })
    }

    static func settings(using worker: TimerNotificationWorker) async -> TimerNotificationSettingsSnapshot {
        await withCheckedContinuation { continuation in
            worker.perform {
                UNUserNotificationCenter.current().getNotificationSettings { settings in
                    continuation.resume(returning: .init(authorizationStatus: settings.authorizationStatus,
                        soundEnabled: settings.soundSetting == .enabled))
                }
            }
        }
    }

    static func requestAuthorization(using worker: TimerNotificationWorker) async -> String? {
        await withCheckedContinuation { continuation in
            worker.perform {
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, error in
                    continuation.resume(returning: error?.localizedDescription)
                }
            }
        }
    }
}
