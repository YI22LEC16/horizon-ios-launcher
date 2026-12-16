import SwiftUI

/// 我的：个人资料、个性化、账户、游戏偏好与关于。
struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.lecAccent) private var accent
    @AppStorage("lec.nickname") private var nickname = "LEC"
    @AppStorage("lec.theme") private var themeRaw = LecThemeChoice.ember.rawValue
    @State private var showingResetConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                profileSection
                themeSection
                accountSection
                updateSection
                graphicsSection
                linksSection
                dataSection
                aboutSection
            }
            .scrollContentBackground(.hidden)
            .background(LecPalette.background.ignoresSafeArea())
            .navigationTitle("我的")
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

    // MARK: - 个人资料

    private var profileSection: some View {
        Section {
            HStack(spacing: 16) {
                AvatarCircle(nickname: nickname, accent: accent, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(nickname.isEmpty ? "LEC" : nickname)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(LecPalette.ink)
                    Text("LEC启动器 · 这是你的地盘")
                        .font(.system(.caption, design: .rounded))
                        .foregroundColor(LecPalette.muted)
                }
                Spacer()
            }
            .padding(.vertical, 6)
            .listRowBackground(LecPalette.card)

            HStack {
                Text("昵称")
                    .foregroundColor(LecPalette.ink)
                Spacer()
                TextField("你的昵称", text: $nickname)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .frame(maxWidth: 160)
            }
            .listRowBackground(LecPalette.card)
        } header: {
            Text("个人资料")
        } footer: {
            Text("昵称会出现在首页问候和头像上，只保存在这台手机里。")
        }
    }

    // MARK: - 个性化

    private var themeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text("主题色")
                    .foregroundColor(LecPalette.ink)
                HStack(spacing: 16) {
                    ForEach(LecThemeChoice.allCases) { choice in
                        Button {
                            themeRaw = choice.rawValue
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(choice.color.gradient)
                                        .frame(width: 42, height: 42)
                                    if themeRaw == choice.rawValue {
                                        Image(systemName: "checkmark")
                                            .font(.caption.weight(.bold))
                                            .foregroundColor(.white)
                                    }
                                }
                                Text(choice.label)
                                    .font(.system(.caption2, design: .rounded).weight(.bold))
                                    .foregroundColor(LecPalette.muted)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(choice.label)
                    }
                }
            }
            .padding(.vertical, 4)
            .listRowBackground(LecPalette.card)
        } header: {
            Text("个性化")
        } footer: {
            Text("挑一个你喜欢的颜色，整个启动器都会跟着变。")
        }
    }

    // MARK: - 账户

    private var accountSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.badge.questionmark")
                    .font(.title2)
                    .foregroundColor(LecPalette.muted)
                VStack(alignment: .leading, spacing: 2) {
                    Text("未登录")
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(LecPalette.ink)
                    Text("需要拥有 Minecraft: Java Edition 的 Microsoft 账户")
                        .font(.caption)
                        .foregroundColor(LecPalette.muted)
                }
            }
            .listRowBackground(LecPalette.card)
            Text(accountExplanation)
                .font(.caption)
                .foregroundColor(LecPalette.muted)
                .listRowBackground(LecPalette.card)
        } header: {
            Text("账户")
        }
    }

    private var accountExplanation: String {
        if AppConfig.microsoftClientID.isEmpty {
            return "进游戏需要用拥有正版 Java 版的 Microsoft 账户登录，不提供离线账号。登录入口还在准备中，令牌将来会保存在系统钥匙串里。"
        }
        return "登录流程（设备代码 + 所有权校验）将在游戏核心到位时一并启用；令牌保存在系统钥匙串中。"
    }

    // MARK: - 更新

    private var updateSection: some View {
        Section {
            Toggle("自动跟随最新 Nightly", isOn: $store.settings.autoUpdate)
                .foregroundColor(LecPalette.ink)
                .listRowBackground(LecPalette.card)
            HStack {
                Text("当前选择版本")
                    .foregroundColor(LecPalette.ink)
                Spacer()
                Text(store.selectedVersionTag ?? "未选择")
                    .foregroundColor(LecPalette.muted)
                    .lineLimit(1)
            }
            .listRowBackground(LecPalette.card)
        } header: {
            Text("版本")
        } footer: {
            Text("开启后，你没手动挑版本时会自动用上最新 Nightly。")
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
            .foregroundColor(LecPalette.ink)
            .listRowBackground(LecPalette.card)
            Text(store.settings.graphicsPreset.detail)
                .font(.caption)
                .foregroundColor(LecPalette.muted)
                .listRowBackground(LecPalette.card)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("渲染距离")
                        .foregroundColor(LecPalette.ink)
                    Spacer()
                    Text("\(Int(store.settings.renderDistance)) 区块")
                        .foregroundColor(LecPalette.muted)
                        .monospacedDigit()
                }
                Slider(value: $store.settings.renderDistance, in: 4...32, step: 1)
            }
            .listRowBackground(LecPalette.card)

            VStack(alignment: .leading, spacing: 6) {
                Text("附加游戏参数")
                    .foregroundColor(LecPalette.ink)
                TextField("如 --render-distance 16", text: $store.settings.extraGameArgs)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .font(.callout.monospaced())
            }
            .listRowBackground(LecPalette.card)
        } header: {
            Text("游戏偏好")
        } footer: {
            Text("这些偏好会保存下来，游戏核心到位后直接用上。")
        }
    }

    // MARK: - 链接

    private var linksSection: some View {
        Section {
            Link(destination: AppConfig.websiteURL) {
                Label("游戏核心官网 playhorizon.dev", systemImage: "globe")
            }
            .listRowBackground(LecPalette.card)
            Link(destination: AppConfig.discordURL) {
                Label("Discord 社区", systemImage: "bubble.left.and.bubble.right")
            }
            .listRowBackground(LecPalette.card)
            Link(destination: AppConfig.sponsorURL) {
                Label("赞助游戏核心（Open Collective）", systemImage: "heart")
            }
            .listRowBackground(LecPalette.card)
            Link(destination: AppConfig.repoURL) {
                Label("游戏核心源码 horizon-rust/horizon", systemImage: "chevron.left.forwardslash.chevron.right")
            }
            .listRowBackground(LecPalette.card)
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
            .listRowBackground(LecPalette.card)
        } header: {
            Text("数据")
        } footer: {
            Text("你的数据只存在这台手机里，不上传到任何服务器。")
        }
    }

    // MARK: - 关于

    private var aboutSection: some View {
        Section {
            HStack {
                Text("LEC启动器版本")
                    .foregroundColor(LecPalette.ink)
                Spacer()
                Text(AppConfig.launcherVersion).foregroundColor(LecPalette.muted)
            }
            .listRowBackground(LecPalette.card)
            HStack {
                Text("实例 / 服务器 / 本地库")
                    .foregroundColor(LecPalette.ink)
                Spacer()
                Text("\(store.instances.count) / \(store.servers.count) / \(store.installedItems.count)")
                    .foregroundColor(LecPalette.muted)
            }
            .listRowBackground(LecPalette.card)
            Text("LEC启动器是我们自己的手机启动器。游戏核心基于开源项目 Horizon（horizon-rust/horizon，LGPL-3.0-or-later），是 Minecraft: Java Edition 26.3 的 Rust 重写；核心还在来手机的路上，本应用不分发任何 Mojang 文件。")
                .font(.caption)
                .foregroundColor(LecPalette.muted)
                .listRowBackground(LecPalette.card)
            Text("非官方产品，未经 Mojang 或 Microsoft 批准，也不与之关联。Minecraft 是 Mojang Synergies AB 的商标。版本数据来自 GitHub，内容数据来自 Modrinth，服务器状态来自 api.mcsrvstat.us。")
                .font(.caption)
                .foregroundColor(LecPalette.muted)
                .listRowBackground(LecPalette.card)
        } header: {
            Text("关于")
        }
    }
}
