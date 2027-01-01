import SwiftUI

/// The melody as it was played: higher notes sit higher, long notes are wider, missed notes are hollow.
struct MelodyPicture: View {
    let notes: [PlayedNote]
    @State private var shown = 0.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 14) {
            Canvas { context, size in draw(in: &context, size: size) }
                .frame(height: 124)
                .mask(alignment: .leading) {
                    GeometryReader { Rectangle().frame(width: $0.size.width * shown) }
                }
                .environment(\.layoutDirection, .leftToRight)       // music always runs left to right
                .accessibilityHidden(true)
            HStack(spacing: 18) {
                legend("Perfect", .perfect)
                legend("Good", .good)
                legend("Missed", .missed)
            }
        }
        .onAppear {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 1.1).delay(0.15)) { shown = 1 }
        }
    }

    private func legend(_ title: LocalizedStringKey, _ outcome: PlayedNote.Outcome) -> some View {
        HStack(spacing: 6) {
            Canvas { context, size in
                mark(outcome, in: CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1), context: &context)
            }
            .frame(width: 16, height: 11)
            Text(title)
            Text(notes.count { $0.outcome == outcome }, format: .number).fontWeight(.heavy)
        }
        .font(.system(.footnote, design: .rounded, weight: .medium))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .accessibilityElement(children: .combine)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let pitches = notes.map(\.midi)
        guard let low = pitches.min(), let high = pitches.max() else { return }
        let beats = notes.map(\.beats).reduce(0, +)
        let height: CGFloat = 13
        var x: CGFloat = 0
        for note in notes {
            let width = size.width * note.beats / beats
            let level = high == low ? 0.5 : Double(note.midi - low) / Double(high - low)
            let y = (size.height - height - 2) * (1 - level) + 1
            mark(note.outcome, in: CGRect(x: x + 1, y: y, width: max(3, width - 2.5), height: height), context: &context)
            x += width
        }
    }

    private func mark(_ outcome: PlayedNote.Outcome, in rect: CGRect, context: inout GraphicsContext) {
        let shape = Path(roundedRect: rect, cornerRadius: 3)
        switch outcome {
        case .perfect: context.fill(shape, with: .color(.brass))
        case .good: context.fill(shape, with: .color(.ivory))
        case .missed: context.stroke(shape, with: .color(.ivory), lineWidth: 1.5)
        case .notReached: context.fill(shape, with: .color(.ivory.opacity(0.16)))
        }
    }
}
