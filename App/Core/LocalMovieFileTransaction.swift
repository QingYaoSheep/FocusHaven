import Foundation

/// A filename is an app-owned copy identity, never a document path or bookmark.
/// The copy operation does not know, replace or delete any previous selection.
struct LocalMovieFileTransaction {
    static let maximumBytes = 300 * 1024 * 1024
    let directory: URL

    enum Failure: LocalizedError {
        case invalidFile, tooLarge, unavailableDirectory, changedSelection, confirmationRequired
        var errorDescription: String? {
            switch self {
            case .invalidFile: "视频文件无效或无法完成完整复制。"
            case .tooLarge: "视频不能超过 300 MB。"
            case .unavailableDirectory: "暂时无法访问应用内的视频副本。"
            case .changedSelection: "视频选择已变化或另一窗口正在操作，请重新打开背景菜单。"
            case .confirmationRequired: "请先确认替换或移除应用内的视频副本。"
            }
        }
    }

    static func ownsFilename(_ filename: String) -> Bool {
        guard filename == (filename as NSString).lastPathComponent,
              filename.hasPrefix("rain-") else { return false }
        let value = filename as NSString
        let ext = value.pathExtension
        guard ["mp4", "mov", "m4v"].contains(ext) else { return false }
        let identity = String(value.deletingPathExtension.dropFirst(5))
        return identity.count == 36 && UUID(uuidString: identity) != nil
    }

    private func directoryIsSafe() -> Bool {
        guard let values = try? directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return false }
        return values.isDirectory == true && values.isSymbolicLink == false
    }

    private func regularFileSize(_ url: URL) -> Int? {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
              values.isRegularFile == true, values.isSymbolicLink == false,
              let size = values.fileSize, size > 0 else { return nil }
        return size
    }

    /// Read-only: merely displaying an old preference never creates a folder.
    func existingURL(for filename: String) -> URL? {
        guard Self.ownsFilename(filename), directoryIsSafe() else { return nil }
        let candidate = directory.appendingPathComponent(filename, isDirectory: false)
        return regularFileSize(candidate) == nil ? nil : candidate
    }

    /// A new same-directory stage is fully copied and checked before rename.
    /// Cancellation or failure can only remove files created by this operation.
    func prepareCopy(from source: URL, expectedBytes: Int, fileExtension: String,
                     checkCancellation: () throws -> Void = {}) throws -> String {
        guard expectedBytes > 0, ["mp4", "mov", "m4v"].contains(fileExtension) else { throw Failure.invalidFile }
        guard expectedBytes <= Self.maximumBytes else { throw Failure.tooLarge }
        try checkCancellation()
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        guard directoryIsSafe() else { throw Failure.unavailableDirectory }
        let identity = UUID().uuidString
        let filename = "rain-" + identity + "." + fileExtension
        let stage = directory.appendingPathComponent(".rain-stage-" + identity + "." + fileExtension)
        let destination = directory.appendingPathComponent(filename)
        guard !manager.fileExists(atPath: stage.path), !manager.fileExists(atPath: destination.path) else {
            throw Failure.changedSelection
        }
        var moved = false
        var keep = false
        defer {
            if !keep {
                try? manager.removeItem(at: stage)
                if moved { try? manager.removeItem(at: destination) }
            }
        }
        try manager.copyItem(at: source, to: stage)
        try checkCancellation()
        guard regularFileSize(stage) == expectedBytes else { throw Failure.invalidFile }
        try manager.moveItem(at: stage, to: destination)
        moved = true
        try checkCancellation()
        guard existingURL(for: filename) != nil else { throw Failure.invalidFile }
        keep = true
        return filename
    }

    /// Only an explicitly selected, valid app copy can be removed. No directory
    /// scans, symlinks, user originals or guessed filenames are removed.
    func removeOwnedCopy(_ filename: String) throws {
        guard let owned = existingURL(for: filename) else { throw Failure.invalidFile }
        try FileManager.default.removeItem(at: owned)
    }
}

/// A process-wide UI owner can hold only one operation. Compare the latest
/// persisted pointer again after awaits and before committing. A stale window
/// can neither clear a new selection nor finish another window's operation.
struct LocalMovieTransactionLease {
    private var token: UUID?
    private var expected: String?
    var isBusy: Bool { token != nil }

    mutating func begin(expected: String, actual: String) -> UUID? {
        guard token == nil, expected == actual else { return nil }
        let next = UUID()
        token = next
        self.expected = expected
        return next
    }
    func permitsCommit(_ token: UUID, actual: String) -> Bool {
        self.token == token && expected == actual
    }
    mutating func finish(_ token: UUID) {
        guard self.token == token else { return }
        self.token = nil
        expected = nil
    }
}
