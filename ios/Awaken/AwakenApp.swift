import Foundation
import SwiftUI

@main
struct AwakenApp: App {
    @State private var model = Self.makeModel()

    var body: some Scene {
        WindowGroup {
            AwakenRootView(model: model, initialURL: Self.testLaunchURL)
        }
    }

    private static func makeModel() -> AppModel {
        #if DEBUG && targetEnvironment(simulator)
        if let runID = testRunID,
           let preferences = UserDefaults(suiteName: "awaken.uitest.\(runID)") {
            let journal = FileManager.default.temporaryDirectory
                .appendingPathComponent(runID.uuidString, isDirectory: true)
                .appendingPathComponent("manual-sleep.json")
            return AppModel(preferences: preferences, journalURL: journal)
        }
        #endif
        return AppModel()
    }

    private static var testLaunchURL: URL? {
        #if DEBUG && targetEnvironment(simulator)
        if testRunID != nil, let value = launchValue(after: "--ui-test-deep-link") {
            return URL(string: value)
        }
        #endif
        return nil
    }

    #if DEBUG && targetEnvironment(simulator)
    private static var testRunID: UUID? {
        launchValue(after: "--ui-testing").flatMap(UUID.init(uuidString:))
    }

    private static func launchValue(after argument: String) -> String? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument) else { return nil }
        return arguments.dropFirst(index + 1).first
    }
    #endif
}
