import AVFoundation
import SpriteKit
import SwiftUI

/// One round on screen. `camera` is the small mirror at the top, or nothing in touch mode.
struct RhythmGameView<Camera: View>: View {
    let model: RhythmGameModel
    let input: any FaceInput
    let onExit: () -> Void
    @ViewBuilder let camera: Camera

    @State private var scene = LaneScene()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            Color.feltRed.ignoresSafeArea()
            if let touch = input as? TouchFaceInput, model.stage == .playing {
                TouchPad(input: touch).ignoresSafeArea()
            }
            VStack(spacing: 8) {
                header
                MessageLine(message: model.message).allowsHitTesting(false)
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .overlay { overlay }
                LiveEyes(model: model)
                    .frame(height: 72)
                    .padding(.vertical, 6)
                    .allowsHitTesting(false)
                #if DEBUG
                if !model.readout.isEmpty {
                    Text(verbatim: model.readout)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(Color.ivory)
                        .allowsHitTesting(false)
                }
                #endif
            }
            .padding(.horizontal, 12)
        }
        .persistentSystemOverlays(.hidden)
        .defersSystemGestures(on: .bottom)
        .onAppear { scene.driver = model }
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

    private var header: some View {
        ZStack(alignment: .top) {
            camera.frame(width: 84, height: 84).allowsHitTesting(false)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.score, format: .number)
                        .font(.system(.title, design: .rounded, weight: .heavy))
                        .monospacedDigit()
                        .accessibilityIdentifier("score")
                    Text("Streak \(model.streak)")
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(Color.brass)
                }
                .allowsHitTesting(false)
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    Button(action: onExit) {
                        Image(systemName: "xmark")
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .frame(width: 44, height: 44)
                            .background(Color.deepRed, in: Circle())
                    }
                    .accessibilityLabel("Leave the song")
                    .accessibilityIdentifier("exit")
                    Lives(count: model.lives).allowsHitTesting(false)
                }
            }
        }
        .foregroundStyle(Color.ivory)
        .frame(minHeight: 84)
    }

    @ViewBuilder private var overlay: some View {
        switch model.stage {
        case .loading:
            ProgressView().tint(Color.feltRed)
        case .findingFace:
            Panel(title: "Looking for your face", detail: "Hold the phone at eye level.") { EmptyView() }
        case .paused(.faceLost):
            Panel(title: "I lost your face", detail: "Look at the screen to keep playing.") { EmptyView() }
        case .paused(.interrupted):
            Panel(title: "Paused", detail: "Your song is waiting for you.") {
                Button("Keep playing") { model.resumeAfterInterruption(now: CACurrentMediaTime()) }
                    .buttonStyle(BigButtonStyle())
                    .accessibilityIdentifier("resume")
            }
        case .playing, .over:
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
            Text(title).font(.system(.title2, design: .rounded, weight: .heavy))
            Text(detail).font(.system(.body, design: .rounded))
            actions
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ivory)
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(Color.deepRed, in: RoundedRectangle(cornerRadius: 24))
        .padding(20)
    }
}

/// Reads the fast-changing eye values on its own, so the rest of the screen is not redrawn.
private struct LiveEyes: View {
    let model: RhythmGameModel
    var body: some View { MascotEyes(closedLeft: model.closedLeft, closedRight: model.closedRight) }
}

private struct Lives: View {
    let count: Int
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<Scoring.rhythmLives, id: \.self) { index in
                Image(systemName: index < count ? "heart.fill" : "heart")
                    .font(.footnote)
                    .foregroundStyle(index < count ? Color.brass : Color.ivory.opacity(0.5))
            }
        }
        .accessibilityElement()
        .accessibilityLabel("\(count) lives left")
        .accessibilityIdentifier("lives")
    }
}

private struct MessageLine: View {
    let message: RhythmGameModel.Message
    var body: some View {
        Group {
            switch message {
            case .none: Text(verbatim: " ")
            case .perfect: Text("Perfect").foregroundStyle(Color.brass)
            case .good: Text("Good")
            case .wrongEye: Text("Wrong eye")
            case .missed: Text("Missed")
            }
        }
        .font(.system(.title3, design: .rounded, weight: .heavy))
        .foregroundStyle(Color.ivory)
        .accessibilityIdentifier("message")
    }
}
