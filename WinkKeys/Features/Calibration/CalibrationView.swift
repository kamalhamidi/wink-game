import SwiftUI

struct CalibrationView<Camera: View>: View {
    let model: CalibrationModel
    let onTouch: () -> Void
    let onExit: () -> Void
    @ViewBuilder let camera: Camera

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Button(action: onExit) {
                    Image(systemName: "xmark")
                        .font(.system(.headline, design: .rounded, weight: .heavy))
                        .frame(width: 44, height: 44)
                        .background(Color.deepRed, in: Circle())
                }
                .accessibilityLabel("Leave")
            }
            title
                .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
                .frame(minHeight: 90)
            camera
                .aspectRatio(1, contentMode: .fit)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.brass, lineWidth: 6))
                .frame(maxWidth: 300)
            if case .failed(let failure) = model.state {
                Text(failure.help)
                    .font(.system(.body, design: .rounded))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try again") { model.start() }.buttonStyle(BigButtonStyle())
                Button("Use touch instead", action: onTouch)
                    .buttonStyle(BigButtonStyle(fill: .deepRed, text: .ivory))
            } else {
                ProgressBar(value: model.progress).padding(.horizontal, 24)
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ivory)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.feltRed.ignoresSafeArea())
    }

    private var title: Text {
        switch model.state {
        case .running(.relax), .done: Text("Look at the screen")
        case .running(.left): Text("Close your LEFT eye")
        case .running(.right): Text("Now your RIGHT eye")
        case .failed(let failure): Text(failure.title)
        }
    }
}

private struct ProgressBar: View {
    let value: Double
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.deepRed)
                Capsule().fill(Color.brass).frame(width: max(14, proxy.size.width * value))
            }
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel("Calibration progress")
        .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
    }
}

private extension CalibrationFailure {
    var title: LocalizedStringKey {
        switch self {
        case .noFace: "I could not see your face"
        case .leftWeak: "I missed your left wink"
        case .rightWeak: "I missed your right wink"
        case .sameEye: "That was the same eye twice"
        }
    }

    var help: LocalizedStringKey {
        switch self {
        case .noFace: "Hold the phone at eye level, about 30 cm away, with light on your face."
        case .leftWeak: "Close your left eye all the way, keep the right one open, and hold it until the next step."
        case .rightWeak: "Close your right eye all the way, keep the left one open, and hold it until the end."
        case .sameEye: "Close your left eye first. When the text changes, open it and close your right eye."
        }
    }
}
