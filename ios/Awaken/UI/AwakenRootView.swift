import SwiftUI

struct AwakenRootView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab: Tab
    @State private var triedConnecting = false

    private enum Tab: Hashable {
        case home, log, schedule, settings

        init?(url: URL) {
            guard url.scheme?.lowercased() == "awaken", url.path.isEmpty || url.path == "/" else { return nil }
            switch url.host?.lowercased() {
            case "home": self = .home
            case "schedule": self = .schedule
            default: return nil
            }
        }
    }

    init(model: AppModel, initialURL: URL? = nil) {
        self.model = model
        _selectedTab = State(initialValue: initialURL.flatMap(Tab.init(url:)) ?? .home)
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
            HomeView(model: model, openJournal: { selectedTab = .log }, openSchedule: { selectedTab = .schedule })
                .nightTabBar()
                .tabItem { Label("Home", systemImage: "house") }
                .tag(Tab.home)

            JournalView(
                nights: model.nights,
                loadError: model.journalLoadError,
                save: { try model.saveManualNight(wakeDate: $0, bedtime: $1, wakeTime: $2) },
                remove: { try model.removeManualNight(wakeDate: $0) }
            )
            .nightTabBar()
            .tabItem { Label("Log", systemImage: "book.closed") }
            .tag(Tab.log)

            ScheduleView(
                wake: model.scheduleWakeMinutes, need: model.sleepNeedMinutes, isEstimate: model.nights.isEmpty
            )
            .nightTabBar()
            .tabItem { Label("Schedule", systemImage: "waveform.path") }
            .tag(Tab.schedule)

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
