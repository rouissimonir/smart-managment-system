import SwiftUI

extension Color {
    static let waslIvory = Color(red: 250 / 255, green: 248 / 255, blue: 242 / 255)
    static let waslInk = Color(red: 22 / 255, green: 47 / 255, blue: 43 / 255)
    static let waslTeal = Color(red: 16 / 255, green: 102 / 255, blue: 83 / 255)
    static let waslGold = Color(red: 170 / 255, green: 128 / 255, blue: 56 / 255)
    static let waslDark = Color(red: 16 / 255, green: 28 / 255, blue: 26 / 255)
    static let waslDarkText = Color(red: 242 / 255, green: 239 / 255, blue: 229 / 255)
    static let waslCover = Color(red: 22 / 255, green: 47 / 255, blue: 43 / 255).opacity(0.12)
}

struct WaslBackground: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .background(scheme == .dark ? Color.waslDark : Color.waslIvory)
            .foregroundStyle(scheme == .dark ? Color.waslDarkText : Color.waslInk)
    }
}

extension View {
    func waslBackground() -> some View {
        modifier(WaslBackground())
    }
}
