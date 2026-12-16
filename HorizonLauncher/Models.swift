import Foundation

// MARK: - 本地数据模型（全部 Codable，持久化为 JSON，见 AppStore）

/// 一个游戏实例：独立的世界、选项与内容包集合，对应桌面启动器的 Instances。
struct GameInstance: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    /// 图标色（十六进制，如 "#7C3AED"），对应桌面版的实例图标颜色。
    var colorHex: String
    /// 该实例固定使用的版本 tag；nil 表示跟随启动器所选版本。
    var pinnedVersionTag: String?
    var worlds: [WorldItem]
    var totalPlayMinutes: Int
    var lastPlayedAt: Date?
    var createdAt: Date

    init(id: UUID = UUID(),
         name: String,
         colorHex: String = "#7C3AED",
         pinnedVersionTag: String? = nil,
         worlds: [WorldItem] = [],
         totalPlayMinutes: Int = 0,
         lastPlayedAt: Date? = nil,
         createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.pinnedVersionTag = pinnedVersionTag
        self.worlds = worlds
        self.totalPlayMinutes = totalPlayMinutes
        self.lastPlayedAt = lastPlayedAt
        self.createdAt = createdAt
    }
}

/// 实例内的一个世界（本地记录；真正的存档由游戏核心管理）。
struct WorldItem: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var mode: String          // 生存 / 创造 / 极限
    var seed: String
    var lastPlayedAt: Date?

    init(id: UUID = UUID(), name: String, mode: String = "生存",
         seed: String = "", lastPlayedAt: Date? = nil) {
        self.id = id
        self.name = name
        self.mode = mode
        self.seed = seed
        self.lastPlayedAt = lastPlayedAt
    }
}

/// 多人游戏服务器列表中的一条（对应桌面版的 servers.dat 列表）。
struct ServerEntry: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var address: String       // host 或 host:port
    var addedAt: Date

    init(id: UUID = UUID(), name: String, address: String, addedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.address = address
        self.addedAt = addedAt
    }
}

/// 从 Modrinth 加入本地库的内容（仅保存元数据，iOS 上暂不下载/执行文件）。
struct InstalledItem: Identifiable, Codable, Equatable {
    var id: String            // Modrinth project_id
    var slug: String
    var title: String
    var kind: String          // mod / modpack / resourcepack / shader / datapack
    var iconURL: String?
    var author: String
    var addedAt: Date
}

// MARK: - 设置

enum AppearanceChoice: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var label: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }
}

/// 强调色，与桌面启动器的配色选项一致（默认 Horizon 紫）。
enum AccentChoice: String, Codable, CaseIterable, Identifiable {
    case violet, blue, teal, green, amber, red, pink
    var id: String { rawValue }
    var label: String {
        switch self {
        case .violet: return "Horizon 紫"
        case .blue: return "蓝"
        case .teal: return "青"
        case .green: return "绿"
        case .amber: return "琥珀"
        case .red: return "红"
        case .pink: return "粉"
        }
    }
    var hex: String {
        switch self {
        case .violet: return "#7C3AED"
        case .blue: return "#2563EB"
        case .teal: return "#0D9488"
        case .green: return "#16A34A"
        case .amber: return "#D97706"
        case .red: return "#DC2626"
        case .pink: return "#DB2777"
        }
    }
}

enum GraphicsPreset: String, Codable, CaseIterable, Identifiable {
    case performance, balanced, quality, ultra
    var id: String { rawValue }
    var label: String {
        switch self {
        case .performance: return "性能"
        case .balanced: return "均衡"
        case .quality: return "画质"
        case .ultra: return "极致"
        }
    }
    var detail: String {
        switch self {
        case .performance: return "优先帧率，适合旧设备"
        case .balanced: return "帧率与画质兼顾（推荐）"
        case .quality: return "更高渲染距离与动态光源"
        case .ultra: return "最高画质，耗电与发热明显"
        }
    }
}

struct LauncherSettings: Codable, Equatable {
    var appearance: AppearanceChoice = .dark
    var accent: AccentChoice = .violet
    var autoUpdate: Bool = true
    /// 渲染距离（区块），对应游戏的 render-distance。
    var renderDistance: Double = 12
    var graphicsPreset: GraphicsPreset = .balanced
    /// 附加游戏参数（桌面版 game_args 的对应项，核心接入后生效）。
    var extraGameArgs: String = ""
}

/// 持久化的整体状态。
struct PersistedState: Codable {
    var instances: [GameInstance]
    var servers: [ServerEntry]
    var installedItems: [InstalledItem]
    var selectedInstanceID: UUID?
    var selectedVersionTag: String?
    var settings: LauncherSettings
}

// MARK: - 全局常量

enum AppConfig {
    /// 上游仓库与站点（来自 launcher/links.json）。
    static let repoSlug = "horizon-rust/horizon"
    static let websiteURL = URL(string: "https://playhorizon.dev")!
    static let discordURL = URL(string: "https://discord.gg/playhorizon")!
    static let sponsorURL = URL(string: "https://opencollective.com/horizonrust")!
    static let repoURL = URL(string: "https://github.com/horizon-rust/horizon")!
    static let officialServerAddress = "play.playhorizon.dev"

    /// Microsoft 登录所需的 Azure 应用 Client ID。
    /// 桌面启动器在构建时注入 HORIZON_MSA_CLIENT_ID；iOS 版需要 Horizon 官方
    /// 为本应用注册（或授权复用）一个 Client ID 后填到这里，登录流程才能启用。
    /// 留空时账户区只显示说明，不提供离线账号（与桌面版策略一致）。
    static let microsoftClientID = ""

    static let launcherVersion = "0.1.0"
    static let userAgent = "HorizonLauncher-iOS/\(launcherVersion) (unofficial; +https://github.com/horizon-rust/horizon)"
}
