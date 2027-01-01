import SwiftUI

struct CalibrationView<Camera: View>: View {
    let model: CalibrationModel
    let onTouch: () -> Void
    let onExit: () -> Void
    @ViewBuilder let camera: Camera

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Spacer()
                CloseButton(label: "Leave", action: onExit)
            }
            title
                .font(.title(38))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .frame(height: 96)
                .accessibilityAddTraits(.isHeader)
            camera
                .aspectRatio(1, contentMode: .fit)
                .clipShape(Circle())
                .padding(7)
                .background(Color.brass, in: Circle())
                .frame(maxWidth: 300)
            if case .failed(let failure) = model.state {
                Text(failure.help)
                    .font(.copy)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Button("Try again") { model.start() }.buttonStyle(KeyButtonStyle())
                Button("Use touch instead", action: onTouch).buttonStyle(KeyButtonStyle(kind: .red))
            } else {
                StepBar(progress: model.progress).padding(.horizontal, 12)
                Spacer(minLength: 0)
                // The mascot shows which eye to close.
                MascotEyes(closedLeft: model.state == .running(.left) ? 1 : 0,
                           closedRight: model.state == .running(.right) ? 1 : 0,
                           look: CGSize(width: 0, height: -0.6))
                    .frame(maxHeight: 110)
                    .animation(.snappy(duration: 0.2), value: model.state)
                Spacer(minLength: 0)
            }
        }
        .foregroundStyle(Color.ivory)
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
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

/// The progress bar, in three parts because there are three steps.
private struct StepBar: View {
    let progress: Double

    var body: some View {
        let total = CalibrationModel.Step.allCases.map(\.duration).reduce(0, +)
        GeometryReader { proxy in
            HStack(spacing: 6) {
                ForEach(CalibrationModel.Step.allCases, id: \.self) { step in
                    let start = CalibrationModel.Step.allCases.prefix(step.rawValue).map(\.duration).reduce(0, +)
                    let filled = min(1, max(0, (progress * total - start) / step.duration))
                    let width = (proxy.size.width - 12) * step.duration / total
                    Capsule().fill(Color.deepRed)
                        .overlay(alignment: .leading) { Rectangle().fill(Color.brass).frame(width: width * filled) }
                        .clipShape(Capsule())
                        .frame(width: width)
                }
            }
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel("Calibration progress")
        .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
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
