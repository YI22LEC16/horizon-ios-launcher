import Foundation
import UIKit

/// 外壳与我们自己引擎入口（lec-engine-ios，C 接口 lec_engine_*）之间的桥。
///
/// 定位：根据 horizon-rust/horizon 开发移植的 iOS 启动器；除必要引擎
/// 移植外其余从零自写，不照搬其他启动器源码，只借鉴思路。
///
/// 引擎静态库接进构建后，`lec_engine_start` 由我们的 Rust 入口 crate
/// 提供；纯外壳构建里没有引擎库，`engineAvailable` 为 false，首页显示
/// 诚实状态，不假装启动。方向：启动器竖屏，`gameMode` 为 true 时
/// LecAppDelegate 只允许横屏。
enum EngineBridge {

    /// 引擎库是否已接进这个构建（集成构建带 LEC_ENGINE 编译标记）。
    #if LEC_ENGINE
    private(set) static var engineAvailable = true
    #else
    private(set) static var engineAvailable = false
    #endif

    /// 是否在游戏画面中（决定横竖屏锁定）。
    private(set) static var gameMode = false

    static func setEngineAvailable() {
        engineAvailable = true
        ensureDirectories()
        syncAccountSettings()
        ensureOfflineProfile()
    }

    /// 启动器先把目录建好：horizon-mods 不等资源下载，导入直接放进去。
    static func ensureDirectories() {
        let fm = FileManager.default
        for name in ["horizon-mods", "account", "saves"] {
            try? fm.createDirectory(
                at: documents.appendingPathComponent(name, isDirectory: true),
                withIntermediateDirectories: true)
        }
    }

    // MARK: - 启动

    /// 点「开始游戏」：对齐账号后切横屏，交棒给我们的引擎入口。
    /// 返回给用户看的状态文案（诚实，不假装）。
    @discardableResult
    static func launchGame() -> String {
        ensureDirectories()
        syncAccountSettings()
        ensureOfflineProfile()
        guard engineAvailable else {
            return "引擎移植中：标题画面里程碑还没到这个包里"
        }
        setGameMode(true)
        return "正在进入游戏…"
    }

    /// 资源是否已准备好（问我们自己的引擎入口）。
    static var engineResourcesReady: Bool {
        #if LEC_ENGINE
        return lec_engine_resources_ready(documents.path) == 1
        #else
        return false
        #endif
    }

    /// 真进引擎：主线程调用 lec_engine_start，阻塞到引擎退出。
    /// 返回 2 = 资源没准备好（引擎没启动），0 = 引擎已退出。
    static func startEngine() -> Int32 {
        ensureDirectories()
        syncAccountSettings()
        ensureOfflineProfile()
        #if LEC_ENGINE
        return lec_engine_start(documents.path, playerName)
        #else
        return 2
        #endif
    }

    static func exitGame() {
        setGameMode(false)
    }

    private static func setGameMode(_ on: Bool) {
        gameMode = on
        let scenes = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
        for scene in scenes {
            scene.requestGeometryUpdate(
                .iOS(interfaceOrientations: on ? .landscape : .portrait))
            scene.windows.first?.rootViewController?
                .setNeedsUpdateOfSupportedInterfaceOrientations()
        }
    }

    // MARK: - 账号（离线默认，正版可选）

    static var requireGenuineAccount: Bool {
        UserDefaults.standard.bool(forKey: "lec.requireGenuineAccount")
    }

    /// 离线游戏名：英文/数字/下划线、≤16 字符，昵称「用户」不能直接用。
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

    static func syncAccountSettings() {
        let json = "{\n  \"必须使用正版账户\": \(requireGenuineAccount ? "true" : "false")\n}\n"
        try? json.write(to: documents.appendingPathComponent("account-settings.json"),
                        atomically: true, encoding: .utf8)
    }

    /// 确保有一个启用的离线账号文件（Documents/account/*.json，
    /// 格式 name/uuid/skin/cape/slim/active，与用户给的示例一致）。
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

    // MARK: - 资源准备（我们自己的流程）

    struct AssembleResult {
        let code: Int32
        let missing: Int
        let message: String
    }

    /// 还缺几张核心数据表；没组装过返回 -1。
    static var prepareMissingCount: Int {
        #if LEC_ENGINE
        return Int(lec_prepare_missing_count(documents.path))
        #else
        return -1
        #endif
    }

    /// 后台跑我们自己的 Rust 组装器，进度回调给界面。
    static func assembleResources(
        progress: @escaping (Double, String) -> Void
    ) async -> AssembleResult {
        #if LEC_ENGINE
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let box = PrepareProgressBox(progress)
                var errorBuffer = [CChar](repeating: 0, count: 512)
                let code = lec_prepare_assemble(
                    documents.path,
                    { context, fraction, message in
                        guard let context else { return }
                        let box = Unmanaged<PrepareProgressBox>
                            .fromOpaque(context).takeUnretainedValue()
                        let text = message.map { String(cString: $0) } ?? ""
                        box.report(Double(fraction), text)
                    },
                    Unmanaged.passUnretained(box).toOpaque(),
                    &errorBuffer,
                    Int32(errorBuffer.count))
                let message = String(cString: errorBuffer)
                continuation.resume(returning: AssembleResult(
                    code: code,
                    missing: prepareMissingCount,
                    message: message))
            }
        }
        #else
        return AssembleResult(code: 4, missing: -1,
                              message: "这个包里还没接引擎库，不能组装资源。")
        #endif
    }

    // MARK: - 状态

    /// 游戏资源是否真的齐了（清单在且核心表齐，问我们自己的入口）。
    static var resourcesReady: Bool {
        engineResourcesReady
    }

    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
}

#if LEC_ENGINE
/// 进度回调的盒子：C 回调通过不透明指针找回 Swift 闭包。
final class PrepareProgressBox {
    private let report: (Double, String) -> Void
    init(_ report: @escaping (Double, String) -> Void) { self.report = report }
    func report(_ fraction: Double, _ message: String) { report(fraction, message) }
}

// 我们自己的引擎入口 C 接口（engine/lec-engine-ios）。
@_silgen_name("lec_engine_resources_ready")
func lec_engine_resources_ready(_ gameDir: UnsafePointer<CChar>) -> Int32

@_silgen_name("lec_prepare_missing_count")
func lec_prepare_missing_count(_ gameDir: UnsafePointer<CChar>) -> Int32

@_silgen_name("lec_prepare_assemble")
func lec_prepare_assemble(
    _ gameDir: UnsafePointer<CChar>,
    _ progress: (@convention(c) (UnsafeMutableRawPointer?, Float,
                                 UnsafePointer<CChar>?) -> Void)?,
    _ context: UnsafeMutableRawPointer?,
    _ errorOut: UnsafeMutablePointer<CChar>?,
    _ errorCapacity: Int32
) -> Int32

@_silgen_name("lec_engine_start")
func lec_engine_start(_ gameDir: UnsafePointer<CChar>,
                      _ playerName: UnsafePointer<CChar>) -> Int32
#endif
