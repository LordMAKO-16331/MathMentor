import SwiftUI

struct HomeHeroIllustration: View {
    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            let scale = min(size.width / 300, size.height / 138)
            context.scaleBy(x: scale, y: scale)

            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ color: Color) {
                context.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r),
                             with: .color(color))
            }
            func glyph(_ text: String, _ x: CGFloat, _ y: CGFloat, _ font: CGFloat, _ color: Color) {
                context.draw(Text(text).font(.system(size: font, weight: .semibold, design: .rounded))
                    .foregroundColor(color), at: CGPoint(x: x, y: y))
            }

            glyph("+", -120, -28, 32, AppTheme.teal)
            glyph("÷", -108, 29, 26, AppTheme.azure)
            glyph("×", 115, -34, 28, AppTheme.amber)
            glyph("−", 130, 22, 26, AppTheme.teal)
            context.rotate(by: .degrees(-6))
            box(-82, -48, 158, 107, 12, AppTheme.action)
            box(-76, -53, 148, 106, 10, .white)
            for y in stride(from: -34, through: 38, by: 18) {
                box(-87, CGFloat(y), 22, 5, 2.5, .gray)
            }
            for y in [-11, 15, 41] {
                box(-56, CGFloat(y), 116, 1, 0, .teal.opacity(0.22))
            }
            glyph("3x + 2 = 14", 2, -25, 19, AppTheme.action)
            glyph("3x = 12", 2, 1, 19, AppTheme.action)
            box(-30, 18, 64, 22, 6, .yellow.opacity(0.4))
            glyph("x = 4", 2, 28, 19, AppTheme.action)

            context.translateBy(x: 78, y: 12)
            context.rotate(by: .degrees(36))
            box(-8, -49, 16, 19, 5, .pink)
            box(-8, -38, 16, 77, 1, .yellow)
            box(3, -38, 5, 77, 1, .orange)
            box(-8, -40, 16, 7, 1, .gray)
            var tip = Path()
            tip.addLines([.init(x: -8,y: 39), .init(x: 8,y: 39), .init(x: 0,y: 56)])
            context.fill(tip, with: .color(Color(red: 0.94, green: 0.73, blue: 0.51)))
            box(-2, 50, 4, 6, 2, .black)
        }
        .accessibilityHidden(true)
    }
}
