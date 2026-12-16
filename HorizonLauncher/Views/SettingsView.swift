import SwiftUI

/// 我的：个人资料、个性化、账户、游戏偏好与关于。
struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.lecAccent) private var accent
    @AppStorage("lec.nickname") private var nickname = "用户"
    @AppStorage("lec.theme") private var themeRaw = LecThemeChoice.ember.rawValue
    @State private var showingResetConfirm = false
    @AppStorage("lec.requireGenuineAccount") private var requireGenuineAccount = false
    @AppStorage("lec.playerName") private var playerName = "Player"

    /// 没填昵称时默认叫「用户」。
    private var displayNickname: String {
        let trimmed = nickname.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "用户" : trimmed
    }

    var body: some View {
        NavigationStack {
            Form {
                profileSection
                themeSection
                accountSection
                graphicsSection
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
                Text("实例、服务器列表、收藏与设置都会被删除，并恢复为首次启动状态。此操作不可撤销。")
            }
        }
    }

    // MARK: - 个人资料

    private var profileSection: some View {
        Section {
            HStack(spacing: 16) {
                AvatarCircle(nickname: displayNickname, accent: accent, size: 64)
                VStack(alignment: .leading, spacing: 4) {
                    Text(displayNickname)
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
                Image(systemName: "person.crop.circle.fill")
                    .font(.title2)
                    .foregroundColor(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("离线账号")
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(LecPalette.ink)
                    Text("默认就能用，不用登录")
                        .font(.caption)
                        .foregroundColor(LecPalette.muted)
                }
            }
            .listRowBackground(LecPalette.card)
            HStack {
                Text("游戏名")
                    .foregroundColor(LecPalette.ink)
                Spacer()
                TextField("Player", text: $playerName)
                    .multilineTextAlignment(.trailing)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .frame(maxWidth: 160)
            }
            .listRowBackground(LecPalette.card)
            Toggle("必须使用正版账户", isOn: $requireGenuineAccount)
                .foregroundColor(LecPalette.ink)
                .listRowBackground(LecPalette.card)
                .onChange(of: requireGenuineAccount) { _ in
                    EngineBridge.syncAccountSettings()
                }
            if EngineBridge.engineAvailable {
                Button {
                    EngineBridge.showEngineSettings()
                } label: {
                    Label("引擎设置（正版登录 / 触控布局）",
                          systemImage: "gearshape.fill")
                        .foregroundColor(accent)
                }
                .listRowBackground(LecPalette.card)
            }
        } header: {
            Text("账号")
        } footer: {
            Text("关着就用离线账号进游戏，游戏名用英文、数字或下划线；打开后需要登录正版账户。")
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

        } header: {
            Text("游戏偏好")
        } footer: {
            Text("引擎接入后，这些偏好会直接用上。")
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
            Text("LEC启动器是我们自己的手机启动器。游戏核心基于开源项目 Horizon 与 NCLR（LGPL-3.0），本应用不分发任何 Mojang 文件。")
                .font(.caption)
                .foregroundColor(LecPalette.muted)
                .listRowBackground(LecPalette.card)
            Text("非官方产品，与 Mojang、Microsoft 无关联。")
                .font(.caption)
                .foregroundColor(LecPalette.muted)
                .listRowBackground(LecPalette.card)
        } header: {
            Text("关于")
        }
    }
}
