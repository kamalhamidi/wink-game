import SwiftUI
import UIKit

/// The touch surface for touch mode. It uses raw screen positions, so it never flips in Arabic.
struct TouchPad: UIViewRepresentable {
    let input: TouchFaceInput

    func makeUIView(context: Context) -> PadView {
        let view = PadView()
        view.input = input
        return view
    }

    func updateUIView(_ view: PadView, context: Context) { view.input = input }

    final class PadView: UIView {
        weak var input: TouchFaceInput?
        private var sides: [ObjectIdentifier: Side] = [:]

        override init(frame: CGRect) {
            super.init(frame: frame)
            isMultipleTouchEnabled = true
            isAccessibilityElement = true
            accessibilityTraits = .allowsDirectInteraction
            accessibilityIdentifier = "touchPad"
            accessibilityLabel = String(localized: "Tap the left or right half to play")
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Created in code only") }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            for touch in touches {
                let side: Side = touch.location(in: self).x < bounds.midX ? .left : .right
                sides[ObjectIdentifier(touch)] = side
                input?.press(side, at: touch.timestamp)
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { release(touches) }
        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { release(touches) }

        private func release(_ touches: Set<UITouch>) {
            for touch in touches {
                if let side = sides.removeValue(forKey: ObjectIdentifier(touch)) { input?.release(side) }
            }
        }
    }
}
