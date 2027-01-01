import ARKit
import UIKit

enum FaceInputError: Error { case unsupported }

/// Reads winks from the TrueDepth camera. The app creates one of these, so only one ARSession exists.
@MainActor
final class ARFaceInput: FaceInput {
    static var isSupported: Bool { ARFaceTrackingConfiguration.isSupported }

    /// Shows the same session's camera image. Screens borrow this view instead of making their own.
    let cameraView: ARSCNView
    private let session = ARSession()
    private let reader = FrameReader()
    private let queue = DispatchQueue(label: "face-tracking", qos: .userInteractive)

    init() {
        cameraView = ARSCNView(frame: .zero)
        cameraView.session = session
        cameraView.isUserInteractionEnabled = false
        cameraView.automaticallyUpdatesLighting = false
        cameraView.preferredFramesPerSecond = 60
        session.delegateQueue = queue
        session.delegate = reader
    }

    var samples: AsyncStream<FaceSample> { reader.channel.makeStream() }

    func start() throws {
        guard Self.isSupported else { throw FaceInputError.unsupported }
        let configuration = ARFaceTrackingConfiguration()
        configuration.maximumNumberOfTrackedFaces = 1
        configuration.providesAudioData = false
        configuration.isLightEstimationEnabled = false
        if configuration.videoFormat.framesPerSecond != 60,
           let smooth = ARFaceTrackingConfiguration.supportedVideoFormats.first(where: { $0.framesPerSecond == 60 }) {
            configuration.videoFormat = smooth
        }
        session.run(configuration, options: [.resetTracking, .removeExistingAnchors])
        // Nobody touches the screen while winking, so keep it awake.
        UIApplication.shared.isIdleTimerDisabled = true
    }

    func stop() {
        session.pause()
        UIApplication.shared.isIdleTimerDisabled = false
    }
}

/// Runs on the tracking queue. Only finished samples leave it; frames are never kept.
private final class FrameReader: NSObject, ARSessionDelegate, Sendable {
    let channel = SampleChannel()

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let face = frame.anchors.lazy.compactMap { $0 as? ARFaceAnchor }.first
        func value(_ shape: ARFaceAnchor.BlendShapeLocation) -> Double {
            face?.blendShapes[shape]?.doubleValue ?? 0
        }
        channel.send(FaceSample(
            time: frame.timestamp,
            blinkLeft: value(.eyeBlinkLeft),
            blinkRight: value(.eyeBlinkRight),
            smile: (value(.mouthSmileLeft) + value(.mouthSmileRight)) / 2,
            isTracked: face?.isTracked ?? false))
    }
}
