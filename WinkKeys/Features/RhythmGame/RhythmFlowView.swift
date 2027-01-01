import SwiftUI

struct RhythmFlowView: View {
    @State var flow: RhythmFlow
    @Environment(AppRouter.self) private var router

    var body: some View {
        Group {
            switch flow.stage {
            case .starting:
                Color.feltRed.ignoresSafeArea()
            case .unsupported:
                NoCameraView(
                    title: "This iPhone cannot see winks",
                    detail: "Winking needs a Face ID camera. You can play every song by touch instead.",
                    offersSettings: false, onTouch: switchToTouch, onExit: router.showMenu)
            case .cameraDenied:
                NoCameraView(
                    title: "The camera is off",
                    detail: "Allow the camera in Settings to play by winking. Your face data stays on your iPhone.",
                    offersSettings: true, onTouch: switchToTouch, onExit: router.showMenu)
            case .calibrating(let model):
                CalibrationView(model: model, onTouch: switchToTouch, onExit: router.showMenu) { camera }
            case .learning(let model):
                if let input = flow.input {
                    TutorialView(
                        model: model, input: input, onSkip: flow.finishLearning, onExit: router.showMenu) { camera }
                }
            case .playing(let model):
                if let input = flow.input {
                    RhythmGameView(model: model, input: input, onExit: router.showMenu) { camera }
                }
            case .results(let result):
                ResultsView(
                    song: flow.song, result: result, onReplay: { router.play(flow.song, flow.level) },
                    onMenu: router.showMenu)
            }
        }
        .task { await flow.run() }
        .onDisappear { flow.stop() }
    }

    @ViewBuilder private var camera: some View {
        if let face = flow.input as? ARFaceInput {
            CameraView(input: face)
        } else {
            Image(systemName: "hand.tap.fill")
                .font(.largeTitle)
                .foregroundStyle(Color.feltRed)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.ivory)
                .clipShape(Circle())
                .accessibilityHidden(true)
        }
    }

    private func switchToTouch() {
        router.prefersTouch = true
        router.play(flow.song, flow.level)
    }
}

struct NoCameraView: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    let offersSettings: Bool
    let onTouch: () -> Void
    let onExit: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            MascotEyes(closedLeft: 0.5, closedRight: 0.5, look: CGSize(width: 0, height: 0.8)).frame(height: 110)
            Text(title).font(.title(36))
            Text(detail).font(.copy)
            Spacer()
            Button("Play by touch", action: onTouch).buttonStyle(KeyButtonStyle())
            if offersSettings {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(KeyButtonStyle(kind: .red))
            }
            Button("Choose a song", action: onExit).buttonStyle(KeyButtonStyle(kind: .red))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ivory)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.feltRed.ignoresSafeArea())
    }
}
