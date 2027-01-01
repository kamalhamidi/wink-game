import ARKit
import SwiftUI

/// Shows the shared camera image. ARSCNView draws the front camera like a mirror.
struct CameraView: UIViewRepresentable {
    let input: ARFaceInput

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.clipsToBounds = true
        container.backgroundColor = Palette.ui(.deepRed)
        container.isAccessibilityElement = false
        let camera = input.cameraView
        camera.frame = container.bounds
        camera.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        container.addSubview(camera)        // moves it here from the previous screen
        return container
    }

    func updateUIView(_ view: UIView, context: Context) {}
}
