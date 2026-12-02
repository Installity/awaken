import SwiftUI

struct AwakenRootView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = Tab.sleep
    @State private var triedConnecting = false

    private enum Tab: Hashable {
        case sleep, energy, log, settings

        init?(url: URL) {
            guard url.scheme?.lowercased() == "awaken", url.path.isEmpty || url.path == "/" else { return nil }
            switch url.host?.lowercased() {
            case "home": self = .sleep
            case "schedule": self = .energy
            default: return nil
            }
        }
    }

    var body: some View {
        Group {
            if model.hasCompletedOnboarding {
                tabs
            } else {
                HealthWelcomeView(
                    healthAvailable: model.isHealthAvailable,
                    isConnecting: model.isSyncing,
                    connectionError: triedConnecting && !model.isSyncing ? model.healthStatusMessage : nil,
                    connect: {
                        triedConnecting = true
                        Task { await model.requestHealthAccess() }
                    },
                    finish: { model.skipHealthOnboarding() }
                )
            }
        }
        .foregroundStyle(NightPalette.ink)
        .tint(NightPalette.sky)
        .preferredColorScheme(.dark)
        .onOpenURL { url in
            if let tab = Tab(url: url) { selectedTab = tab }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active {
                Task { await model.refreshOnForeground() }
            }
        }
    }

    private var tabs: some View {
        TabView(selection: $selectedTab) {
            SleepHomeView(
                model: model,
                openLog: { selectedTab = .log },
                openEnergy: { selectedTab = .energy },
                openSettings: { selectedTab = .settings }
            )
            .nightTabBar()
            .tabItem { Label("Sleep", systemImage: "moon.stars") }
            .tag(Tab.sleep)

            ScheduleView(
                wake: model.scheduleWakeMinutes, need: model.sleepNeedMinutes, isEstimate: model.nights.isEmpty
            )
            .nightTabBar()
            .tabItem { Label("Energy", systemImage: "waveform.path") }
            .tag(Tab.energy)

            JournalView(
                nights: model.nights, debtMinutes: model.debtMinutes,
                loadError: model.journalLoadError,
                save: { try model.saveManualNight(wakeDate: $0, bedtime: $1, wakeTime: $2) },
                remove: { try model.removeManualNight(wakeDate: $0) }
            )
            .nightTabBar()
            .tabItem { Label("Log", systemImage: "book.closed") }
            .tag(Tab.log)

            SettingsView(model: model)
                .nightTabBar()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(Tab.settings)
        }
    }
}

private extension View {
    func nightTabBar() -> some View {
        toolbarBackground(NightPalette.panel, for: .tabBar)
            .toolbarBackground(.visible, for: .tabBar)
    }
}
