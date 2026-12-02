import AwakenCore
import Foundation

struct WidgetSnapshotStore {
    private let fileURL: URL?

    init(overrideURL: URL? = nil) {
        fileURL = overrideURL ?? Self.sharedFileURL
    }

    func read() -> WidgetSnapshot? {
        guard let file = fileURL else { return nil }
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    // True only when a changed snapshot was persisted.
    func write(_ snapshot: WidgetSnapshot) throws -> Bool {
        guard let file = fileURL else { throw CocoaError(.fileWriteNoPermission) }
        guard read() != snapshot else { return false }
        var folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try folder.setResourceValues(resources)
        try JSONEncoder().encode(snapshot).write(
            to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
        return true
    }

    private static var sharedFileURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AwakenWidgetAppGroup") as? String,
              !group.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("WidgetCache", isDirectory: true)
            .appendingPathComponent("snapshot.json")
    }
}
