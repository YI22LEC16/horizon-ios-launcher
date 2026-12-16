import SwiftUI

/// 设置：外观、强调色、更新、图形、账户说明、链接与关于。
struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var showingResetConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                accountSection
                appearanceSection
                updateSection
                graphicsSection
                linksSection
                dataSection
                aboutSection
            }
            .navigationTitle("设置")
            .confirmationDialog("清除全部本地数据？",
                                isPresented: $showingResetConfirm,
                                titleVisibility: .visible) {
                Button("清除并恢复默认", role: .destructive) {
                    store.resetAllData()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("实例、世界记录、服务器列表、本地库、所选版本与设置都会被删除，并恢复为首次启动状态。此操作不可撤销。")
            }
        }
    }

    // MARK: - 账户

    private var accountSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.badge.questionmark")
                    .font(.title2)
                    .foregroundColor(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text("未登录")
                        .font(.headline)
                    Text("需要拥有 Minecraft: Java Edition 的 Microsoft 账户")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            Text(accountExplanation)
                .font(.caption)
                .foregroundColor(.secondary)
        } header: {
            Text("账户")
        }
    }

    private var accountExplanation: String {
        if AppConfig.microsoftClientID.isEmpty {
            return "与桌面版相同，Horizon 只允许用拥有正版 Java 版的 Microsoft 账户游玩，不提供离线账号。iOS 登录（设备代码流程）需要 Horizon 官方为本应用提供 Azure Client ID 并填入 AppConfig.microsoftClientID，之后即可启用登录与所有权校验。令牌将保存在系统钥匙串中。"
        }
        return "已配置 Azure Client ID。登录流程（设备代码 + 所有权校验）将在游戏核心接入时一并启用；令牌保存在系统钥匙串中。"
    }

    // MARK: - 外观

    private var appearanceSection: some View {
        Section {
            Picker("外观", selection: $store.settings.appearance) {
                ForEach(AppearanceChoice.allCases) { choice in
                    Text(choice.label).tag(choice)
                }
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 10) {
                Text("强调色")
                HStack(spacing: 14) {
                    ForEach(AccentChoice.allCases) { choice in
                        Button {
                            store.settings.accent = choice
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: choice.hex))
                                    .frame(width: 34, height: 34)
                                if store.settings.accent == choice {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundColor(.white)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(choice.label)
                    }
                }
                Text("当前：\(store.settings.accent.label)，与桌面启动器的配色选项一致。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.vertical, 4)
        } header: {
            Text("外观")
        }
    }

    // MARK: - 更新

    private var updateSection: some View {
        Section {
            Toggle("自动跟随最新 Nightly", isOn: $store.settings.autoUpdate)
            HStack {
                Text("当前选择版本")
                Spacer()
                Text(store.selectedVersionTag ?? "未选择")
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        } header: {
            Text("更新")
        } footer: {
            Text("开启后，未手动选择版本时会自动选中最新 Nightly（与桌面版默认行为一致）。App 本身的更新通过 App Store / TestFlight 分发。")
        }
    }

    // MARK: - 图形与游戏

    private var graphicsSection: some View {
        Section {
            Picker("图形预设", selection: $store.settings.graphicsPreset) {
                ForEach(GraphicsPreset.allCases) { preset in
                    Text(preset.label).tag(preset)
                }
            }
            Text(store.settings.graphicsPreset.detail)
                .font(.caption)
                .foregroundColor(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("渲染距离")
                    Spacer()
                    Text("\(Int(store.settings.renderDistance)) 区块")
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
                Slider(value: $store.settings.renderDistance, in: 4...32, step: 1)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("附加游戏参数")
                TextField("如 --render-distance 16", text: $store.settings.extraGameArgs)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .font(.callout.monospaced())
            }
        } header: {
            Text("游戏")
        } footer: {
            Text("这些设置会保存下来，在游戏核心接入 iOS 后传给客户端。")
        }
    }

    // MARK: - 链接

    private var linksSection: some View {
        Section {
            Link(destination: AppConfig.websiteURL) {
                Label("官方网站 playhorizon.dev", systemImage: "globe")
            }
            Link(destination: AppConfig.discordURL) {
                Label("Discord 社区", systemImage: "bubble.left.and.bubble.right")
            }
            Link(destination: AppConfig.sponsorURL) {
                Label("赞助 Horizon（Open Collective）", systemImage: "heart")
            }
            Link(destination: AppConfig.repoURL) {
                Label("GitHub 仓库 horizon-rust/horizon", systemImage: "chevron.left.forwardslash.chevron.right")
            }
        } header: {
            Text("链接")
        }
    }

    // MARK: - 数据

    private var dataSection: some View {
        Section {
            Button(role: .destructive) {
                showingResetConfirm = true
            } label: {
                Label("清除全部本地数据", systemImage: "trash")
            }
        } header: {
            Text("数据")
        } footer: {
            Text("本地数据保存在 App 的 Application Support 目录中（store.json），不上传到任何服务器。")
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        Section {
            HStack {
                Text("启动器版本")
                Spacer()
                Text(AppConfig.launcherVersion).foregroundColor(.secondary)
            }
            HStack {
                Text("实例 / 服务器 / 本地库")
                Spacer()
                Text("\(store.instances.count) / \(store.servers.count) / \(store.installedItems.count)")
                    .foregroundColor(.secondary)
            }
            Text("LEC启动器是我们的全新 iOS 产品，功能与桌面版对齐；游戏核心基于开源项目 Horizon（horizon-rust/horizon，LGPL-3.0-or-later）。Horizon 是 Minecraft: Java Edition 26.3 的 Rust 重写，目前只有桌面构建；本应用不包含游戏核心，也不分发任何 Mojang 文件。")
                .font(.caption)
                .foregroundColor(.secondary)
            Text("非官方产品，未经 Mojang 或 Microsoft 批准，也不与之关联。Minecraft 是 Mojang Synergies AB 的商标。版本数据来自 GitHub，内容数据来自 Modrinth，服务器状态来自 api.mcsrvstat.us。")
                .font(.caption)
                .foregroundColor(.secondary)
        } header: {
            Text("关于")
        }
    }
}
