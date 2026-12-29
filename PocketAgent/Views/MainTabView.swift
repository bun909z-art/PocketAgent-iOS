import SwiftUI

struct MainTabView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $appState.selectedTab) {
            ChatView()
                .tabItem {
                    Label(appState.l10n.tabChat, systemImage: "bubble.left.and.bubble.right.fill")
                }
                .tag(AppTab.chat)

            SessionsView()
                .tabItem {
                    Label(appState.l10n.tabSessions, systemImage: "clock.arrow.circlepath")
                }
                .tag(AppTab.sessions)

            ChannelsView()
                .tabItem {
                    Label(appState.l10n.tabChannels, systemImage: "key.horizontal.fill")
                }
                .badge(appState.hasAnyReadyChannel ? (nil as String?) : "!")
                .tag(AppTab.channels)

            AgentsView()
                .tabItem {
                    Label(appState.l10n.tabAgents, systemImage: "cpu.fill")
                }
                .tag(AppTab.agents)

            SettingsView()
                .tabItem {
                    Label(appState.l10n.tabSettings, systemImage: "slider.horizontal.3")
                }
                .tag(AppTab.settings)
        }
    }
}
