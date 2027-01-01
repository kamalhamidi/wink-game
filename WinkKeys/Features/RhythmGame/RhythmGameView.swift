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
            VStack(spacing: 0) {
                header
                MessageLine(message: model.message, count: model.messageCount)
                    .frame(height: 40)
                    .allowsHitTesting(false)
                PianoRail().padding(.horizontal, -12).allowsHitTesting(false)
                SpriteView(scene: scene, preferredFramesPerSecond: 60)
                    .background(Color.deepRed.padding(.horizontal, -12))
                    .allowsHitTesting(false)        // touches go through to the touch pad
                    .accessibilityHidden(true)
                    .overlay { overlay }
                LiveEyes(model: model)
                    .frame(height: 78)
                    .padding(.vertical, 10)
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
        .foregroundStyle(Color.ivory)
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
            camera
                .frame(width: 84, height: 84)
                .padding(7)
                .background(Color.deepRed, in: Circle())
                .overlay {
                    // How much of the song is done.
                    Circle().inset(by: 2.5)
                        .trim(from: 0, to: model.progress)
                        .stroke(Color.brass, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.easeOut(duration: 0.3), value: model.progress)
                }
                .allowsHitTesting(false)
            HStack(alignment: .top) {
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
                Spacer()
                VStack(alignment: .trailing, spacing: 10) {
                    button.frame(height: 44)
                    Lives(count: model.lives).allowsHitTesting(false)
                }
            }
        }
        .foregroundStyle(Color.ivory)
    }

    @ViewBuilder private var button: some View {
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
                VStack(spacing: 10) {
                    Button("Keep playing") { model.resumeAfterInterruption(now: CACurrentMediaTime()) }
                        .buttonStyle(KeyButtonStyle())
                        .accessibilityIdentifier("resume")
                    Button("Leave the song", action: onExit)
                        .buttonStyle(KeyButtonStyle(kind: .red))
                        .accessibilityIdentifier("exit")
                }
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

/// Reads the fast-changing eye values on its own, so the rest of the screen is not redrawn.
/// The pupils look up at the lane of the next tile.
private struct LiveEyes: View {
    let model: RhythmGameModel

    private var look: CGSize {
        switch model.nextLane {
        case .left: CGSize(width: -0.8, height: -0.7)
        case .right: CGSize(width: 0.8, height: -0.7)
        case nil: .zero
        }
    }

    var body: some View {
        LookingEyes(model: model, look: look).animation(.snappy(duration: 0.2), value: model.nextLane)
    }
}

private struct LookingEyes: View {
    let model: RhythmGameModel
    let look: CGSize
    var body: some View { MascotEyes(closedLeft: model.closedLeft, closedRight: model.closedRight, look: look) }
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

private struct MessageLine: View {
    let message: RhythmGameModel.Message
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        text
            .font(.title(size))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityIdentifier("message")
            .keyframeAnimator(initialValue: 1.0, trigger: count) { [reduceMotion] content, scale in
                content.scaleEffect(reduceMotion ? 1 : scale)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(1.3, duration: 0.07)
                    SpringKeyframe(1, duration: 0.25, spring: .snappy)
                }
            }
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
