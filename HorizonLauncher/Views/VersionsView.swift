import SwiftUI

/// 版本：只看跟这台手机有关的事——游戏版本、引擎核心、游戏资源和启动器本身。
/// 桌面版的发布包在 iOS 上跑不了，所以这里不列、也不用挑。
struct VersionsView: View {
    @Environment(\.lecAccent) private var accent

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("不用挑版本。游戏和引擎都随 LEC启动器 一起走，这里只看它们现在到哪一步了。")
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundColor(LecPalette.muted)

                    statusCard(
                        systemImage: "shippingbox.fill",
                        title: "游戏版本",
                        badge: "26.3",
                        badgeColor: accent,
                        detail: "Minecraft: Java Edition 26.3。这是引擎核心支持的版本，固定随引擎更新，不用自己选。"
                    )

                    statusCard(
                        systemImage: "cpu.fill",
                        title: "引擎核心",
                        badge: EngineBridge.engineAvailable ? "已内置" : "接入中",
                        badgeColor: Color(hex: "#F59E0B"),
                        detail: EngineBridge.engineAvailable ? "引擎已内置在 App 里，点首页「开始游戏」就能进。" : "引擎会内置在 App 里，不用单独下载桌面版。"
                    )

                    statusCard(
                        systemImage: "arrow.down.circle.fill",
                        title: "游戏资源",
                        badge: EngineBridge.resourcesReady ? "已准备" : "未准备",
                        badgeColor: LecPalette.muted,
                        detail: EngineBridge.resourcesReady ? "资源已在手机上准备好，可以直接进游戏。" : "还没准备。第一次进游戏时，会在手机上下载并准备好，不用电脑帮忙。"
                    )

                    statusCard(
                        systemImage: "sunset.fill",
                        title: "LEC启动器",
                        badge: AppConfig.launcherVersion,
                        badgeColor: accent,
                        detail: "这是你现在用的外壳版本。有新版时，装新版安装包覆盖就行，你的数据会保留。"
                    )
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 30)
            }
            .background(LecPalette.background.ignoresSafeArea())
            .navigationTitle("版本")
        }
    }

    private func statusCard(systemImage: String, title: String,
                            badge: String, badgeColor: Color,
                            detail: String) -> some View {
        ChunkyCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(accent.opacity(0.18))
                            .frame(width: 42, height: 42)
                        Image(systemName: systemImage)
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundColor(accent)
                    }
                    Text(title)
                        .font(.system(.headline, design: .rounded))
                        .foregroundColor(LecPalette.ink)
                    Spacer()
                    Badge(text: badge, color: badgeColor)
                }
                Text(detail)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundColor(LecPalette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
