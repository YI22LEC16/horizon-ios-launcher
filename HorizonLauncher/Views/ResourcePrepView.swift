import SwiftUI

/// 资源准备页（我们自己的界面）：第一次点开始游戏、资源没齐时进这里。
/// 从 Mojang 官方地址下载玩家自己的游戏文件，校验后组装；进度、取消、
/// 重试都在这里。准备齐了自动进游戏；数据表没齐就如实说还差多少。
struct ResourcePrepView: View {
    @Environment(\.lecAccent) private var accent
    @Environment(\.dismiss) private var dismiss
    @StateObject private var preparer = ResourcePreparer()
    @State private var confirmedOwnership = false
    /// 准备齐了要进游戏时回调（外层切横屏交棒引擎）。
    var onReady: () -> Void

    var body: some View {
        ZStack {
            LecPalette.background.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    header
                    explanation
                    if preparer.isRunning || preparer.phase == .partial(missing: 0)
                        || isPartial || preparer.phase == .complete {
                        progressCard
                    }
                    statusCard
                    actions
                }
                .padding(22)
            }
        }
        .onChange(of: preparer.phase) { _, phase in
            if phase == .complete {
                onReady()
            }
        }
    }

    private var isPartial: Bool {
        if case .partial = preparer.phase { return true }
        return false
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("准备游戏资源")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundColor(LecPalette.ink)
            Text("第一次玩要先准备，之后就不用了。")
                .font(.system(.subheadline, design: .rounded))
                .foregroundColor(LecPalette.muted)
        }
    }

    private var explanation: some View {
        ChunkyCard {
            VStack(alignment: .leading, spacing: 10) {
                Label("游戏文件从 Mojang 官方服务器下载",
                      systemImage: "arrow.down.circle.fill")
                Label("下载的是你自己购买的 Minecraft Java 版 26.3",
                      systemImage: "checkmark.seal.fill")
                Label("启动器不打包、不分发任何游戏文件",
                      systemImage: "lock.fill")
                Text("上游 Horizon 要求下载前验证正版所有权。LEC启动器的正版登录还没接上，所以先请你确认：你拥有 Minecraft: Java Edition。离线账号照常能用。")
                    .font(.footnote)
                    .foregroundColor(LecPalette.muted)
                Toggle("我拥有 Minecraft: Java Edition", isOn: $confirmedOwnership)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .tint(accent)
                    .disabled(preparer.isRunning)
            }
            .font(.system(.subheadline, design: .rounded))
            .foregroundColor(LecPalette.ink)
        }
    }

    private var progressCard: some View {
        ChunkyCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(preparer.stage.isEmpty ? "准备中…" : preparer.stage)
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(LecPalette.ink)
                    Spacer()
                    Text("\(Int(preparer.fraction * 100))%")
                        .font(.system(.headline, design: .rounded).monospacedDigit())
                        .foregroundColor(accent)
                }
                ProgressView(value: preparer.fraction)
                    .tint(accent)
                if !preparer.detail.isEmpty {
                    Text(preparer.detail)
                        .font(.footnote.monospacedDigit())
                        .foregroundColor(LecPalette.muted)
                }
                Text("保持 App 在前台，别切走。")
                    .font(.footnote)
                    .foregroundColor(LecPalette.muted)
            }
        }
    }

    @ViewBuilder
    private var statusCard: some View {
        switch preparer.phase {
        case .partial(let missing):
            ChunkyCard {
                VStack(alignment: .leading, spacing: 8) {
                    Label("下载和组装完成了", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("还差 \(missing) 张核心数据表——这是我们自己写 Rust 导出器逐个补的部分，还没写完，所以现在还进不了游戏。不糊弄你，补齐了会更新。")
                        .font(.subheadline)
                        .foregroundColor(LecPalette.muted)
                }
                .font(.system(.subheadline, design: .rounded))
                .foregroundColor(LecPalette.ink)
            }
        case .failed(let message):
            ChunkyCard {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(.orange)
            }
        case .cancelled:
            ChunkyCard {
                Text(preparer.stage)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(LecPalette.muted)
            }
        default:
            EmptyView()
        }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            if preparer.isRunning {
                Button(role: .destructive) {
                    preparer.cancel()
                } label: {
                    Text("取消")
                        .font(.system(.headline, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .background(LecPalette.card)
                .foregroundColor(.red)
                .clipShape(Capsule())
            } else {
                Button {
                    preparer.start()
                } label: {
                    Text(startTitle)
                        .font(.system(.headline, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .background(confirmedOwnership ? accent : LecPalette.cardSoft)
                .foregroundColor(.white)
                .clipShape(Capsule())
                .disabled(!confirmedOwnership)
            }
            Button("返回") { dismiss() }
                .font(.system(.subheadline, design: .rounded))
                .foregroundColor(LecPalette.muted)
                .disabled(preparer.isRunning)
        }
    }

    private var startTitle: String {
        switch preparer.phase {
        case .failed, .cancelled: return "继续准备"
        case .partial: return "重新检查组装"
        default: return "开始准备"
        }
    }
}
