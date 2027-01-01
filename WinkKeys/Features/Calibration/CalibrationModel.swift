import Foundation
import Observation

/// Walks the player through the three calibration steps. Timed by the samples themselves.
@MainActor
@Observable
final class CalibrationModel {
    enum Step: Int, CaseIterable {
        case relax, left, right

        var wait: TimeInterval {
            switch self {
            case .relax: 0.7
            case .left: 0.9
            case .right: 1.1
            }
        }
        static let recording: TimeInterval = 1.5
        var duration: TimeInterval { wait + Self.recording }
    }

    enum State: Equatable { case running(Step), failed(CalibrationFailure), done }

    /// How long to look for a face before giving up.
    private static let patience: TimeInterval = 4
    /// A longer silence, such as a phone call, starts the steps again.
    private static let longestGap: TimeInterval = 1

    private(set) var state = State.running(.relax)
    private(set) var progress = 0.0

    @ObservationIgnored private var recorded: [Step: [FaceSample]] = [:]
    @ObservationIgnored private var waitingSince: TimeInterval?
    @ObservationIgnored private var stepStart: TimeInterval?
    @ObservationIgnored private var lastTime: TimeInterval?
    @ObservationIgnored private var silenceCheck: Task<Void, Never>?
    private let onStep: () -> Void
    private let onDone: (Calibration) -> Void

    init(onStep: @escaping () -> Void, onDone: @escaping (Calibration) -> Void) {
        self.onStep = onStep
        self.onDone = onDone
    }

    func start() {
        restartSteps()
        // Covers a camera that never sends anything.
        silenceCheck?.cancel()
        silenceCheck = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Self.patience + 1))
            guard !Task.isCancelled, let self, self.lastTime == nil else { return }
            self.state = .failed(.noFace)
        }
    }

    func stop() { silenceCheck?.cancel() }

    func receive(_ sample: FaceSample) {
        guard case .running(let step) = state else { return }
        if let lastTime, sample.time - lastTime > Self.longestGap { restartSteps() }
        lastTime = sample.time

        guard let stepStart else {
            let since = waitingSince ?? sample.time
            waitingSince = since
            if sample.isTracked {
                stepStart = sample.time
                onStep()
            } else if sample.time - since >= Self.patience {
                state = .failed(.noFace)
            }
            return
        }

        let elapsed = sample.time - stepStart
        progress = (Step.allCases.prefix(step.rawValue).map(\.duration).reduce(0, +) + min(elapsed, step.duration))
            / Step.allCases.map(\.duration).reduce(0, +)
        if elapsed >= step.duration {
            finish(step, at: sample.time)
        } else if elapsed >= step.wait {
            recorded[step, default: []].append(sample)
        }
    }

    private func restartSteps() {
        state = .running(.relax)
        progress = 0
        recorded = [:]
        waitingSince = nil
        stepStart = nil
        lastTime = nil
    }

    private func finish(_ step: Step, at time: TimeInterval) {
        if let next = Step(rawValue: step.rawValue + 1) {
            state = .running(next)
            stepStart = time
            onStep()
            return
        }
        do throws(CalibrationFailure) {
            let calibration = try Calibration.make(
                relaxed: recorded[.relax] ?? [], leftWink: recorded[.left] ?? [], rightWink: recorded[.right] ?? [])
            state = .done
            onStep()
            onDone(calibration)
        } catch {
            state = .failed(error)
        }
    }
}
