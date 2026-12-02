import SwiftUI

struct AwakenRootView: View {
    let model: AppModel

    @Environment(\.scenePhase) private var scenePhase
    @State private var selectedTab = Tab.home
    @State private var triedConnecting = false

    private enum Tab: Hashable {
        case home, log, schedule, settings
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
            guard url.scheme?.lowercased() == "awaken", url.path.isEmpty || url.path == "/" else { return }
            switch url.host?.lowercased() {
            case "home": selectedTab = .home
            case "schedule": selectedTab = .schedule
            default: break
            }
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
