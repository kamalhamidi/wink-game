import SwiftUI

/// The practice, on the same screen as the real game but without score or lives.
struct TutorialView<Camera: View>: View {
    let model: TutorialModel
    let input: any FaceInput
    let onSkip: () -> Void
    let onExit: () -> Void
    @ViewBuilder let camera: Camera

    var body: some View {
        PlayScreen(driver: model, touch: input as? TouchFaceInput) {
            PlayHeader(progress: model.progress) {
                Button(action: onSkip) {
                    Text("Skip")
                        .font(.action)
                        .foregroundStyle(Color.ivory)
                        .padding(.horizontal, 18)
                        .frame(minHeight: 44)
                        .background(Color.deepRed, in: Capsule())
                }
                .accessibilityLabel("Skip the practice")
                .accessibilityIdentifier("skip")
            } camera: {
                camera
            } trailing: {
                CloseButton(label: "Leave the song", action: onExit).accessibilityIdentifier("exit")
            }
        } message: {
            line.font(.title(26)).popping(model.messageCount).accessibilityIdentifier("message")
        } overlay: {
            EmptyView()
        }
    }

    private var line: Text {
        switch model.message {
        case .findingFace: model.needsFace ? Text("Looking for your face") : Text(verbatim: " ")
        case .wait: Text("Wait until it fills the slot")
        case .act(.left): (model.needsFace ? Text("Wink your LEFT eye") : Text("Tap the LEFT side"))
            .foregroundStyle(Color.brass)
        case .act(.right): (model.needsFace ? Text("Wink your RIGHT eye") : Text("Tap the RIGHT side"))
            .foregroundStyle(Color.brass)
        case .tooEarly: Text("Too early, wait for the slot")
        case .wrongSide: model.needsFace ? Text("Try the other eye") : Text("Try the other side")
        case .hit: Text("That's it!")
        case .done: Text("Now play the whole song").foregroundStyle(Color.brass)
        }
    }
}
