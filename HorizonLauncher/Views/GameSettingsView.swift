import SwiftUI

/// 游戏设置：灵敏度、触控、键位布局——我们自己的界面。
/// 现在先保存在本地，引擎触控层接通后直接生效，标注诚实。
struct GameSettingsView: View {
    @Environment(\.lecAccent) private var accent
    @AppStorage("lec.sensitivity") private var sensitivity = 1.0
    @AppStorage("lec.touchOpacity") private var touchOpacity = 0.85
    @AppStorage("lec.buttonScale") private var buttonScale = 1.0
    @AppStorage("lec.invertY") private var invertY = false
    @State private var showingKeyLayout = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    sliderRow(title: "视角灵敏度", value: $sensitivity,
                              range: 0.2...3.0, format: "%.1f×")
                    Toggle("上下反转视角", isOn: $invertY)
                        .foregroundColor(LecPalette.ink)
                } header: {
                    Text("视角")
                } footer: {
                    Text("拖动屏幕转视角的速度。引擎触控层接通后生效，现在先存好。")
                }
                .listRowBackground(LecPalette.card)

                Section {
                    sliderRow(title: "按键大小", value: $buttonScale,
                              range: 0.7...1.5, format: "%.1f×")
                    sliderRow(title: "按键透明度", value: $touchOpacity,
                              range: 0.3...1.0, format: "%.0f%%", scale: 100)
                    Button {
                        showingKeyLayout = true
                    } label: {
                        Label("自定义键位布局", systemImage: "hand.tap.fill")
                            .foregroundColor(accent)
                    }
                } header: {
                    Text("触控按键")
                } footer: {
                    Text("摇杆和按键都是我们自己设计的。布局先存本地，触控层接通后按这个摆。")
                }
                .listRowBackground(LecPalette.card)

                Section {
                    statusRow(title: "游戏版本", value: "Minecraft 26.3")
                    statusRow(title: "引擎核心",
                              value: EngineBridge.engineAvailable ? "已就绪" : "移植中")
                    statusRow(title: "游戏资源",
                              value: EngineBridge.resourcesReady ? "已准备" : "未准备")
                    statusRow(title: "LEC启动器", value: AppConfig.launcherVersion)
                } header: {
                    Text("状态")
                } footer: {
                    Text("不用挑版本，游戏和引擎随 LEC启动器 一起走。")
                }
                .listRowBackground(LecPalette.card)
            }
            .scrollContentBackground(.hidden)
            .background(LecPalette.background.ignoresSafeArea())
            .navigationTitle("游戏设置")
            .sheet(isPresented: $showingKeyLayout) {
                KeyLayoutEditorView()
            }
        }
    }

    private func sliderRow(title: String, value: Binding<Double>,
                           range: ClosedRange<Double>, format: String,
                           scale: Double = 1) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).foregroundColor(LecPalette.ink)
                Spacer()
                Text(String(format: format, value.wrappedValue * scale))
                    .foregroundColor(LecPalette.muted)
                    .monospacedDigit()
            }
            Slider(value: value, in: range)
        }
    }

    private func statusRow(title: String, value: String) -> some View {
        HStack {
            Text(title).foregroundColor(LecPalette.ink)
            Spacer()
            Text(value).foregroundColor(LecPalette.muted)
        }
    }
}

/// 自定义键位布局骨架：拖动按键摆位置，存本地（归一化坐标）。
/// 触控层接通后按这份布局渲染；现在先把编辑体验做出来。
struct KeyLayoutEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("lec.keyLayout") private var layoutJSON = ""

    private struct KeyButton: Identifiable, Codable {
        var id: String
        var label: String
        var x: Double  // 0...1
        var y: Double
    }

    private static let defaults: [KeyButton] = [
        .init(id: "jump", label: "跳", x: 0.88, y: 0.72),
        .init(id: "sneak", label: "潜行", x: 0.78, y: 0.82),
        .init(id: "attack", label: "攻击", x: 0.90, y: 0.48),
        .init(id: "use", label: "使用", x: 0.79, y: 0.58),
        .init(id: "inventory", label: "背包", x: 0.94, y: 0.16),
        .init(id: "chat", label: "聊天", x: 0.84, y: 0.16),
    ]

    @State private var buttons: [KeyButton] = defaults

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                ZStack {
                    LecPalette.background.ignoresSafeArea()
                    // 左侧摇杆示意（固定区，布局阶段再放开）
                    Circle()
                        .stroke(LecPalette.line, lineWidth: 2)
                        .frame(width: 110, height: 110)
                        .overlay(Text("摇杆").foregroundColor(LecPalette.muted))
                        .position(x: geo.size.width * 0.16,
                                  y: geo.size.height * 0.74)
                    ForEach($buttons) { $button in
                        Text(button.label)
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .foregroundColor(.white)
                            .frame(width: 62, height: 62)
                            .background(Circle().fill(Color.white.opacity(0.22)))
                            .overlay(Circle().stroke(Color.white.opacity(0.5)))
                            .position(x: geo.size.width * button.x,
                                      y: geo.size.height * button.y)
                            .gesture(
                                DragGesture()
                                    .onChanged { value in
                                        button.x = min(max(
                                            value.location.x / geo.size.width,
                                            0.05), 0.95)
                                        button.y = min(max(
                                            value.location.y / geo.size.height,
                                            0.08), 0.92)
                                    }
                                    .onEnded { _ in save() }
                            )
                    }
                    VStack {
                        Text("拖动按键摆到顺手的位置")
                            .font(.system(.subheadline, design: .rounded))
                            .foregroundColor(LecPalette.muted)
                            .padding(.top, 14)
                        Spacer()
                    }
                }
            }
            .navigationTitle("自定义键位")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("恢复默认") {
                        buttons = Self.defaults
                        save()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard let data = layoutJSON.data(using: .utf8),
              let decoded = try? JSONDecoder().decode([KeyButton].self, from: data),
              !decoded.isEmpty else { return }
        buttons = decoded
    }

    private func save() {
        if let data = try? JSONEncoder().encode(buttons) {
            layoutJSON = String(decoding: data, as: UTF8.self)
        }
    }
}
