import SwiftUI

struct RhythmMenuView: View {
    @Environment(AppRouter.self) private var router
    @State private var level = Level.easy

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                MascotEyes(closedLeft: 0, closedRight: 1).frame(height: 90)
                Text(verbatim: Constants.displayName)
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                levelPicker
                ForEach(Song.all) { song in
                    Button { router.play(song, level) } label: { SongCard(song: song) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("song-\(song.id)")
                }
                inputButton
            }
            .foregroundStyle(Color.ivory)
            .padding(24)
        }
        .background(Color.feltRed.ignoresSafeArea())
    }

    @ViewBuilder private var inputButton: some View {
        if !AppRouter.mustUseTouch {
            if router.prefersTouch {
                Button("Play with the camera") { router.prefersTouch = false }
                    .buttonStyle(BigButtonStyle(fill: .deepRed, text: .ivory))
            } else if router.calibration != nil {
                Button("Calibrate my winks again") { router.calibration = nil }
                    .buttonStyle(BigButtonStyle(fill: .deepRed, text: .ivory))
            }
        }
    }

    private var levelPicker: some View {
        HStack(spacing: 8) {
            ForEach(Level.allCases) { option in
                Button { level = option } label: {
                    Text(option.title)
                        .font(.system(.headline, design: .rounded, weight: .heavy))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(option == level ? Color.ink : Color.ivory)
                        .background(option == level ? Color.brass : Color.deepRed, in: RoundedRectangle(cornerRadius: 14))
                }
                .accessibilityAddTraits(option == level ? .isSelected : [])
                .accessibilityIdentifier("level-\(option.id)")
            }
        }
    }
}

extension Level {
    var title: LocalizedStringKey {
        switch self {
        case .easy: "Easy"
        case .medium: "Medium"
        case .fast: "Fast"
        }
    }
}

private struct SongCard: View {
    let song: Song
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(LocalizedStringKey(song.title)).font(.system(.title3, design: .rounded, weight: .heavy))
                Text(LocalizedStringKey(song.composer)).font(.system(.subheadline, design: .rounded))
            }
            Spacer()
            Image(systemName: "play.fill").font(.title2).foregroundStyle(Color.feltRed)
        }
        .foregroundStyle(Color.ink)
        .padding(20)
        .background(Color.ivory, in: RoundedRectangle(cornerRadius: 20))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
