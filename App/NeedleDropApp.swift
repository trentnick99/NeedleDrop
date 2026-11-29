import SwiftData
import SwiftUI

@main
struct NeedleDropApp: App {
    @State private var recognizer = Recognizer()
    @State private var player = PreviewPlayer()
    @State private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(recognizer)
                .environment(player)
                .environment(settings)
        }
        .modelContainer(for: LookupRecord.self, inMemory: Demo.isActive)
    }
}

struct RootView: View {
    @State private var tab = Demo.initialTab
    @Environment(\.modelContext) private var context

    enum AppTab: Hashable { case listen, remember, history, settings }

    var body: some View {
        TabView(selection: $tab) {
            ListenView(openSettings: { tab = .settings })
                .tabItem { Label("Listen", systemImage: "waveform") }
                .tag(AppTab.listen)
            RememberView(openSettings: { tab = .settings })
                .tabItem { Label("Remember", systemImage: "sparkle.magnifyingglass") }
                .tag(AppTab.remember)
            HistoryView()
                .tabItem { Label("History", systemImage: "clock") }
                .tag(AppTab.history)
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
                .tag(AppTab.settings)
        }
        .task {
            if Demo.isActive { Demo.seed(context) }
        }
    }
}
