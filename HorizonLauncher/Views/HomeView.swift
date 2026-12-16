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
    @State private var showingGame = false
    @State private var launchStatus: String?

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
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(LecPalette.background.ignoresSafeArea())
            .navigationBarHidden(true)
            .fullScreenCover(isPresented: $showingGame) {
                GameView()
            }
            .sheet(isPresented: $showingReadiness) {
                ReadinessSheet()
                    .environmentObject(store)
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
                Text("我的世界")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Text(launchStatus ?? continueDetail)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(.white.opacity(0.88))
                    .lineLimit(2)
                Button {
                    if EngineBridge.engineAvailable {
                        showingGame = true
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
        EngineBridge.engineAvailable ? "Minecraft 26.3 · 引擎已就绪" : "Minecraft 26.3 · 引擎移植中"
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
                    Text("引擎正在我们自己移植中，这个包里还没接上，所以点开始不会假装启动。先把准备工作看清楚。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    checkRow(done: true,
                             title: "游戏版本",
                             detail: "Minecraft: Java Edition 26.3，随引擎核心固定，不用自己挑。")
                    checkRow(done: false,
                             title: "账号",
                             detail: "默认用离线账号，正版登录可选。账号在「我的」里改。")
                    checkRow(done: false,
                             title: "游戏核心",
                             detail: "自己移植中：先修编译卡点，再做到点开始出标题画面。")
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


// MARK: - 引擎页（横屏，我们自己的界面）

/// 点「开始游戏」进这里：资源齐了切横屏交棒引擎出标题画面；
/// 没齐先走我们自己的资源准备页（竖屏），准备齐自动进游戏。
struct GameView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var status = "准备进入游戏…"
    @State private var started = false
    @State private var needsPrepare = false

    var body: some View {
        Group {
            if needsPrepare {
                ResourcePrepView {
                    needsPrepare = false
                    enterEngine()
                }
            } else {
                ZStack {
                    LecPalette.background.ignoresSafeArea()
                    VStack(spacing: 18) {
                        Text("LEC启动器")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .foregroundColor(LecPalette.ink)
                        Text(status)
                            .font(.subheadline)
                            .foregroundColor(LecPalette.muted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                        if !started {
                            Button("返回启动器") {
                                EngineBridge.exitGame()
                                dismiss()
                            }
                            .font(.headline)
                        }
                    }
                }
            }
        }
        .onAppear {
            if EngineBridge.engineResourcesReady {
                enterEngine()
            } else {
                needsPrepare = true
            }
        }
    }

    private func enterEngine() {
        _ = EngineBridge.launchGame()
        status = "正在进入标题画面…"
        started = true
        // 给界面一帧时间画出来，再在主线程交棒给引擎。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            let code = EngineBridge.startEngine()
            started = false
            EngineBridge.exitGame()
            if code == 2 {
                needsPrepare = true
            } else {
                status = "引擎已退出。"
            }
        }
    }
}
