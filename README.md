# LEC启动器

我们自己的手机启动器。为 iPhone / iPad 而做，个性化、好上手：
打开就是跟你打招呼的首页，你的世界、你的实例、你挑的主题色，都在这里。

用 SwiftUI 编写，无第三方依赖，支持 iOS 17+。

> 非官方产品，未经 Mojang 或 Microsoft 批准，也不与之关联。
> Minecraft 是 Mojang Synergies AB 的商标。本应用不分发任何 Mojang 文件；
> 图标与界面图形均为本项目原创绘制。

## 现在能做什么

- **首页**：按时间打招呼（昵称可改）、「继续游玩」大卡、横滑的实例卡片。
- **版本**：游戏版本（26.3，随引擎固定）、引擎核心、游戏资源、
  启动器自身的状态卡。不用挑版本，桌面版发布包在 iOS 上跑不了。
- **模组**：搜索模组 / 整合包 / 资源包 / 光影 / 数据包，先收藏，
  引擎接入后从收藏里下载启用。
- **服务器**：你常去的服务器列表，实时在线状态、玩家数、版本、MOTD，
  一键复制地址。
- **我的**：头像与昵称、五种主题色（余烬橙 / 薄荷 / 天空蓝 / 蜜桃粉 / 青柠，
  全 App 跟着变）、账号（默认离线账号，「必须使用正版账户」开关）、
  游戏偏好、数据与关于。

所有本地数据（实例、服务器、收藏、设置）以单个 JSON 保存在
`Application Support/HorizonLauncher/store.json`；昵称和主题色存在
UserDefaults。数据只存在这台手机里，不上传。

## 还差什么

游戏核心还没进到手机里，所以现在还不能真正开玩。点「开始游戏」会打开
一份诚实的检查清单：实例、版本、账户、核心、资源，哪步好了、哪步没好，
一目了然，不假装启动。

下一阶段的大事，是把引擎核心带到手机上、装进 LEC启动器 里，
接上账号（默认离线、正版可选）和手机上下载准备的游戏资源。
收藏的模组也会在那时真正下载与校验。

## 数据来源

- 模组内容：Modrinth 公开 API（`api.modrinth.com/v2/search`）。
- 服务器状态：`api.mcsrvstat.us`（第三方公开服务）。
- 游戏核心基于开源项目
  [horizon-rust/horizon](https://github.com/horizon-rust/horizon)
  （Minecraft: Java Edition 26.3 的 Rust 重写，LGPL-3.0-or-later）。

## 在 Xcode 中打开与构建

要求：Xcode 15+，iOS 17+ 模拟器或真机。

1. 打开 `HorizonLauncher.xcodeproj`。
2. 选中 `HorizonLauncher` target → *Signing & Capabilities*，
   选择你的开发团队。Bundle ID 是 `com.lec.launcher`，
   如有冲突改成你自己的。
3. 选择模拟器或已连接的 iPhone / iPad，运行（⌘R）。

也可以用仓库自带的 GitHub Actions（`.github/workflows/build-ios.yml`）
在云端 Mac 上构建未签名 IPA，再用 AltStore / SideStore 签名安装。

## 文件地图

```
HorizonLauncher/
├── HorizonLauncher.xcodeproj/        # Xcode 工程（含共享 Scheme）
├── HorizonLauncher/
│   ├── HorizonLauncherApp.swift      # 入口 + 五个页面（首页/版本/模组/服务器/我的）
│   ├── Models.swift                  # 本地模型、设置、常量
│   ├── AppStore.swift                # 全局状态 + JSON 持久化
│   ├── Services.swift                # Modrinth / 服务器状态 API
│   ├── Theme.swift                   # 余烬落日视觉：配色、主题色、卡片、像素点缀
│   ├── Views/
│   │   ├── HomeView.swift            # 首页看板 + 开始游戏检查清单
│   │   ├── VersionsView.swift        # 游戏/引擎/资源/启动器状态卡
│   │   ├── ModsView.swift            # 模组搜索 + 收藏
│   │   ├── ServersView.swift         # 服务器列表与状态
│   │   └── SettingsView.swift        # 我的：资料、个性化、账户、偏好
│   └── Assets.xcassets/              # AppIcon（原创图标）+ AccentColor
└── README.md
```
