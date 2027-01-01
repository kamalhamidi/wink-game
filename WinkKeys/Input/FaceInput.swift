import Foundation
import os

@MainActor
protocol FaceInput: AnyObject {
    /// Each access starts a new stream and ends the previous one, so one screen listens at a time.
    var samples: AsyncStream<FaceSample> { get }
    func start() throws
    func stop()
}

/// Hands samples from any thread to the current listener.
final class SampleChannel: Sendable {
    private let listener = OSAllocatedUnfairLock<AsyncStream<FaceSample>.Continuation?>(initialState: nil)

    func makeStream() -> AsyncStream<FaceSample> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: FaceSample.self, bufferingPolicy: .bufferingNewest(120))
        let previous = listener.withLock { current in
            defer { current = continuation }
            return current
        }
        previous?.finish()
        return stream
    }

    func send(_ sample: FaceSample) {
        _ = listener.withLock { $0 }?.yield(sample)
    }
}
