import SwiftUI
import UIKit

/// 首页：属于你自己的小看板——问候、继续游玩、世界、快捷入口。
struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.lecAccent) private var accent
    @AppStorage("lec.nickname") private var nickname = "LEC"
    @AppStorage("lec.theme") private var themeRaw = LecThemeChoice.ember.rawValue
    @Binding var selectedTab: Int

    @State private var showingReadiness = false
    @State private var showingNewInstance = false
    @State private var renamingInstance: GameInstance?
    @State private var editingInstance: GameInstance?
    @State private var showingNewWorld = false

    private var theme: LecThemeChoice {
        LecThemeChoice(rawValue: themeRaw) ?? .ember
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    greetingHeader
                    continueCard
                    quickActions
                    worldsSection
                    instancesSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(LecPalette.background.ignoresSafeArea())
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

    // MARK: - 问候

    private var greetingHeader: some View {
        HStack(spacing: 14) {
            AvatarCircle(nickname: nickname, accent: accent, size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(greetingText)，\(nickname)")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(LecPalette.ink)
                Text("今天想去哪个世界逛逛？")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(LecPalette.muted)
            }
            Spacer()
        }
    }

    private var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<9: return "早上好"
        case 9..<12: return "上午好"
        case 12..<14: return "中午好"
        case 14..<18: return "下午好"
        case 18..<23: return "晚上好"
        default: return "夜深了"
        }
    }

    // MARK: - 继续游玩

    private var continueCard: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [theme.color, theme.companion, Color(red: 0.45, green: 0.16, blue: 0.08)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            PixelPattern(color: .white, seed: 3)
            VStack(alignment: .leading, spacing: 6) {
                Text("继续游玩")
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundColor(.white.opacity(0.85))
                Text(store.selectedInstance?.name ?? "还没有实例")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(continueDetail)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(2)
                Button {
                    showingReadiness = true
                } label: {
                    Label("开始游戏", systemImage: "play.fill")
                        .font(.system(.headline, design: .rounded))
                        .padding(.horizontal, 26)
                        .padding(.vertical, 13)
                }
                .background(Color.white)
                .foregroundColor(Color(red: 0.35, green: 0.13, blue: 0.03))
                .clipShape(Capsule())
                .padding(.top, 10)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, minHeight: 210, alignment: .bottomLeading)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private var continueDetail: String {
        let version = store.effectiveVersionTag ?? "还没选版本"
        let worlds = store.selectedInstance?.worlds.count ?? 0
        return "\(version) · \(worlds) 个世界 · 本地库 \(store.installedItems.count) 项"
    }

    /// 未选版本时自动跟随最新 Nightly。
    private func autoSelectLatestVersion() async {
        guard store.selectedVersionTag == nil, store.settings.autoUpdate else { return }
        if let releases = try? await GitHubService.fetchReleases(),
           let nightly = releases.first(where: { $0.channel == "Nightly" }) {
            store.selectedVersionTag = nightly.tagName
        }
    }

    // MARK: - 快捷入口

    private var quickActions: some View {
        HStack(spacing: 12) {
            quickTile(title: "版本", systemImage: "shippingbox.fill",
                      color: Color(hex: "#F59E0B"), tab: 1)
            quickTile(title: "模组", systemImage: "puzzlepiece.extension.fill",
                      color: Color(hex: "#2DD4A8"), tab: 2)
            quickTile(title: "服务器", systemImage: "antenna.radiowaves.left.and.right",
                      color: Color(hex: "#38BDF8"), tab: 3)
            quickTile(title: "我的", systemImage: "person.crop.circle.fill",
                      color: Color(hex: "#FB7185"), tab: 4)
        }
    }

    private func quickTile(title: String, systemImage: String,
                           color: Color, tab: Int) -> some View {
        Button {
            selectedTab = tab
        } label: {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(color)
                Text(title)
                    .font(.system(.caption, design: .rounded).weight(.bold))
                    .foregroundColor(LecPalette.ink)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(LecPalette.card)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(LecPalette.line, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    // MARK: - 世界（横滑卡片）

    private var worldsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "我的世界", actionTitle: "新建") {
                showingNewWorld = true
            }
            if let instance = store.selectedInstance, !instance.worlds.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(instance.worlds) { world in
                            worldCard(world, instance: instance)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 2)
                }
            } else {
                ChunkyCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("还没有世界")
                            .font(.system(.headline, design: .rounded))
                            .foregroundColor(LecPalette.ink)
                        Text("先记下你想去的世界，游戏核心到位后这里就是真实存档。")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundColor(LecPalette.muted)
                        Button {
                            showingNewWorld = true
                        } label: {
                            Label("记一个世界", systemImage: "plus")
                                .font(.system(.subheadline, design: .rounded).weight(.bold))
                        }
                        .buttonStyle(.bordered)
                        .disabled(store.selectedInstance == nil)
                    }
                }
            }
        }
    }

    private func worldCard(_ world: WorldItem, instance: GameInstance) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: [Color(hex: instance.colorHex),
                             Color(hex: instance.colorHex).opacity(0.55)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                PixelPattern(color: .white, seed: world.name.count)
                Image(systemName: "cube.fill")
                    .font(.system(size: 26))
                    .foregroundColor(.white.opacity(0.9))
                    .padding(14)
            }
            .frame(width: 168, height: 92)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            Text(world.name)
                .font(.system(.headline, design: .rounded))
                .foregroundColor(LecPalette.ink)
                .lineLimit(1)
            Text(worldDetail(world))
                .font(.system(.caption, design: .rounded))
                .foregroundColor(LecPalette.muted)
                .lineLimit(1)
        }
        .frame(width: 168, alignment: .leading)
        .contextMenu {
            Button(role: .destructive) {
                store.deleteWorld(world, from: instance)
            } label: {
                Label("删除记录", systemImage: "trash")
            }
        }
    }

    private func worldDetail(_ world: WorldItem) -> String {
        var parts = [world.mode]
        if !world.seed.isEmpty { parts.append("种子 \(world.seed)") }
        if let last = world.lastPlayedAt {
            parts.append(Format.relativeDate(last))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - 实例（横滑卡片）

    private var instancesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader(title: "我的实例", actionTitle: "新建") {
                showingNewInstance = true
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(store.instances) { instance in
                        instanceCard(instance)
                    }
                    Button {
                        showingNewInstance = true
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus")
                                .font(.system(size: 22, weight: .bold))
                            Text("新建")
                                .font(.system(.caption, design: .rounded).weight(.bold))
                        }
                        .foregroundColor(LecPalette.muted)
                        .frame(width: 92, height: 118)
                        .background(LecPalette.card.opacity(0.55))
                        .overlay(
                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                .stroke(LecPalette.line, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
            }
        }
    }

    private func instanceCard(_ instance: GameInstance) -> some View {
        let isSelected = store.selectedInstance?.id == instance.id
        return Button {
            store.selectInstance(instance)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(hex: instance.colorHex).gradient)
                            .frame(width: 44, height: 44)
                        Text(String(instance.name.prefix(1)).uppercased())
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundColor(.white)
                    }
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(accent)
                    }
                }
                Text(instance.name)
                    .font(.system(.headline, design: .rounded))
                    .foregroundColor(LecPalette.ink)
                    .lineLimit(1)
                Text(instanceDetail(instance))
                    .font(.system(.caption, design: .rounded))
                    .foregroundColor(LecPalette.muted)
                    .lineLimit(2)
            }
            .padding(16)
            .frame(width: 168, height: 118, alignment: .topLeading)
            .background(LecPalette.card)
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(isSelected ? accent : LecPalette.line,
                            lineWidth: isSelected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
        let played = instance.lastPlayedAt == nil
            ? "尚未游玩"
            : "上次 \(Format.relativeDate(instance.lastPlayedAt))"
        return "\(version)\n\(instance.worlds.count) 个世界 · \(played)"
    }

    private func sectionHeader(title: String, actionTitle: String,
                               action: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(LecPalette.ink)
            Spacer()
            Button(actionTitle, action: action)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
        }
    }
}

// MARK: - 开始游戏前的检查（诚实说明现状，不假装启动）

struct ReadinessSheet: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("还差几步才能真正开玩。游戏核心还没进到手机里，所以现在点开始不会假装启动，先把准备工作看清楚。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    checkRow(done: store.selectedInstance != nil,
                             title: "游戏实例",
                             detail: store.selectedInstance.map { "已选择「\($0.name)」" }
                                ?? "请先在首页新建一个实例")
                    checkRow(done: store.effectiveVersionTag != nil,
                             title: "游戏版本",
                             detail: store.effectiveVersionTag.map { "已选择 \($0)" }
                                ?? "去「版本」页挑一个版本")
                    checkRow(done: false,
                             title: "Microsoft 账户",
                             detail: "还没登录。进游戏需要拥有 Minecraft: Java Edition 的 Microsoft 账户，登录入口在「我的」里准备中。")
                    checkRow(done: false,
                             title: "游戏核心",
                             detail: "还在路上。这是下一步的大事：把引擎核心带到手机上，装进 LEC启动器 里。")
                    checkRow(done: false,
                             title: "游戏资源准备",
                             detail: "还没准备。游戏文件要从你自己购买的 Minecraft 26.3 生成，启动器不会分发别人的文件。")

                    ChunkyCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("现在可以做的")
                                .font(.headline)
                            Text("挑版本、看更新日志、逛模组加入本地库、管自己的世界和实例、看服务器状态——这些现在就能用。")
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
        ChunkyCard(padding: 14) {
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
                    Text("这是本地记录。真正的存档由游戏核心创建与管理，核心到位后这里会和存档同步。")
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
    @State private var colorHex = "#F97316"
    @State private var pinnedTag = ""

    private let palette = ["#F97316", "#F59E0B", "#2DD4A8", "#38BDF8",
                           "#FB7185", "#A3E635", "#FBBF24", "#E879F9"]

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
                    Text("留空表示跟随你在「版本」页挑的版本；填写后这个实例就固定用这个版本，比如把旧世界留在它出生的版本上。")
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
