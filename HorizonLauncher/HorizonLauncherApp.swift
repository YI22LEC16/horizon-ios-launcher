import SwiftUI

@main
struct HorizonLauncherApp: App {
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(colorScheme)
                .tint(Theme.accent(store.settings.accent))
        }
    }

    private var colorScheme: ColorScheme? {
        switch store.settings.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// 五个主标签，与桌面启动器的 Play / Versions / Mods / Servers / Settings 对应。
struct RootView: View {
    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("首页", systemImage: "play.fill") }
            VersionsView()
                .tabItem { Label("版本", systemImage: "shippingbox.fill") }
            ModsView()
                .tabItem { Label("模组", systemImage: "puzzlepiece.extension.fill") }
            ServersView()
                .tabItem { Label("服务器", systemImage: "server.rack") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
    }
}
