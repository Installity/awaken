import AwakenCore
import Foundation

enum WidgetSnapshotStore {
    static func read() -> WidgetSnapshot? {
        guard let file = fileURL else { return nil }
        return read(from: file)
    }

    // True only when a changed snapshot was persisted.
    static func write(_ snapshot: WidgetSnapshot) -> Bool {
        guard let file = fileURL, read(from: file) != snapshot else { return false }
        do {
            var folder = file.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var resources = URLResourceValues()
            resources.isExcludedFromBackup = true
            try folder.setResourceValues(resources)
            try JSONEncoder().encode(snapshot).write(
                to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
            )
            return true
        } catch {
            return false
        }
    }

    private static func read(from file: URL) -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: data)
    }

    private static var fileURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "AwakenWidgetAppGroup") as? String,
              !group.isEmpty else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("WidgetCache", isDirectory: true)
            .appendingPathComponent("snapshot.json")
    }
}
