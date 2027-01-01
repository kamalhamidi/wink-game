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

extension Font {
    static func title(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static let action = Font.system(.title3, design: .rounded, weight: .heavy)
    static let copy = Font.system(.body, design: .rounded, weight: .medium)
}

/// A button that goes down like a piano key.
struct KeyButtonStyle: ButtonStyle {
    enum Kind { case brass, red }
    var kind = Kind.brass

    private static let travel: CGFloat = 6

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16)
        let fill = kind == .brass ? Color.brass : Color.deepRed
        configuration.label
            .font(.action)
            .multilineTextAlignment(.center)
            .foregroundStyle(kind == .brass ? Color.ink : Color.ivory)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(fill, in: shape)
            .offset(y: configuration.isPressed ? Self.travel - 1 : 0)
            .background {
                shape.fill(fill).overlay(shape.fill(Color.ink.opacity(0.42))).offset(y: Self.travel)
            }
            .padding(.bottom, Self.travel)
            .animation(.snappy(duration: 0.12), value: configuration.isPressed)
    }
}

/// A round button at the top of a screen.
struct RoundButton: View {
    let icon: String
    let label: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.ivory)
                .frame(width: 44, height: 44)
                .background(Color.deepRed, in: Circle())
        }
        .accessibilityLabel(label)
    }
}

struct CloseButton: View {
    let label: LocalizedStringKey
    let action: () -> Void
    var body: some View { RoundButton(icon: "xmark", label: label, action: action) }
}

/// The brass rail and felt strip that the keys come out from under.
struct PianoRail: View {
    var body: some View {
        VStack(spacing: 0) {
            Color.brass.frame(height: 7)
                .overlay(alignment: .top) { Color.white.opacity(0.45).frame(height: 2) }
            Color.deepRed.frame(height: 9)
        }
        .accessibilityHidden(true)
    }
}
