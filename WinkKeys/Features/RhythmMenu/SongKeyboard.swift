import SwiftUI

/// Three piano keys, one for each song. Together with the eyes above, they are the mascot's grin.
struct SongKeyboard: View {
    let songs: [Song]
    let onPlay: (Song) -> Void

    private static let gap: CGFloat = 4
    private static let blackKeyShare = 0.46

    var body: some View {
        GeometryReader { proxy in
            let width = (proxy.size.width - Self.gap * CGFloat(songs.count - 1)) / CGFloat(songs.count)
            ZStack(alignment: .top) {
                HStack(spacing: Self.gap) {
                    ForEach(songs) { song in
                        Button { onPlay(song) } label: {
                            SongLabel(song: song).padding(.top, proxy.size.height * Self.blackKeyShare + 6)
                        }
                            .buttonStyle(WhiteKeyStyle())
                            .accessibilityIdentifier("song-\(song.id)")
                    }
                }
                HStack(spacing: width + Self.gap - width * 0.5) {
                    ForEach(songs.dropLast()) { _ in
                        BlackKey().frame(width: width * 0.5, height: proxy.size.height * Self.blackKeyShare)
                    }
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                PianoRail().padding(.horizontal, -40)
            }
        }
    }
}

private struct SongLabel: View {
    let song: Song

    var body: some View {
        VStack(spacing: 6) {
            Spacer(minLength: 0)
            Text(LocalizedStringKey(song.title))
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .lineLimit(3)
                .minimumScaleFactor(0.5)
            Text(LocalizedStringKey(song.composer))
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Image(systemName: "play.fill")
                .font(.system(size: 20, weight: .heavy))
                .frame(width: 46, height: 46)
                .background(Color.brass, in: Circle())
                .padding(.top, 6)
                .accessibilityHidden(true)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ink)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(.horizontal, 8)
        .padding(.bottom, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

private struct WhiteKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 18, bottomTrailingRadius: 18)
        configuration.label
            .background {
                ZStack(alignment: .bottom) {
                    shape.fill(Color.ivory)
                    // The front edge of the key, which disappears as the key goes down.
                    shape.fill(Color.ivoryDark)
                        .overlay(alignment: .top) { Color.ink.opacity(0.10).frame(height: 1) }
                        .frame(height: configuration.isPressed ? 8 : 18)
                }
            }
            .overlay(alignment: .top) {
                LinearGradient(colors: [Color.ink.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 46)
            }
            .overlay { if configuration.isPressed { shape.fill(Color.ink.opacity(0.06)) } }
            .contentShape(Rectangle())
            .offset(y: configuration.isPressed ? 9 : 0)
            .animation(.snappy(duration: 0.1), value: configuration.isPressed)
    }
}

struct BlackKey: View {
    var body: some View {
        GeometryReader { proxy in
            let shape = UnevenRoundedRectangle(bottomLeadingRadius: 10, bottomTrailingRadius: 10)
            ZStack(alignment: .bottom) {
                shape.fill(Color.ink)
                // The top face catches the light; the front face stays dark.
                UnevenRoundedRectangle(bottomLeadingRadius: 8, bottomTrailingRadius: 8)
                    .fill(LinearGradient(
                        colors: [.white.opacity(0.05), .white.opacity(0.22)], startPoint: .top, endPoint: .bottom))
                    .padding(.horizontal, 5)
                    .padding(.bottom, proxy.size.height * 0.11)
            }
            .shadow(color: Color.ink.opacity(0.4), radius: 5, x: 3, y: 5)
        }
    }
}
