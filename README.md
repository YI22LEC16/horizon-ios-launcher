# LEC启动器

我们的全新 iOS 启动器产品，功能与桌面版对齐。游戏核心基于开源项目 [Horizon](https://github.com/horizon-rust/horizon)（`horizon-rust/horizon`，
Minecraft: Java Edition 26.3 的 Rust 重写）。启动器用 SwiftUI 编写，
无第三方依赖，支持 iPhone 与 iPad（iOS 17+）。

> **非官方产品**，未经 Mojang 或 Microsoft 批准，也不与之关联。
> Minecraft 是 Mojang Synergies AB 的商标。本应用不包含游戏核心，
> 也不分发任何 Mojang 文件；图标与界面图形均为本项目原创绘制。

## 这是什么，不是什么

Horizon 官方目前只有 **Windows / macOS / Linux** 构建，没有 iOS 版；
iOS 也不能下载并运行任意可执行文件。因此这个启动器现阶段是：

- ✅ 一个完整可用的启动器外壳：版本跟踪、更新日志、内容浏览、实例/世界记录、
  服务器状态、设置——与桌面启动器的信息架构对应，数据为真实在线数据；
- ❌ 还不能在 iPhone / iPad 上真正运行游戏。点「开始游戏」会打开就绪清单，
  诚实列出缺失项（账户、iOS 游戏核心、资源准备），不会假装启动。

这个启动器是为 iOS 全新开发的，不是桌面版的移植。要真正开玩，还需要一个能在 iOS 上运行的游戏核心内嵌进 App，见文末路线图。

## 功能

| 标签 | 功能 | 数据来源 |
| --- | --- | --- |
| 首页 | 极光英雄区、实例新建/重命名/删除/选择、世界记录增删、Play 就绪清单 | 本地持久化 |
| 版本 | GitHub Releases 列表（Nightly / 正式版 / 启动器通道筛选）、选择版本、更新日志详情、构建文件清单 | `api.github.com/repos/horizon-rust/horizon/releases` |
| 模组 | 模组 / 整合包 / 资源包 / 光影 / 数据包搜索，加入本地库、移除 | `api.modrinth.com/v2/search` |
| 服务器 | 服务器列表增删（预置官方服务器 `play.playhorizon.dev`）、在线状态/玩家数/版本/MOTD、复制地址 | `api.mcsrvstat.us/3/<地址>` |
| 设置 | 外观（系统/浅/深）、强调色（Horizon 紫等 7 色，与桌面版一致）、自动跟随 Nightly、图形预设、渲染距离、附加游戏参数、官方链接、账户说明 | 本地持久化 |

所有本地数据（实例、服务器、本地库、所选版本、设置）以单个 JSON 保存在
`Application Support/HorizonLauncher/store.json`。

说明与限制：

- **版本资产是桌面构建**，iOS 无法运行，所以版本页只做跟踪与选择，不下载文件。
- **模组只保存元数据**到本地库；文件下载、SHA-512 校验与加载待游戏核心接入后启用。
- **账户未启用**：与桌面版策略相同，Horizon 只允许拥有 Minecraft: Java Edition 的
  Microsoft 账户游玩，不提供离线账号。iOS 登录需要官方 Azure Client ID
  （填入 `Models.swift` 的 `AppConfig.microsoftClientID`），令牌应存系统钥匙串。
- **服务器托管**（桌面版 Servers 页）需要运行 `horizon-server`，iOS 上不支持；
  本应用只做多人列表与状态查询。

## 在 Xcode 中打开与构建

要求：Xcode 15+（Swift 5.9 工具链），iOS 17+ 模拟器或真机。

1. 打开 `HorizonLauncher.xcodeproj`。
2. 选中 `HorizonLauncher` target → *Signing & Capabilities*，
   选择你的开发团队（Personal Team 即可在自己设备上运行）。
   如提示 Bundle ID 冲突，把 `dev.playhorizon.ios.launcher.unofficial`
   改成你自己的反向域名。
3. 选择模拟器或已连接的 iPhone / iPad，运行（⌘R）。

工程说明：手写 `project.pbxproj`，`GENERATE_INFOPLIST_FILE = YES`（无独立
Info.plist），部署目标 iOS 17.0，`TARGETED_DEVICE_FAMILY = 1,2`，无第三方依赖，
无需 CocoaPods / SwiftPM 拉取任何包。

## 架构与文件地图

```
HorizonLauncher/
├── HorizonLauncher.xcodeproj/        # Xcode 工程（含共享 Scheme）
├── HorizonLauncher/
│   ├── HorizonLauncherApp.swift      # @main 入口 + 五标签 RootView
│   ├── Models.swift                  # 本地模型、设置枚举、AppConfig 常量
│   ├── AppStore.swift                # 全局状态 + JSON 持久化（ObservableObject）
│   ├── Services.swift                # GitHub / Modrinth / 服务器状态 API 客户端
│   ├── Theme.swift                   # 配色、极光背景、卡片/徽标等组件、格式化
│   ├── Views/
│   │   ├── HomeView.swift            # 首页：英雄区、实例、世界、就绪清单
│   │   ├── VersionsView.swift        # 版本列表 + 更新日志详情
│   │   ├── ModsView.swift            # Modrinth 搜索 + 本地库
│   │   ├── ServersView.swift         # 服务器列表与状态
│   │   └── SettingsView.swift        # 设置、账户说明、链接、关于
│   └── Assets.xcassets/              # AppIcon（原创图标）+ AccentColor
└── README.md
```

数据流：`AppStore` 是唯一状态源（`@EnvironmentObject` 注入各页面），
任何变更即写回 JSON；网络层为无状态 `async/await` 函数，页面用 `.task` 加载、
下拉刷新、失败显示可重试的错误状态。

## 数据来源与许可

- 上游项目：[horizon-rust/horizon](https://github.com/horizon-rust/horizon)，
  Horizon 原创代码以 LGPL-3.0-or-later 发布（见上游 `LICENSE`）。
  本启动器为独立编写的界面代码，未复制上游素材或 Mojang 文件。
- 版本与更新日志：GitHub Releases API（公开只读）。
- 内容目录：Modrinth 公开 API（与桌面启动器的 Modrinth 搜索方式一致）。
- 服务器状态：api.mcsrvstat.us（第三方公开服务）。
- 官方链接（网站 / Discord / 赞助）来自上游 `launcher/links.json`。

## 路线图：在 iOS 上真正运行游戏

1. **接入游戏核心**：把 Horizon 客户端的 Rust 代码交叉编译到
   `aarch64-apple-ios` / `aarch64-apple-ios-sim`，打包为 XCFramework 随 App 分发
   （iOS 禁止下载执行代码，核心必须内嵌）。图形层 wgpu 在 iOS 上走 Metal，
   需验证渲染、音频、输入（触控/手柄/键鼠）与文件沙盒的适配。
2. **Swift ↔ Rust 桥接**：用 UniFFI 生成绑定，或手写 C FFI 头文件；
   启动器通过桥接传入实例目录、版本、账户会话与图形设置，核心在独立线程运行，
   日志回传到启动器的控制台界面。
3. **Microsoft 登录**：设备代码流程（`login.microsoftonline.com`）→ Xbox Live →
   XSTS → Minecraft Services 所有权校验，与桌面版一致；令牌存钥匙串，
   需要 Horizon 官方 Azure 应用的 Client ID 授权。
4. **资源准备**：与桌面版 `horizon-prepare` 相同，游戏文件必须由用户自己购买的
   Minecraft 26.3 生成并校验哈希，启动器不分发 Mojang 资产；
   iOS 上需设计合规的导入方式（如文件导入 / iCloud Drive）。
5. **内容安装**：Modrinth 文件下载到实例目录并校验 SHA-512，
   模组/整合包/资源包/光影/数据包的启用状态与桌面版格式保持兼容。
6. **分发约束**：App Store 审核（第三方游戏客户端、商标、外部购买）是最大不确定项；
   现实路径可能是 TestFlight / 侧载分发，并需与 Horizon 团队及 Mojang 的
   品牌与 EULA 要求对齐后再考虑上架。

在核心接入之前，本应用的价值是把启动器的信息层（版本、内容、服务器、实例）
先在 iOS 上跑通，并为桥接层预留好状态模型。
