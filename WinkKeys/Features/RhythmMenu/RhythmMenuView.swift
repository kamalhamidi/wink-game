import SwiftUI

struct RhythmMenuView: View {
    @Environment(AppRouter.self) private var router
    @State private var level = Level.easy
    @State private var keysAreIn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            MenuMascot(level: level)
                .frame(maxHeight: 128)
                .padding(.horizontal, 14)
                .padding(.top, 12)
            Text(verbatim: Constants.displayName)
                .font(.title(52))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            LevelPicker(level: $level).padding(.top, 16).padding(.bottom, 14)
            inputButton
            SongKeyboard(songs: Song.all) { router.play($0, level) }
                .frame(minHeight: 250)
                .padding(.bottom, 14)
                .background {
                    Color.deepRed.padding(.horizontal, -40).ignoresSafeArea(edges: .bottom)
                }
                .offset(y: keysAreIn || reduceMotion ? 0 : 420)
        }
        .foregroundStyle(Color.ivory)
        .padding(.horizontal, 16)
        .background(Color.feltRed.ignoresSafeArea())
        .onAppear { withAnimation(.spring(duration: 0.6, bounce: 0.18)) { keysAreIn = true } }
    }

    @ViewBuilder private var inputButton: some View {
        if !AppRouter.mustUseTouch {
            if router.prefersTouch {
                smallButton("Play with the camera", icon: "camera.fill") { router.prefersTouch = false }
            } else if router.calibration != nil {
                smallButton("Calibrate my winks again", icon: "eye.fill") { router.calibration = nil }
            }
        }
    }

    private func smallButton(_ title: LocalizedStringKey, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(Color.brass)
                .frame(minHeight: 44)
        }
        .padding(.bottom, 6)
    }
}

/// Three speeds in a groove, with a brass slider on the chosen one.
private struct LevelPicker: View {
    @Binding var level: Level
    @Namespace private var slider

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Level.allCases) { option in
                let isChosen = option == level
                Button { withAnimation(.snappy(duration: 0.25)) { level = option } } label: {
                    Text(option.title)
                        .font(.system(.headline, design: .rounded, weight: .heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity, minHeight: 46)
                        .foregroundStyle(isChosen ? Color.ink : Color.ivory)
                        .background {
                            if isChosen {
                                Capsule().fill(Color.brass).matchedGeometryEffect(id: "slider", in: slider)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isChosen ? .isSelected : [])
                .accessibilityIdentifier("level-\(option.id)")
            }
        }
        .padding(4)
        .background(Color.deepRed, in: Capsule())
    }
}

/// Sleepy on Easy, awake on Medium, staring on Fast. Winks now and then, because that is the game.
private struct MenuMascot: View {
    let level: Level
    @State private var left = 1.0
    @State private var right = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rest: Double {
        switch level {
        case .easy: 0.34
        case .medium: 0.1
        case .fast: 0
        }
    }

    var body: some View {
        MascotEyes(
            closedLeft: max(left, rest), closedRight: max(right, rest), look: CGSize(width: 0, height: 0.45),
            pupil: level == .fast ? 1.18 : 1)
            .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.3), value: level)
            .task {
                guard !reduceMotion else { left = 0; return }       // a still wink
                try? await Task.sleep(for: .milliseconds(450))
                withAnimation(.spring(duration: 0.35)) { left = 0; right = 0 }
                try? await Task.sleep(for: .seconds(1))
                while !Task.isCancelled {
                    await wink(.right)
                    try? await Task.sleep(for: .seconds(4))
                    guard !Task.isCancelled else { return }
                    await wink(.left)
                    try? await Task.sleep(for: .seconds(4))
                }
            }
    }

    private func wink(_ side: Side) async {
        let isLeft = side == .left
        withAnimation(.easeIn(duration: 0.1)) { if isLeft { left = 1 } else { right = 1 } }
        try? await Task.sleep(for: .milliseconds(380))
        withAnimation(.easeOut(duration: 0.16)) { if isLeft { left = 0 } else { right = 0 } }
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
