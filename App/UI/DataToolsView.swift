import SwiftUI
import UniformTypeIdentifiers

struct StudyExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .commaSeparatedText] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw StudyBackup.BackupError.invalid }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct DataToolsView: View {
    var store: StudyStore
    @AppStorage("focus.dailyGoalMinutes") private var goalMinutes = 120
    @State private var exportDocument: StudyExportDocument?
    @State private var exportType: UTType = .json
    @State private var exportName = ""
    @State private var exporting = false
    @State private var importing = false
    @State private var importingData = false
    @State private var pendingBackup: StudyBackup?
    @State private var confirmRestore = false
    @State private var status: String?
    @State private var issue: String?

    var body: some View {
        Form {
            Section("本地备份") {
                Button("导出学习备份", systemImage: "square.and.arrow.up") {
                    prepareBackup()
                }
                Button("从备份恢复", systemImage: "arrow.down.document") {
                    importing = true
                }.disabled(importingData)
                if importingData { ProgressView("检查备份文件…") }
                Text("JSON 备份包含学习任务、计时状态、专注历史和每日目标，不包含本次停靠书签。导出不会暂停正在进行的计时，恢复后计时处于暂停状态。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("学习记录") {
                Button("导出最近 30 天 CSV", systemImage: "tablecells") {
                    let snapshot = StudyBackup(session: store.session, tasks: store.tasks, dailyGoalMinutes: goalMinutes)
                    exportDocument = StudyExportDocument(data: snapshot.studyCSV())
                    exportType = .commaSeparatedText
                    exportName = "静屿-30天专注记录"
                    exporting = true
                }
                Text("CSV 仅包含每日总专注分钟与番茄钟轮数，可在 Numbers、Excel 等打开。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Section("隐私") {
                Text("文件由你选择保存在「文件」等位置。静屿不会上传数据。备份不包含 Apple Music 歌曲、账号信息或导入的视频。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let status { Section { Text(status).foregroundStyle(Color(red:0.67,green:0.93,blue:0.82)) } }
        }
        .navigationTitle("学习数据").navigationBarTitleDisplayMode(.inline)
        .fileExporter(isPresented: $exporting, document: exportDocument, contentType: exportType, defaultFilename: exportName) { result in
            switch result {
            case .success: status = "导出成功"
            case .failure(let error): issue = error.localizedDescription
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url):
                importingData = true
                Task {
                    do {
                        let backup = try await Task.detached(priority: .userInitiated) {
                            let granted = url.startAccessingSecurityScopedResource()
                            defer { if granted { url.stopAccessingSecurityScopedResource() } }
                            if let count = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, count > StudyBackup.maxBytes {
                                throw StudyBackup.BackupError.tooLarge
                            }
                            return try StudyBackup.decode(Data(contentsOf: url))
                        }.value
                        pendingBackup = backup
                        confirmRestore = true
                    } catch { issue = error.localizedDescription }
                    importingData = false
                }
            case .failure(let error): issue = error.localizedDescription
            }
        }
        .confirmationDialog("替换当前学习数据？", isPresented: $confirmRestore, titleVisibility: .visible) {
            Button("确认恢复并替换", role: .destructive) {
                if let backup = pendingBackup {
                    store.restoreBackup(backup)
                    goalMinutes = backup.dailyGoalMinutes
                    status = "恢复完成：\(backup.tasks.count) 项任务"
                }
                pendingBackup = nil
            }
            Button("取消", role: .cancel) { pendingBackup = nil }
        } message: {
            if let backup = pendingBackup {
                Text("备份包含 \(backup.tasks.count) 项任务及专注记录，将替换当前本机学习数据。建议先导出当前数据。")
            }
        }
        .alert("学习数据", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("好", role: .cancel) { issue = nil }
        } message: { Text(issue ?? "") }
    }

    private func prepareBackup() {
        do {
            let backup = StudyBackup(session: store.session, tasks: store.tasks, dailyGoalMinutes: goalMinutes)
            exportDocument = StudyExportDocument(data: try backup.encoded())
            exportType = .json
            exportName = "静屿-学习备份"
            exporting = true
        } catch { issue = error.localizedDescription }
    }
}
