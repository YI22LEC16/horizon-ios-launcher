import SwiftUI
import UIKit

/// 与桌面启动器一致的视觉语言：近黑底、紫色极光、衬线大标题。
/// 卡片与次要文字使用系统自适应色，深/浅色外观下都可读。
enum Theme {
    static let background = Color(red: 0.03, green: 0.02, blue: 0.07)
    static let cardBackground = Color(uiColor: .secondarySystemBackground)
    static let cardBorder = Color.primary.opacity(0.08)
    static let secondaryText = Color.secondary

    static func accent(_ choice: AccentChoice) -> Color {
        Color(hex: choice.hex)
    }
}

extension Color {
    /// 从 "#RRGGBB" 解析颜色，解析失败时回退为 Horizon 紫。
    init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        var rgb: UInt64 = 0x7C3AED
        if value.count == 6, let parsed = UInt64(value, radix: 16) {
            rgb = parsed
        }
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}

/// 首页英雄区的极光渐变背景（纯 SwiftUI 绘制，不使用任何上游素材）。
struct AuroraBackground: View {
    var accent: Color

    var body: some View {
        // 渐变决定尺寸，椭圆只作 overlay，避免把布局撑宽于屏幕。
        LinearGradient(
            colors: [Color(red: 0.04, green: 0.02, blue: 0.10),
                     Color(red: 0.10, green: 0.04, blue: 0.22),
                     Theme.background],
            startPoint: .top, endPoint: .bottom
        )
        .overlay {
            ZStack {
            Ellipse()
                .fill(accent.opacity(0.55))
                .frame(width: 420, height: 180)
                .blur(radius: 70)
                .offset(x: -110, y: -90)
                .rotationEffect(.degrees(-18))
            Ellipse()
                .fill(Color(red: 0.85, green: 0.20, blue: 0.75).opacity(0.38))
                .frame(width: 380, height: 150)
                .blur(radius: 80)
                .offset(x: 130, y: -30)
                .rotationEffect(.degrees(14))
            Ellipse()
                .fill(Color(red: 0.10, green: 0.55, blue: 0.95).opacity(0.30))
                .frame(width: 320, height: 130)
                .blur(radius: 85)
                .offset(x: 40, y: 110)
                .rotationEffect(.degrees(-8))
            }
        }
        .clipped()
    }
}

/// 玻璃卡片容器。
struct GlassCard<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.cardBorder, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// 小徽标（版本通道、状态等）。
struct Badge: View {
    var text: String
    var color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.22))
            .foregroundColor(color)
            .clipShape(Capsule())
    }
}

/// 统一的空状态/错误状态视图。
struct PlaceholderView: View {
    var systemImage: String
    var title: String
    var message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 34))
                .foregroundColor(Theme.secondaryText)
            Text(title)
                .font(.headline)
            Text(message)
                .font(.subheadline)
                .foregroundColor(Theme.secondaryText)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.bordered)
                    .padding(.top, 4)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 格式化小工具

enum Format {
    static func bytes(_ count: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: count)
    }

    static func compactNumber(_ value: Int) -> String {
        if value >= 1_000_000 {
            return String(format: "%.1fM", Double(value) / 1_000_000)
        }
        if value >= 1_000 {
            return String(format: "%.1fK", Double(value) / 1_000)
        }
        return "\(value)"
    }

    static func date(_ date: Date?) -> String {
        guard let date else { return "—" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }

    static func relativeDate(_ date: Date?) -> String {
        guard let date else { return "从未" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}
