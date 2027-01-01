import SwiftUI

struct ResultsView: View {
    let song: Song
    let result: RoundResult
    let onReplay: () -> Void
    let onMenu: () -> Void

    @State private var winked = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 4) {
                    MascotEyes(
                        closedLeft: result.finished ? 0 : 0.55, closedRight: result.finished ? winked : 0.55,
                        look: CGSize(width: 0, height: result.finished ? 0.3 : 0.9))
                        .frame(height: 100)
                        .padding(.bottom, 16)
                    Group {
                        if result.finished { Text("You played it!") } else { Text("Out of lives") }
                    }
                    .font(.title(36))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier(result.finished ? "finished" : "failed")
                    Text(LocalizedStringKey(song.title)).font(.action).foregroundStyle(Color.brass)
                    Text(result.score, format: .number)
                        .font(.title(84))
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityLabel(Text("Score \(result.score)"))
                        .accessibilityIdentifier("resultScore")

                    VStack(spacing: 20) {
                        MelodyPicture(notes: result.notes)
                        HStack(alignment: .top, spacing: 8) {
                            stat("Accuracy", Text(result.accuracy, format: .percent.precision(.fractionLength(0))), id: "accuracy")
                            stat("Longest streak", Text(result.longestStreak, format: .number), id: "longestStreak")
                            stat("Extra winks", Text(result.extraWinks, format: .number), id: "extraWinks")
                        }
                    }
                    .padding(18)
                    .background(Color.deepRed, in: RoundedRectangle(cornerRadius: 22))
                    .padding(.top, 6)

                    if let delay = result.newDelay {
                        Text("Your timing was a little off the beat, so I set the delay correction to \(Int((delay * 1000).rounded())) ms.")
                            .font(.system(.callout, design: .rounded, weight: .medium))
                            .multilineTextAlignment(.center)
                            .padding(.top, 14)
                            .accessibilityIdentifier("delayChanged")
                    }
                }
                .padding(.top, 16)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            VStack(spacing: 12) {
                Button("Play again", action: onReplay).buttonStyle(KeyButtonStyle())
                Button("Choose a song", action: onMenu).buttonStyle(KeyButtonStyle(kind: .red))
            }
            .padding(.vertical, 12)
        }
        .foregroundStyle(Color.ivory)
        .padding(.horizontal, 20)
        .background(Color.feltRed.ignoresSafeArea())
        .task {
            guard result.finished else { return }
            guard !reduceMotion else { winked = 1; return }
            try? await Task.sleep(for: .milliseconds(600))
            withAnimation(.easeIn(duration: 0.1)) { winked = 1 }
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 0.18)) { winked = 0 }
        }
    }

    private func stat(_ title: LocalizedStringKey, _ value: Text, id: String) -> some View {
        VStack(spacing: 2) {
            value.font(.title(26)).monospacedDigit().accessibilityIdentifier(id)
            Text(title)
                .font(.system(.footnote, design: .rounded, weight: .medium))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }
}
