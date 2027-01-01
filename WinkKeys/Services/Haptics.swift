import UIKit

@MainActor
final class Haptics {
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    func prepare() { light.prepare(); heavy.prepare() }
    func hit() { light.impactOccurred(); light.prepare() }
    func mistake() { heavy.impactOccurred(); heavy.prepare() }
}
