import SwiftUI
import UIKit

/// 首页：属于你自己的小看板——问候、继续游玩、实例。
struct HomeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.lecAccent) private var accent
    @AppStorage("lec.nickname") private var nickname = "用户"
    @AppStorage("lec.theme") private var themeRaw = LecThemeChoice.ember.rawValue
    @Binding var selectedTab: Int

    @State private var showingReadiness = false
    @State private var launchStatus: String?
    @State private var showingNewInstance = false
    @State private var renamingInstance: GameInstance?
    @State private var editingInstance: GameInstance?

    /// 没填昵称时默认叫「用户」。
    private var displayNickname: String {
        let trimmed = nickname.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? "用户" : trimmed
    }

    private var theme: LecThemeChoice {
        LecThemeChoice(rawValue: themeRaw) ?? .ember
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    greetingHeader
                    continueCard
                    instancesSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(LecPalette.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .sheet(isPresented: $showingReadiness) {
                ReadinessSheet()
                    .environmentObject(store)
            }
            .onReceive(NotificationCenter.default.publisher(
                for: Notification.Name("NCLRPrepareProgress"))) { note in
                launchStatus = note.userInfo?["line"] as? String
            }
            .onReceive(NotificationCenter.default.publisher(
                for: Notification.Name("NCLRPrepareFinished"))) { note in
                let status = note.userInfo?["status"] as? String
                launchStatus = status == "资源准备完成" ? nil : status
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
                InstanceEditSheet(instance: instance) { name, colorHex in
                    store.updateInstance(instance, name: name, colorHex: colorHex)
                }
            }
        }
    }

    // MARK: - 问候

    private var greetingHeader: some View {
        HStack(spacing: 14) {
            AvatarCircle(nickname: displayNickname, accent: accent, size: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(greetingText)，\(displayNickname)")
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
                Text(launchStatus ?? continueDetail)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(2)
                Button {
                    if EngineBridge.engineAvailable {
                        launchStatus = "正在准备…"
                        EngineBridge.launchGame()
                    } else {
                        showingReadiness = true
                    }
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
        "Minecraft 26.3 · 引擎接入中"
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
        guard let last = instance.lastPlayedAt else { return "Minecraft 26.3" }
        return "Minecraft 26.3\n上次游玩 \(Format.relativeDate(last))"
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
                    checkRow(done: true,
                             title: "游戏版本",
                             detail: "Minecraft: Java Edition 26.3，随引擎核心固定，不用自己挑。")
                    checkRow(done: false,
                             title: "账号",
                             detail: "默认用离线账号，正版登录可选。账号入口在「我的」里，引擎接入时一起启用。")
                    checkRow(done: false,
                             title: "游戏核心",
                             detail: "还在路上。这是下一步的大事：把引擎核心带到手机上，装进 LEC启动器 里。")
                    checkRow(done: false,
                             title: "游戏资源准备",
                             detail: "还没准备。游戏文件要从你自己购买的 Minecraft 26.3 生成，启动器不会分发别人的文件。")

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

/// 编辑实例：名称与图标色。
struct InstanceEditSheet: View {
    var instance: GameInstance
    var onConfirm: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var colorHex = "#F97316"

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
            }
            .navigationTitle("编辑实例")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onConfirm(name, colorHex)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                name = instance.name
                colorHex = instance.colorHex
            }
        }
    }
}
