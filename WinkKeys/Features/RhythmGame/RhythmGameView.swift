import AVFoundation
import SwiftUI

/// One round on screen. `camera` is the small mirror at the top, or a hand in touch mode.
struct RhythmGameView<Camera: View>: View {
    let model: RhythmGameModel
    let input: any FaceInput
    let onExit: () -> Void
    @ViewBuilder let camera: Camera

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        PlayScreen(driver: model, touch: model.stage == .playing ? input as? TouchFaceInput : nil) {
            PlayHeader(progress: model.progress) { score } camera: { camera } trailing: { controls }
        } message: {
            MessageText(message: model.message).popping(model.messageCount)
        } overlay: {
            overlay
        }
        #if DEBUG
        .overlay(alignment: .bottom) {
            if !model.readout.isEmpty {
                Text(verbatim: model.readout)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Color.ivory)
                    .offset(y: 18)
                    .allowsHitTesting(false)
            }
        }
        #endif
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.interrupt(now: CACurrentMediaTime()) }
        }
        .task {
            for await note in NotificationCenter.default.notifications(named: AVAudioSession.interruptionNotification)
                .map({ $0.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt }) {
                if note == AVAudioSession.InterruptionType.began.rawValue {
                    model.interrupt(now: CACurrentMediaTime())
                }
            }
        }
    }

    private var score: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(model.score, format: .number)
                .font(.title(36))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .contentTransition(.numericText(value: Double(model.score)))
                .animation(.snappy(duration: 0.25), value: model.score)
                .accessibilityIdentifier("score")
            Text("\(model.streak) in a row")
                .font(.system(.subheadline, design: .rounded, weight: .heavy))
                .foregroundStyle(Color.brass)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .opacity(model.streak > 1 ? 1 : 0)
        }
        .frame(maxWidth: 120, alignment: .leading)
        .allowsHitTesting(false)
    }

    private var controls: some View {
        VStack(alignment: .trailing, spacing: 10) {
            Group {
                switch model.stage {
                case .playing:
                    RoundButton(icon: "pause.fill", label: "Pause") { model.interrupt(now: CACurrentMediaTime()) }
                        .accessibilityIdentifier("pause")
                case .loading, .findingFace, .paused(.faceLost):
                    CloseButton(label: "Leave the song", action: onExit).accessibilityIdentifier("exit")
                case .paused(.interrupted), .over:
                    Color.clear.frame(width: 44)        // the pause panel has its own way out
                }
            }
            .frame(height: 44)
            Lives(count: model.lives).allowsHitTesting(false)
        }
    }

    @ViewBuilder private var overlay: some View {
        switch model.stage {
        case .findingFace where model.needsFace:
            Panel(title: "Looking for your face", detail: "Hold the phone at eye level.") { EmptyView() }
        case .paused(.faceLost):
            Panel(title: "I lost your face", detail: "Look at the screen to keep playing.") { EmptyView() }
        case .paused(.interrupted):
            Panel(title: "Paused", detail: "Your song is waiting for you.") {
                VStack(spacing: 10) {
                    Button("Keep playing") { model.resumeAfterInterruption(now: CACurrentMediaTime()) }
                        .buttonStyle(KeyButtonStyle())
                        .accessibilityIdentifier("resume")
                    Button("Leave the song", action: onExit)
                        .buttonStyle(KeyButtonStyle(kind: .red))
                        .accessibilityIdentifier("exit")
                }
            }
        case .loading, .findingFace, .playing, .over:
            EmptyView()
        }
    }
}

private struct Panel<Actions: View>: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    @ViewBuilder let actions: Actions

    var body: some View {
        VStack(spacing: 12) {
            Text(title).font(.title(28))
            Text(detail).font(.copy)
            actions.padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ivory)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.feltRed, in: RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Color.brass, lineWidth: 3))
        .padding(20)
    }
}

private struct Lives: View {
    let count: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<Scoring.rhythmLives, id: \.self) { LifeEye(isOpen: $0 < count) }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count) lives left")
        .accessibilityIdentifier("lives")
    }
}

private struct MessageText: View {
    let message: RhythmGameModel.Message

    var body: some View {
        text.font(.title(size)).monospacedDigit().accessibilityIdentifier("message")
    }

    private var size: CGFloat {
        if case .count = message { 36 } else { 26 }
    }

    private var text: Text {
        switch message {
        case .none: Text(verbatim: " ")
        case .count(let number): Text(number, format: .number).foregroundStyle(Color.brass)
        case .getReady: Text("Get ready")
        case .perfect: Text("Perfect").foregroundStyle(Color.brass)
        case .goodButEarly: Text("Good, a bit early")
        case .goodButLate: Text("Good, a bit late")
        case .wrongEye: Text("Wrong eye")
        case .missed: Text("Missed")
        }
    }
}
