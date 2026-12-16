import SwiftUI

@main
struct HorizonLauncherApp: App {
    @StateObject private var store = AppStore()
    @AppStorage("lec.theme") private var themeRaw = LecThemeChoice.ember.rawValue

    private var theme: LecThemeChoice {
        LecThemeChoice(rawValue: themeRaw) ?? .ember
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environment(\.lecAccent, theme.color)
                .preferredColorScheme(.dark)
                .tint(theme.color)
        }
    }
}

/// LEC启动器的五个页面：首页 / 版本 / 模组 / 服务器 / 我的。
struct RootView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(selectedTab: $selectedTab)
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(0)
            VersionsView()
                .tabItem { Label("版本", systemImage: "shippingbox.fill") }
                .tag(1)
            ModsView()
                .tabItem { Label("模组", systemImage: "puzzlepiece.extension.fill") }
                .tag(2)
            ServersView()
                .tabItem { Label("服务器", systemImage: "antenna.radiowaves.left.and.right") }
                .tag(3)
            SettingsView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
                .tag(4)
        }
    }
}
