import SwiftUI
import UIKit

enum Palette: UInt32 {
    case feltRed = 0x7D1526
    case deepRed = 0x4D0A17
    case ivory = 0xF6EFDF
    case ivoryDark = 0xEADFC8
    case ink = 0x1A1416
    case brass = 0xE5B04A

    static func ui(_ color: Palette) -> UIColor {
        UIColor(
            red: CGFloat(color.rawValue >> 16 & 0xFF) / 255, green: CGFloat(color.rawValue >> 8 & 0xFF) / 255,
            blue: CGFloat(color.rawValue & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    static let feltRed = Color(uiColor: Palette.ui(.feltRed))
    static let deepRed = Color(uiColor: Palette.ui(.deepRed))
    static let ivory = Color(uiColor: Palette.ui(.ivory))
    static let ivoryDark = Color(uiColor: Palette.ui(.ivoryDark))
    static let ink = Color(uiColor: Palette.ui(.ink))
    static let brass = Color(uiColor: Palette.ui(.brass))
}

struct BigButtonStyle: ButtonStyle {
    var fill = Color.brass
    var text = Color.ink

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.title3, design: .rounded, weight: .heavy))
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill, in: RoundedRectangle(cornerRadius: 18))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}
