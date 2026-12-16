import SwiftUI
import UIKit

@main
struct HorizonLauncherApp: App {
    @UIApplicationDelegateAdaptor(LecAppDelegate.self) private var appDelegate
    @StateObject private var store = AppStore()
    @AppStorage("lec.theme") private var themeRaw = LecThemeChoice.ember.rawValue

    private var theme: LecThemeChoice {
        LecThemeChoice(rawValue: themeRaw) ?? .ember
    }

    init() {
        // horizon-mods 等目录启动器先建好，不等资源下载。
        EngineBridge.ensureDirectories()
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

/// 方向锁定：启动器竖屏，进游戏（EngineBridge.gameMode）横屏锁定。
final class LecAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?)
        -> UIInterfaceOrientationMask {
        EngineBridge.gameMode ? .landscape : .portrait
    }
}

/// LEC启动器的五个页面：首页 / 游戏设置 / 模组 / 服务器 / 我的。
struct RootView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            HomeView(selectedTab: $selectedTab)
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(0)
            GameSettingsView()
                .tabItem { Label("游戏设置", systemImage: "slider.horizontal.3") }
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
