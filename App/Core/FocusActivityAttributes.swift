import ActivityKit
import Foundation

/// Shared with the WidgetKit extension; no homework titles or personal notes are
/// shown on the Lock Screen, and no network/push token is requested.
struct FocusActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var phaseTitle: String
        var rangeStart: Date?
        var deadline: Date?
        var countUpOrigin: Date?
        var seconds: Int
        var isRunning: Bool
        var isFinished: Bool
        // Optional so the system can still decode activities from older builds.
        var waitingForNext:Bool? = nil

        enum DisplayStatus:Equatable {
            case running,paused,waiting,cutoff,finished
            var title:String {
                switch self {
                case .running:return "正在进行"
                case .paused:return "已暂停"
                case .waiting:return "等待续程"
                case .cutoff:return "已到截止 · 返回查看"
                case .finished:return "实时显示已结束"
                }
            }
            var symbol:String {
                switch self {
                case .running:return "leaf.fill"
                case .paused:return "pause.fill"
                case .waiting:return "arrow.forward.circle"
                case .cutoff:return "clock"
                case .finished:return "timer"
                }
            }
        }
        var safePhaseTitle:String {
            // Never display an arbitrary string decoded from old/system data.
            switch phaseTitle {
            case "专注旅途","中途停靠","专注","短休息","长休息","倒计时","正计时","番茄钟","专注计时":
                return phaseTitle
            default:return "专注计时"
            }
        }
        func displayStatus(stale:Bool)->DisplayStatus {
            if isFinished {return .finished}
            if stale && deadline != nil {return .cutoff}
            if waitingForNext == true {return .waiting}
            return isRunning ? .running:.paused
        }
    }
    var appName: String
}
