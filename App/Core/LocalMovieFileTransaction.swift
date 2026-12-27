import Foundation

/// A filename is an app-owned copy identity, never a document path or bookmark.
/// The copy operation does not know, replace or delete any previous selection.
struct LocalMovieFileTransaction {
    static let maximumBytes = 300 * 1024 * 1024
    let directory: URL

    enum Failure: LocalizedError {
        case invalidFile, tooLarge, unavailableDirectory, changedSelection, confirmationRequired, incompatibleOrientation, companionPresent
        var errorDescription: String? {
            switch self {
            case .invalidFile: "视频文件无效或无法完成完整复制。"
            case .tooLarge: "视频不能超过 300 MB。"
            case .unavailableDirectory: "暂时无法访问应用内的视频副本。"
            case .changedSelection: "视频选择已变化或另一窗口正在操作，请重新打开背景菜单。"
            case .confirmationRequired: "请先确认替换或移除应用内的视频副本。"
            case .incompatibleOrientation: "需要一段真实横向和一段真实竖向的可播放本地影片；近方形画面不能配对。"
            case .companionPresent: "请先明确移除补充画幅，再更换或移除主视频。"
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

    func existingSize(for filename:String)->Int? {
        guard let url=existingURL(for:filename) else {return nil}
        return regularFileSize(url)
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

/// Native oriented dimensions, measured from the track's preferred
/// transform, not its container name, advertised aspect or device rotation.
struct LocalMovieOrientedFormat:Codable,Equatable {
    enum Orientation:String,Codable,Equatable {case portrait,landscape}
    let width:Double
    let height:Double
    var orientation:Orientation? {
        guard width.isFinite,height.isFinite,width>0,height>0,width<=32768,height<=32768 else {return nil}
        if width>height*1.01 {return .landscape}
        if height>width*1.01 {return .portrait}
        return nil
    }
}

/// One atomic optional association, bound to the old, unchanged primary
/// AppStorage filename. It contains only app-copy identities and verified
/// dimensions. A stale/malformed association never names an authorized copy.
struct LocalMoviePairSelection:Codable,Equatable {
    static let defaultsKey="rain.moviePair.v1"
    let primary:String
    let companion:String
    let primaryFormat:LocalMovieOrientedFormat
    let companionFormat:LocalMovieOrientedFormat

    var valid:Bool {
        guard LocalMovieFileTransaction.ownsFilename(primary),LocalMovieFileTransaction.ownsFilename(companion),
              primary != companion,let first=primaryFormat.orientation,let second=companionFormat.orientation else {return false}
        return first != second
    }
    static func withinBudget(primaryBytes:Int,companionBytes:Int)->Bool {
        let maximum=LocalMovieFileTransaction.maximumBytes
        return primaryBytes>0 && companionBytes>0 && companionBytes<=maximum && primaryBytes<=maximum-companionBytes
    }
    static func decode(_ raw:String,primary:String)->Self? {
        guard !raw.isEmpty,raw.utf8.count<=2048,
              let value=try? JSONDecoder().decode(Self.self,from:Data(raw.utf8)),
              value.valid,value.primary==primary,value.encoded()==raw else {return nil}
        return value
    }
    func encoded()->String? {
        guard valid else {return nil}
        let encoder=JSONEncoder();encoder.outputFormatting=[.sortedKeys]
        guard let data=try? encoder.encode(self) else {return nil}
        return String(data:data,encoding:.utf8)
    }
    /// The actual window aperture decides. Near-square windows and invalid
    /// geometry fall back to the primary without guessing a third source.
    func filename(width:Double,height:Double)->String {
        guard valid,let wanted=LocalMovieOrientedFormat(width:width,height:height).orientation else {return primary}
        return primaryFormat.orientation==wanted ? primary:companion
    }
}

/// A transient, explicit local-background choice. It has no file path or
/// persisted ticket. The current shared defaults are read again before any
/// async candidate can become the selected background.
struct LocalMovieSelectionSnapshot:Equatable {
    let workspace:String
    let scene:String
    let filename:String
    let pairRaw:String
    let onlineReference:String
    let usesLocal:Bool
    let usesOnline:Bool
    let framing:String
    let photos:Bool
    let bundledRain:Bool
    let liveVideos:Bool
    let highDefinition:Bool
    let train:Bool
    let rainLighting:String
    let rainIntensity:Int
    let focusQuiet:Bool
    let sleepQuiet:Bool
    let focusStill:Bool
    let sleepStill:Bool

    static func capture(defaults:UserDefaults = .standard)->Self {
        func flag(_ key:String,_ fallback:Bool)->Bool {
            defaults.object(forKey:key)==nil ? fallback:defaults.bool(forKey:key)
        }
        return Self(workspace:defaults.string(forKey:"workspace.mode") ?? "focus",
                    scene:defaults.string(forKey:"scene.v1") ?? "rain",
                    filename:defaults.string(forKey:"rain.videoFilename") ?? "",
                    pairRaw:defaults.string(forKey:LocalMoviePairSelection.defaultsKey) ?? "",
                    onlineReference:defaults.string(forKey:"rain.bilibiliURL") ?? "",
                    usesLocal:flag("rain.useVideo",false),usesOnline:flag("rain.useBilibili",false),
                    framing:defaults.string(forKey:"rain.localMoviePresentation") ?? "complete",
                    photos:flag("appearance.photoScenes",true),bundledRain:flag("rain.bundledVideo",true),
                    liveVideos:flag("appearance.liveSceneVideos",true),highDefinition:flag("appearance.hdScenes",true),
                    train:flag("appearance.trainJourney",true),
                    rainLighting:defaults.string(forKey:"appearance.rainLighting") ?? "overcast",
                    rainIntensity:defaults.object(forKey:"rain.intensity")==nil ? 1:defaults.integer(forKey:"rain.intensity"),
                    focusQuiet:flag("focus.quietWindow",false),sleepQuiet:flag("sleep.quietWindow",false),
                    focusStill:flag("focus.stillScene",false),sleepStill:flag("sleep.stillScene",false))
    }
    var selectedSpaceQuietOrStill:Bool {
        workspace=="sleep" ? sleepQuiet || sleepStill:focusQuiet || focusStill
    }
}

/// Inspect only the selected, single, already authorized app-owned movie.
/// The exact selection remains in memory and is never printed or persisted.
struct LocalMovieInspectionRequest:Equatable,Identifiable {
    let id:UUID
    let selection:LocalMovieSelectionSnapshot
    init?(selection:LocalMovieSelectionSnapshot,owner:FocusWorkspaceMode,id:UUID=UUID()) {
        guard selection.workspace==owner.rawValue,selection.scene=="rain",selection.usesLocal,
              !selection.usesOnline,selection.pairRaw.isEmpty,!selection.selectedSpaceQuietOrStill,
              LocalMovieFileTransaction.ownsFilename(selection.filename) else {return nil}
        self.id=id;self.selection=selection
    }
    func permits(current:LocalMovieSelectionSnapshot,activeID:UUID?,owner:FocusWorkspaceMode,visible:Bool)->Bool {
        guard visible,activeID==id,current==selection else {return false}
        return Self(selection:current,owner:owner,id:id)==self
    }
}

/// Compute true centered fit/fill for an explicit viewport. No image decode,
/// stretch or invented measurement of the current physical window.
struct LocalMovieInspectionGeometry:Equatable {
    let fit:LocalMovieFrame
    let fill:LocalMovieFrame
    let retainedArea:Double
    init?(format:LocalMovieOrientedFormat,width:Double,height:Double) {
        guard format.orientation != nil,width.isFinite,height.isFinite,width>0,height>0,
              width<=32768,height<=32768,
              let fit=LocalMoviePresentation.complete.frame(width:width,height:height,sourceWidth:format.width,sourceHeight:format.height),
              let fill=LocalMoviePresentation.fill.frame(width:width,height:height,sourceWidth:format.width,sourceHeight:format.height)
        else {return nil}
        let area=width*height/(fill.width*fill.height)
        guard area.isFinite,area>0,area<=1.0000001 else {return nil}
        self.fit=fit;self.fill=fill;self.retainedArea=min(1,area)
    }
}

/// Read-only identity for one explicitly selected, already-owned local
/// movie's manual still view. Never carries the external URL or source path.
struct LocalMovieStillIdentity:Hashable {
    let workspace:FocusWorkspaceMode
    let filename:String

    static func capture(defaults:UserDefaults = .standard,selectedFilename:String?=nil)->Self? {
        let workspaceKey=defaults.string(forKey:"workspace.mode") ?? "focus"
        let primary=defaults.string(forKey:"rain.videoFilename") ?? ""
        let filename=selectedFilename ?? primary
        if filename != primary {
            guard LocalMoviePairSelection.decode(defaults.string(forKey:LocalMoviePairSelection.defaultsKey) ?? "",
                                                 primary:primary)?.companion==filename else {return nil}
        }
        guard let workspace=FocusWorkspaceMode(rawValue:workspaceKey),
              (defaults.string(forKey:"scene.v1") ?? "rain")=="rain",
              defaults.bool(forKey:"rain.useVideo"),!defaults.bool(forKey:"rain.useBilibili"),
              LocalMovieFileTransaction.ownsFilename(filename) else {return nil}
        let prefix=workspace == .sleep ? "sleep":"focus"
        guard defaults.bool(forKey:prefix+".stillScene"),!defaults.bool(forKey:prefix+".quietWindow") else {return nil}
        return Self(workspace:workspace,filename:filename)
    }
}

/// A cancelled, superseded or changed choice is never revived by later
/// returning to the old snapshot. Native picker inactivity is not cancellation.
struct LocalMovieImportIntent:Equatable {
    enum Phase:Equatable {case confirmation,picker,copy}
    let id:UUID
    let snapshot:LocalMovieSelectionSnapshot
    let companion:Bool
    private(set) var phase:Phase
    private(set) var removeConfirmed=false
    private(set) var invalidated=false
    var expected:String {snapshot.filename}

    init(snapshot:LocalMovieSelectionSnapshot,replacing:Bool,id:UUID=UUID(),companion:Bool=false) {
        self.snapshot=snapshot; self.id=id;self.companion=companion
        phase=replacing ? .confirmation:.picker
    }
    mutating func invalidate() {invalidated=true}
    /// Same reconciliation used by the actual owner and the native file
    /// transaction fixture. A later matching snapshot never revives this ID.
    mutating func reconcile(activeID:UUID?,current:LocalMovieSelectionSnapshot,eligible:Bool)->Bool {
        guard let activeID,permits(id:activeID,phase:phase,current:current,eligible:eligible) else {
            invalidate();return false
        }
        return true
    }
    func permits(id:UUID,phase:Phase,current:LocalMovieSelectionSnapshot,eligible:Bool)->Bool {
        !invalidated && self.id==id && self.phase==phase && snapshot==current &&
            current.pairRaw.isEmpty && (!companion || LocalMovieFileTransaction.ownsFilename(current.filename)) &&
            eligible && !current.selectedSpaceQuietOrStill
    }
    mutating func confirm(id:UUID,current:LocalMovieSelectionSnapshot,eligible:Bool)->Bool {
        guard permits(id:id,phase:.confirmation,current:current,eligible:eligible) else {return false}
        removeConfirmed=true;phase = .picker
        return true
    }
    mutating func beginCopy(id:UUID,current:LocalMovieSelectionSnapshot,eligible:Bool)->Bool {
        guard permits(id:id,phase:.picker,current:current,eligible:eligible) else {return false}
        phase = .copy
        return true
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
