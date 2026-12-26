import Foundation

/// Portable, local-only backup for test installs and data migration.
/// No imported environment videos, Apple Music account data or credentials.
struct StudyBackup: Codable, Equatable {
    static let currentSchema = 1
    static let maxBytes = 8 * 1024 * 1024
    var schemaVersion = StudyBackup.currentSchema
    let exportedAt: Date
    var session: FocusSession
    var tasks: [StudyTask]
    var dailyGoalMinutes: Int

    enum BackupError: LocalizedError {
        case tooLarge, unsupported, invalid
        var errorDescription: String? {
            switch self {
            case .tooLarge: "备份文件不能大于 8 MB。"
            case .unsupported: "此备份版本尚不支持，请更新静屿后重试。"
            case .invalid: "备份数据无效或损坏，原有学习数据未改变。"
            }
        }
    }

    /// Freeze a copy, never pause or change the currently running timer.
    init(session: FocusSession, tasks: [StudyTask], dailyGoalMinutes: Int, at now: Date = .now) {
        self.exportedAt = now
        var snapshot = session
        snapshot.pause(at: now)
        // A transient private return cue is intentionally not a portable note.
        snapshot.clearContinuationCue()
        self.session = snapshot
        self.tasks = tasks
        self.dailyGoalMinutes = dailyGoalMinutes
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        var portable=self
        portable.session.clearContinuationCue()
        let data = try encoder.encode(portable)
        guard data.count <= Self.maxBytes else { throw BackupError.tooLarge }
        return data
    }

    static func decode(_ data: Data) throws -> StudyBackup {
        guard data.count <= maxBytes else { throw BackupError.tooLarge }
        // Check the schema separately so future formats produce a useful error.
        struct Header: Decodable { var schemaVersion: Int }
        let decoder = JSONDecoder()
        guard let header = try? decoder.decode(Header.self, from: data) else { throw BackupError.invalid }
        guard header.schemaVersion == currentSchema else { throw BackupError.unsupported }
        guard var backup = try? decoder.decode(StudyBackup.self, from: data),
              backup.exportedAt.timeIntervalSinceReferenceDate.isFinite,
              backup.tasks.count <= 10000,
              Set(backup.tasks.map(\.id)).count == backup.tasks.count,
              (15...480).contains(backup.dailyGoalMinutes),
              backup.session.isValidForBackup,
              backup.tasks.allSatisfy({ task in
                  !task.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && task.title.count <= 160 &&
                  (task.notes?.count ?? 0) <= 500 && (task.estimatedMinutes == nil || task.validEstimatedMinutes != nil) && task.createdAt.timeIntervalSinceReferenceDate.isFinite &&
                  (task.dueDate?.timeIntervalSinceReferenceDate.isFinite ?? true) &&
                  (task.completedAt?.timeIntervalSinceReferenceDate.isFinite ?? true)
              })
        else { throw BackupError.invalid }
        // Even externally produced backups never start a timer on import.
        if backup.session.isRunning { backup.session.pause(at: backup.exportedAt) }
        backup.session.clearContinuationCue()
        return backup
    }

    /// Human-readable date and precise study minutes; no task titles unless
    /// explicitly exported through the user's local JSON backup.
    func studyCSV(now: Date = .now, calendar: Calendar = .current) -> Data {
        var rows = ["\u{FEFF}日期,专注分钟,完成番茄钟轮数"]
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        for day in session.focusDays(ending: now, count: 30, calendar: calendar) {
            let minutes = String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), day.seconds / 60)
            rows.append("\(formatter.string(from: day.date)),\(minutes),\(session.completedRounds(on: day.date, calendar: calendar))")
        }
        return Data(rows.joined(separator: "\r\n").utf8)
    }
}
