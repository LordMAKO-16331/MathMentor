import SwiftUI

enum AppTheme {
    static let margin: CGFloat = 20
    static let section: CGFloat = 24
    static let radius: CGFloat = 22
    static let paper = adaptive(0xFFFCF7, 0x102322)
    static let surface = adaptive(0xFFFFFF, 0x233D3A)
    static let ink = adaptive(0x103D39, 0xF1FFFA)
    static let muted = adaptive(0x536863, 0xC1D6D0)
    static let teal = adaptive(0x00796F, 0x75E2CB)
    static let action = Color(red: 0, green: 0.38, blue: 0.35)
    static let mint = adaptive(0xDFF3E9, 0x193F39)
    static let blue = adaptive(0xE0EEFF, 0x203C58)
    static let orange = adaptive(0xFFE8D3, 0x503727)
    static let green = adaptive(0xDDF5EA, 0x164A3E)
    static let violet = adaptive(0x5142A7,0xCBC3FF)
    static let azure = adaptive(0x285FA5, 0xA4CFFF)
    static let error = adaptive(0xBC1828, 0xFF8488)
    static let gold = adaptive(0x875C00, 0xFFD657)
    static let amber = adaptive(0xA84C12, 0xFFBB83)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        #if os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
        #else
        return Color(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(value >> 16) / 255, green: CGFloat(value >> 8 & 255) / 255,
                           blue: CGFloat(value & 255) / 255, alpha: 1)
        })
        #endif
    }
}

struct MentorButton: ButtonStyle {
    enum Kind { case primary, secondary, danger, existing, guide, training, favorite, row }
    var kind: Kind = .secondary
    @Environment(\.isEnabled) private var enabled
    init(_ kind: Kind = .secondary) { self.kind = kind }
    func makeBody(configuration: Configuration) -> some View {
        let destructive = configuration.role == .destructive || kind == .danger
        let filled = kind == .primary || destructive || kind == .guide
        let color: Color = destructive ? Color(red: 0.72, green: 0.14, blue: 0.15) : (kind == .guide ? Color(red:0.29,green:0.25,blue:0.70) : AppTheme.action)
        let ink = kind == .training ? AppTheme.azure : (kind == .favorite ? AppTheme.gold : AppTheme.teal)
        let fill = kind == .training ? AppTheme.blue : (kind == .favorite ? AppTheme.gold.opacity(0.12) : (kind == .row ? AppTheme.surface : AppTheme.mint))
        return Group {
            if kind == .existing { configuration.label }
            else {
                configuration.label.font(.body.weight(.semibold))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12).padding(.vertical, 4)
                    .frame(minWidth: 44, minHeight: 44)
                    .foregroundStyle(filled ? Color.white : ink)
                    .background(filled ? color : fill, in: RoundedRectangle(cornerRadius: 14))
                    .contentShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .opacity(enabled ? (configuration.isPressed ? 0.66 : 1) : 0.42)
        .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

extension View {
    func mentorCard() -> some View {
        padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(AppTheme.surface, in: RoundedRectangle(cornerRadius: AppTheme.radius))
    }
}
