import Foundation
import SwiftUI

@main
struct AwakenApp: App {
    @State private var model = Self.makeModel()

    var body: some Scene {
        WindowGroup {
            AwakenRootView(model: model)
        }
    }

    private static func makeModel() -> AppModel {
        #if DEBUG && targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        if let index = arguments.firstIndex(of: "--ui-testing"),
           let value = arguments.dropFirst(index + 1).first,
           let runID = UUID(uuidString: value),
           let preferences = UserDefaults(suiteName: "awaken.uitest.\(runID)") {
            let journal = FileManager.default.temporaryDirectory
                .appendingPathComponent(runID.uuidString, isDirectory: true)
                .appendingPathComponent("manual-sleep.json")
            let model = AppModel(preferences: preferences, journalURL: journal)
            if arguments.contains("--sleep-source-fixtures") { model.loadSleepSourceFixtures() }
            if let goal = ProcessInfo.processInfo.environment["AWAKEN_TEST_SLEEP_NEED"].flatMap(Int.init) {
                model.sleepNeedMode = .manual
                model.setManualSleepNeed(goal)
            }
            return model
        }
        #endif
        return AppModel()
    }
}
