import SwiftUI
import UIKit

/// LEC启动器自己的视觉语言：余烬落日。
/// 深炭棕底、暖奶油字、圆润字体、胖圆角卡片，加一点方块像素点缀。
enum LecPalette {
    static let background = Color(red: 0.09, green: 0.055, blue: 0.035)   // 深炭棕
    static let card = Color(red: 0.155, green: 0.10, blue: 0.065)         // 暖棕卡片
    static let cardSoft = Color(red: 0.20, green: 0.135, blue: 0.085)
    static let ink = Color(red: 1.0, green: 0.95, blue: 0.89)             // 暖奶油
    static let muted = Color(red: 0.80, green: 0.68, blue: 0.55)
    static let line = Color(red: 1.0, green: 0.85, blue: 0.65).opacity(0.14)
}

/// 个性化主题色，存在 @AppStorage("lec.theme") 里，全 App 生效。
enum LecThemeChoice: String, CaseIterable, Identifiable {
    case ember, mint, sky, pink, lime
    var id: String { rawValue }
    var label: String {
        switch self {
        case .ember: return "余烬橙"
        case .mint: return "薄荷"
        case .sky: return "天空蓝"
        case .pink: return "蜜桃粉"
        case .lime: return "青柠"
        }
    }
    var hex: String {
        switch self {
        case .ember: return "#F97316"
        case .mint: return "#2DD4A8"
        case .sky: return "#38BDF8"
        case .pink: return "#FB7185"
        case .lime: return "#A3E635"
        }
    }
    var color: Color { Color(hex: hex) }
    /// 落日渐变的另一端颜色。
    var companionHex: String {
        switch self {
        case .ember: return "#FBBF24"
        case .mint: return "#FDE68A"
        case .sky: return "#F9A8D4"
        case .pink: return "#FDBA74"
        case .lime: return "#FDE047"
        }
    }
    var companion: Color { Color(hex: companionHex) }
}

private struct LecAccentKey: EnvironmentKey {
    static let defaultValue: Color = LecThemeChoice.ember.color
}

extension EnvironmentValues {
    /// 当前个性化主题色，由根视图注入。
    var lecAccent: Color {
        get { self[LecAccentKey.self] }
        set { self[LecAccentKey.self] = newValue }
    }
}

extension Color {
    /// 从 "#RRGGBB" 解析颜色，解析失败时回退为余烬橙。
    init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        var rgb: UInt64 = 0xF97316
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

/// 方块像素点缀：一小片错落的小方块，像夕阳下散落的方块。
/// 用 Canvas 绘制，尺寸完全由外部 frame 决定，不会撑宽布局。
struct PixelPattern: View {
    var color: Color
    var seed: Int = 7

    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 14
            let cols = max(1, Int(size.width / cell))
            let rows = max(1, Int(size.height / cell))
            for row in 0..<rows {
                for col in 0..<cols {
                    // 确定性的伪随机，让图案每次打开都一样。
                    let hash = (col * 31 + row * 17 + seed * 13) % 10
                    guard hash < 3 else { continue }
                    let opacity = 0.10 + Double(hash) * 0.09
                    let rect = CGRect(x: CGFloat(col) * cell + 2,
                                      y: CGFloat(row) * cell + 2,
                                      width: cell - 5, height: cell - 5)
                    context.fill(Path(roundedRect: rect, cornerRadius: 3),
                                 with: .color(color.opacity(opacity)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// 胖圆角卡片，LEC启动器的基本容器。
struct ChunkyCard<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(LecPalette.card)
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(LecPalette.line, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// 小徽标（版本通道、状态等）。
struct Badge: View {
    var text: String
    var color: Color

    var body: some View {
        Text(text)
            .font(.system(.caption2, design: .rounded).weight(.bold))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(color.opacity(0.22))
            .foregroundColor(color)
            .clipShape(Capsule())
    }
}

/// 头像圆：昵称首字 + 主题色底。
struct AvatarCircle: View {
    var nickname: String
    var accent: Color
    var size: CGFloat = 52

    var body: some View {
        ZStack {
            Circle().fill(accent.gradient)
            Text(String(nickname.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(Color.white.opacity(0.25), lineWidth: 2))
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
                .foregroundColor(LecPalette.muted)
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundColor(LecPalette.ink)
            Text(message)
                .font(.system(.subheadline, design: .rounded))
                .foregroundColor(LecPalette.muted)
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
