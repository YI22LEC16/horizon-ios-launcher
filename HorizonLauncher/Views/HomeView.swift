import SwiftUI
import UIKit

/// 首页 / Play：极光英雄区、实例与世界管理、Play 就绪检查。
struct HomeView: View {
    @EnvironmentObject private var store: AppStore

    @State private var showingReadiness = false
    @State private var showingNewInstance = false
    @State private var renamingInstance: GameInstance?
    @State private var editingInstance: GameInstance?
    @State private var showingNewWorld = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    hero
                    instancesSection
                    worldsSection
                    librarySummary
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
            .navigationBarHidden(true)
            .task { await autoSelectLatestVersion() }
            .sheet(isPresented: $showingReadiness) {
                ReadinessSheet()
                    .environmentObject(store)
            }
            .sheet(isPresented: $showingNewInstance) {
                NameEntrySheet(title: "新建实例", placeholder: "实例名称",
                               confirmTitle: "创建") { name in
                    store.addInstance(name: name)
                }
            }
            .sheet(item: $renamingInstance) { instance in
                NameEntrySheet(title: "重命名实例", placeholder: "实例名称",
                               initialText: instance.name,
                               confirmTitle: "保存") { name in
                    store.renameInstance(instance, to: name)
                }
            }
            .sheet(item: $editingInstance) { instance in
                InstanceEditSheet(instance: instance) { name, colorHex, pinnedTag in
                    store.updateInstance(instance, name: name,
                                         colorHex: colorHex,
                                         pinnedVersionTag: pinnedTag)
                }
            }
            .sheet(isPresented: $showingNewWorld) {
                if let instance = store.selectedInstance {
                    NewWorldSheet { name, mode, seed in
                        store.addWorld(name: name, mode: mode, seed: seed, to: instance)
                    }
                }
            }
        }
    }

    // MARK: - 英雄区

    private var hero: some View {
        ZStack(alignment: .bottomLeading) {
            AuroraBackground(accent: Theme.accent(store.settings.accent))
            VStack(alignment: .leading, spacing: 8) {
                Text("Minecraft 26.3 · Rust 重写")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.65))
                Text("LEC启动器")
                    .font(.system(size: 58, weight: .regular, design: .serif))
                    .foregroundColor(.white)
                Text(heroSubtitle)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.78))
                    .lineLimit(2)

                HStack(spacing: 12) {
                    Button {
                        showingReadiness = true
                    } label: {
                        Label("开始游戏", systemImage: "play.fill")
                            .font(.headline)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                    }
                    .background(Theme.accent(store.settings.accent))
                    .foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.selectedInstance?.name ?? "未选择实例")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                        Text(store.effectiveVersionTag ?? "未选择版本")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.65))
                    }
                }
                .padding(.top, 10)
            }
            .padding(22)
        }
        .frame(maxWidth: .infinity, minHeight: 300, alignment: .bottomLeading)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(.top, 8)
    }

    /// 未选版本时自动跟随最新 Nightly（与桌面版的自动更新一致）。
    private func autoSelectLatestVersion() async {
        guard store.selectedVersionTag == nil, store.settings.autoUpdate else { return }
        if let releases = try? await GitHubService.fetchReleases(),
           let nightly = releases.first(where: { $0.channel == "Nightly" }) {
            store.selectedVersionTag = nightly.tagName
        }
    }

    private var heroSubtitle: String {
        if store.selectedVersionTag == nil {
            return "在「版本」页选择一个 Horizon 构建，或浏览模组与服务器。"
        }
        return "已选择 \(store.effectiveVersionTag ?? "")。点「开始游戏」查看 iOS 上的就绪状态。"
    }

    // MARK: - 实例

    private var instancesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "实例", systemImage: "square.stack.3d.up.fill") {
                Button {
                    showingNewInstance = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
                .accessibilityLabel("新建实例")
            }

            if store.instances.isEmpty {
                GlassCard {
                    PlaceholderView(systemImage: "square.stack.3d.up.slash",
                                    title: "还没有实例",
                                    message: "实例是独立的游戏文件夹，各有自己的世界与内容包。",
                                    actionTitle: "新建实例") {
                        showingNewInstance = true
                    }
                }
            } else {
                ForEach(store.instances) { instance in
                    instanceRow(instance)
                }
            }
        }
    }

    private func instanceRow(_ instance: GameInstance) -> some View {
        let isSelected = store.selectedInstance?.id == instance.id
        return Button {
            store.selectInstance(instance)
        } label: {
            GlassCard(padding: 14) {
                HStack(spacing: 14) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(hex: instance.colorHex))
                            .frame(width: 48, height: 48)
                        Text(String(instance.name.prefix(1)).uppercased())
                            .font(.title3.weight(.bold))
                            .foregroundColor(.white)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(instance.name)
                                .font(.headline)
                                .foregroundColor(.primary)
                            if isSelected {
                                Badge(text: "已选择",
                                      color: Theme.accent(store.settings.accent))
                            }
                        }
                        Text(instanceDetail(instance))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(Theme.accent(store.settings.accent))
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button {
                editingInstance = instance
            } label: {
                Label("编辑实例", systemImage: "slider.horizontal.3")
            }
            Button {
                renamingInstance = instance
            } label: {
                Label("重命名", systemImage: "pencil")
            }
            Button(role: .destructive) {
                store.deleteInstance(instance)
            } label: {
                Label("删除实例", systemImage: "trash")
            }
        }
    }

    private func instanceDetail(_ instance: GameInstance) -> String {
        let version = instance.pinnedVersionTag ?? store.selectedVersionTag ?? "未选版本"
        let worlds = "\(instance.worlds.count) 个世界"
        let played = instance.lastPlayedAt == nil
            ? "尚未游玩"
            : "上次游玩 \(Format.relativeDate(instance.lastPlayedAt))"
        return "\(version) · \(worlds) · \(played)"
    }

    // MARK: - 世界

    private var worldsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "世界", systemImage: "globe.asia.australia.fill") {
                Button {
                    showingNewWorld = true
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title3)
                }
                .disabled(store.selectedInstance == nil)
                .accessibilityLabel("新建世界记录")
            }

            if let instance = store.selectedInstance {
                if instance.worlds.isEmpty {
                    GlassCard {
                        Text("「\(instance.name)」还没有世界记录。游戏核心接入 iOS 后，这里会列出真实存档；现在可先添加本地记录占位。")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                } else {
                    ForEach(instance.worlds) { world in
                        GlassCard(padding: 14) {
                            HStack(spacing: 12) {
                                Image(systemName: "cube.fill")
                                    .foregroundColor(Color(hex: instance.colorHex))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(world.name).font(.subheadline.weight(.semibold))
                                    Text(worldDetail(world))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Button(role: .destructive) {
                                    store.deleteWorld(world, from: instance)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .accessibilityLabel("删除世界记录")
                            }
                        }
                    }
                }
            }
        }
    }

    private func worldDetail(_ world: WorldItem) -> String {
        var parts = [world.mode]
        if !world.seed.isEmpty { parts.append("种子 \(world.seed)") }
        if let last = world.lastPlayedAt {
            parts.append("上次 \(Format.relativeDate(last))")
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 本地库摘要

    private var librarySummary: some View {
        GlassCard {
            HStack(spacing: 14) {
                Image(systemName: "puzzlepiece.extension.fill")
                    .font(.title2)
                    .foregroundColor(Theme.accent(store.settings.accent))
                VStack(alignment: .leading, spacing: 2) {
                    Text("本地库 · \(store.installedItems.count) 项")
                        .font(.headline)
                    Text("在「模组」页从 Modrinth 浏览并加入模组、整合包、资源包、光影与数据包。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
    }

    private func sectionHeader<Trailing: View>(
        title: String, systemImage: String,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .font(.title3.weight(.bold))
            Spacer()
            trailing()
        }
    }
}

// MARK: - Play 就绪清单（诚实说明 iOS 限制，不假装启动游戏）

struct ReadinessSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("还差几步才能在 iPhone / iPad 上真正开玩。Horizon 目前只有 Windows、macOS 与 Linux 构建，iOS 也不能运行下载来的可执行文件，所以本启动器不会假装启动游戏。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    checkRow(done: store.selectedInstance != nil,
                             title: "游戏实例",
                             detail: store.selectedInstance.map { "已选择「\($0.name)」" }
                                ?? "请先在首页创建一个实例")
                    checkRow(done: store.effectiveVersionTag != nil,
                             title: "Horizon 版本",
                             detail: store.effectiveVersionTag.map { "已选择 \($0)（桌面构建，仅作版本跟踪）" }
                                ?? "请在「版本」页选择一个构建")
                    checkRow(done: false,
                             title: "Microsoft 账户",
                             detail: "尚未登录。Horizon 要求拥有 Minecraft: Java Edition 的 Microsoft 账户（无离线账号）；iOS 登录需要官方 Azure Client ID，见「设置 → 账户」。")
                    checkRow(done: false,
                             title: "iOS 游戏核心",
                             detail: "尚未内嵌。这个启动器是为 iOS 全新开发的；要进游戏，还需要一个能在 iOS 上运行的游戏核心随 App 打包，而不是下载二进制。")
                    checkRow(done: false,
                             title: "游戏资源准备",
                             detail: "尚未准备。与桌面版相同，资源必须由你自己购买的 Minecraft 26.3 生成，启动器不分发 Mojang 文件。")

                    GlassCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("现在可以做的")
                                .font(.headline)
                            Text("跟踪版本与更新日志、浏览 Modrinth 内容并加入本地库、管理实例与世界记录、查看服务器状态——这些都已可用。")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("开始游戏")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("知道了") { dismiss() }
                }
            }
        }
    }

    private func checkRow(done: Bool, title: String, detail: String) -> some View {
        GlassCard(padding: 14) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.title3)
                    .foregroundColor(done ? .green : .secondary)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }
        }
    }
}

// MARK: - 通用输入表单

struct NameEntrySheet: View {
    var title: String
    var placeholder: String
    var initialText: String = ""
    var confirmTitle: String
    var onConfirm: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField(placeholder, text: $text)
                    .autocorrectionDisabled()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmTitle) {
                        onConfirm(text)
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { text = initialText }
        }
        .presentationDetents([.medium])
    }
}

struct NewWorldSheet: View {
    var onConfirm: (String, String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var mode = "生存"
    @State private var seed = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("世界") {
                    TextField("名称", text: $name)
                    Picker("模式", selection: $mode) {
                        Text("生存").tag("生存")
                        Text("创造").tag("创造")
                        Text("极限").tag("极限")
                    }
                    TextField("种子（可选）", text: $seed)
                        .autocorrectionDisabled()
                }
                Section {
                    Text("这是本地记录。真正的存档由游戏核心创建与管理，核心接入 iOS 后此处将与存档同步。")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("新建世界记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("添加") {
                        onConfirm(name, mode, seed)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// 编辑实例：名称、图标色、固定版本（留空表示跟随启动器所选版本）。
struct InstanceEditSheet: View {
    var instance: GameInstance
    var onConfirm: (String, String, String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var colorHex = "#7C3AED"
    @State private var pinnedTag = ""

    private let palette = ["#7C3AED", "#2563EB", "#0D9488", "#16A34A",
                           "#D97706", "#DC2626", "#DB2777", "#475569"]

    var body: some View {
        NavigationStack {
            Form {
                Section("实例") {
                    TextField("名称", text: $name)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("图标色")
                        HStack(spacing: 14) {
                            ForEach(palette, id: \.self) { hex in
                                Button {
                                    colorHex = hex
                                } label: {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .fill(Color(hex: hex))
                                            .frame(width: 34, height: 34)
                                        if colorHex == hex {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.bold))
                                                .foregroundColor(.white)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    TextField("固定版本 tag（可选）", text: $pinnedTag)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .font(.callout.monospaced())
                } header: {
                    Text("版本")
                } footer: {
                    Text("留空表示跟随启动器在「版本」页选择的版本；填写后该实例固定使用此版本（例如把旧世界留在创建它的版本上），与桌面版的实例版本固定一致。")
                }
                Section("统计") {
                    HStack {
                        Text("世界")
                        Spacer()
                        Text("\(instance.worlds.count) 个").foregroundColor(.secondary)
                    }
                    HStack {
                        Text("累计游玩")
                        Spacer()
                        Text("\(instance.totalPlayMinutes) 分钟").foregroundColor(.secondary)
                    }
                    HStack {
                        Text("上次游玩")
                        Spacer()
                        Text(Format.relativeDate(instance.lastPlayedAt))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("编辑实例")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onConfirm(name, colorHex,
                                  pinnedTag.isEmpty ? nil : pinnedTag)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                name = instance.name
                colorHex = instance.colorHex
                pinnedTag = instance.pinnedVersionTag ?? ""
            }
        }
    }
}
