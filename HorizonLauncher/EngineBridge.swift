import Foundation
import SwiftUI
import UIKit

/// 外壳与引擎层之间的桥。
///
/// 集成构建里，引擎侧入口（NCLR 的 main_l1 machinery）会调用
/// `LECEngineBridge.setEngineAvailable()` 并把 `makeShellViewController()`
/// 作为根界面覆盖在引擎启动器之上；点「开始游戏」时外壳发
/// `LECLaunchGame` 通知，引擎侧走它原有的账号检查 → 资源准备 →
/// `horizon_ios_run` 流程。纯外壳构建里没人监听，`engineAvailable`
/// 为 false，首页仍显示诚实的就绪说明。
@objc(LECEngineBridge)
final class EngineBridge: NSObject {

    private(set) static var engineAvailable = false

    @objc static func setEngineAvailable() {
        engineAvailable = true
        syncAccountSettings()
        ensureOfflineProfile()
        syncModsToEngine()
    }

    /// 集成构建的根界面：我们自己的 SwiftUI 外壳。
    @objc static func makeShellViewController() -> UIViewController {
        // Called from the engine entry on the main thread.
        MainActor.assumeIsolated { makeShellViewControllerOnMain() }
    }

    @MainActor
    private static func makeShellViewControllerOnMain() -> UIViewController {
        let store = AppStore()
        let themeRaw = UserDefaults.standard.string(forKey: "lec.theme")
            ?? LecThemeChoice.ember.rawValue
        let theme = LecThemeChoice(rawValue: themeRaw) ?? .ember
        let root = RootView()
            .environmentObject(store)
            .environment(\.lecAccent, theme.color)
            .preferredColorScheme(.dark)
            .tint(theme.color)
        let host = UIHostingController(rootView: root)
        host.view.backgroundColor = UIColor(red: 0.09, green: 0.05, blue: 0.03, alpha: 1)
        return host
    }

    // MARK: - 启动

    /// 点「开始游戏」：先把账号/模组对齐到引擎期望的位置，再通知引擎侧启动。
    static func launchGame() {
        syncAccountSettings()
        ensureOfflineProfile()
        syncModsToEngine()
        NotificationCenter.default.post(name: Notification.Name("LECLaunchGame"),
                                        object: nil)
    }

    /// 打开引擎侧的设置界面（正版登录、触控布局、下载中心等功能入口）。
    static func showEngineSettings() {
        NotificationCenter.default.post(name: Notification.Name("LECShowEngineUI"),
                                        object: nil)
    }

    // MARK: - 账号

    static var requireGenuineAccount: Bool {
        UserDefaults.standard.bool(forKey: "lec.requireGenuineAccount")
    }

    /// 离线游戏名：引擎要求英文/数字/下划线、≤16 字符，昵称「用户」不能直接用。
    static var playerName: String {
        let raw = UserDefaults.standard.string(forKey: "lec.playerName") ?? ""
        return isValidPlayerName(raw) ? raw : "Player"
    }

    static func isValidPlayerName(_ name: String) -> Bool {
        guard !name.isEmpty, name.count <= 16 else { return false }
        let allowed = CharacterSet(charactersIn:
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_")
        return name.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    /// 把「必须使用正版账户」开关写到引擎读的 account-settings.json。
    /// 默认关 = 允许离线账号（用户定的方案）。
    static func syncAccountSettings() {
        let json = "{\n  \"必须使用正版账户\": \(requireGenuineAccount ? "true" : "false")\n}\n"
        try? json.write(to: documents.appendingPathComponent("account-settings.json"),
                        atomically: true, encoding: .utf8)
    }

    /// 确保有一个启用的离线账号文件（Documents/account/*.json，
    /// 格式 name/uuid/skin/cape/slim/active，与用户给的示例一致）。
    /// 已有启用账号时只更新名字，不动皮肤/披风。
    static func ensureOfflineProfile() {
        let dir = documents.appendingPathComponent("account", isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)

        var activeFile: URL?
        var activeJSON: [String: Any] = [:]
        let files = (try? fm.contentsOfDirectory(at: dir,
                        includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension.lowercased() == "json" {
            guard let data = try? Data(contentsOf: file),
                  let json = (try? JSONSerialization.jsonObject(with: data))
                        as? [String: Any] else { continue }
            if (json["active"] as? Bool) == true {
                activeFile = file
                activeJSON = json
                break
            }
        }

        var profile = activeJSON
        profile["name"] = playerName
        if profile["uuid"] == nil { profile["uuid"] = "" }
        if profile["skin"] == nil { profile["skin"] = "" }
        if profile["cape"] == nil { profile["cape"] = "" }
        if profile["slim"] == nil { profile["slim"] = false }
        profile["active"] = true

        let target = activeFile ?? dir.appendingPathComponent("lec.json")
        if let data = try? JSONSerialization.data(
            withJSONObject: profile, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: target, options: .atomic)
        }
    }

    // MARK: - 模组

    /// 把外壳导入的模组（Documents/Mods）同步到引擎读的
    /// Documents/horizon-mods，尊重开关：启用的复制过去，关掉的移除。
    static func syncModsToEngine() {
        let fm = FileManager.default
        let source = documents.appendingPathComponent("Mods", isDirectory: true)
        let target = documents.appendingPathComponent("horizon-mods", isDirectory: true)
        try? fm.createDirectory(at: source, withIntermediateDirectories: true)
        try? fm.createDirectory(at: target, withIntermediateDirectories: true)

        var enabled: [String: Bool] = [:]
        if let data = try? Data(contentsOf: source.appendingPathComponent("mods.json")),
           let meta = (try? JSONSerialization.jsonObject(with: data))
                as? [String: [String: Any]] {
            for (name, record) in meta {
                enabled[name] = (record["enabled"] as? Bool) ?? true
            }
        }

        let files = (try? fm.contentsOfDirectory(at: source,
                        includingPropertiesForKeys: nil)) ?? []
        for file in files {
            let ext = file.pathExtension.lowercased()
            guard ext == "hmod" || ext == "zip" else { continue }
            let destination = target.appendingPathComponent(file.lastPathComponent)
            if enabled[file.lastPathComponent] ?? true {
                if fm.fileExists(atPath: destination.path) {
                    try? fm.removeItem(at: destination)
                }
                try? fm.copyItem(at: file, to: destination)
            } else if fm.fileExists(atPath: destination.path) {
                try? fm.removeItem(at: destination)
            }
        }
    }

    // MARK: - 状态

    /// 游戏资源是否已在设备上准备好。
    static var resourcesReady: Bool {
        let resources = documents.appendingPathComponent("horizon-client/26.3")
        return FileManager.default.fileExists(
            atPath: resources.appendingPathComponent("horizon-resources.json").path)
    }

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}
