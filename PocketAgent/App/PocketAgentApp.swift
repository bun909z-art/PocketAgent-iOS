import SwiftUI

@main
struct PocketAgentApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(appState)
                .tint(appState.accentColor)
                .preferredColorScheme(appState.preferences.appearanceMode.colorScheme)
        }
    }
}
