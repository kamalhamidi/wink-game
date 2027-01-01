import SwiftUI

struct ResultsView: View {
    let song: Song
    let result: RoundResult
    let onReplay: () -> Void
    let onMenu: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                MascotEyes(closedLeft: 0, closedRight: result.finished ? 1 : 0.5).frame(height: 84)
                Group {
                    if result.finished { Text("You played it!") } else { Text("Out of lives") }
                }
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .accessibilityIdentifier(result.finished ? "finished" : "failed")
                Text(LocalizedStringKey(song.title)).font(.system(.headline, design: .rounded)).foregroundStyle(Color.brass)

                VStack(spacing: 0) {
                    row("Score", Text(result.score, format: .number), id: "resultScore")
                    row("Accuracy", Text(result.accuracy, format: .percent.precision(.fractionLength(0))), id: "accuracy")
                    row("Longest streak", Text(result.longestStreak, format: .number), id: "longestStreak")
                    row("Extra winks", Text(result.extraWinks, format: .number), id: "extraWinks")
                }
                .padding(.vertical, 8)
                .background(Color.ivory, in: RoundedRectangle(cornerRadius: 20))

                if let delay = result.newDelay {
                    Text("Your timing was a little off the beat, so I set the delay correction to \(Int((delay * 1000).rounded())) ms.")
                        .font(.system(.callout, design: .rounded))
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("delayChanged")
                }
                Button("Play again", action: onReplay).buttonStyle(BigButtonStyle())
                Button("Choose a song", action: onMenu)
                    .buttonStyle(BigButtonStyle(fill: .deepRed, text: .ivory))
            }
            .foregroundStyle(Color.ivory)
            .padding(24)
        }
        .background(Color.feltRed.ignoresSafeArea())
    }

    private func row(_ title: LocalizedStringKey, _ value: Text, id: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            value.fontWeight(.heavy).monospacedDigit().accessibilityIdentifier(id)
        }
        .font(.system(.title3, design: .rounded))
        .foregroundStyle(Color.ink)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }
}
