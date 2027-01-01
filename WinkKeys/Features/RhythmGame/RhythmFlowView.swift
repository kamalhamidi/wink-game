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
            case .playing(let model):
                if let input = flow.input {
                    RhythmGameView(model: model, input: input, onExit: router.showMenu) { camera.clipShape(Circle()) }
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
            MascotEyes(closedLeft: 0.4, closedRight: 0.4).frame(height: 90)
            Text(title).font(.system(.largeTitle, design: .rounded, weight: .heavy))
            Text(detail).font(.system(.body, design: .rounded))
            Spacer()
            Button("Play by touch", action: onTouch).buttonStyle(BigButtonStyle())
            if offersSettings {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(BigButtonStyle(fill: .deepRed, text: .ivory))
            }
            Button("Choose a song", action: onExit).buttonStyle(BigButtonStyle(fill: .deepRed, text: .ivory))
        }
        .multilineTextAlignment(.center)
        .foregroundStyle(Color.ivory)
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.feltRed.ignoresSafeArea())
    }
}
