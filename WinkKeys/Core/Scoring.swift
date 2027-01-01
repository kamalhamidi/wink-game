import Foundation

enum Judgement: Equatable, Sendable { case perfect, good }

enum Scoring {
    static let rhythmLives = 5
    static let perfectShare = 0.45

    static let defaultDelay: TimeInterval = 0.060
    static let delayRange: ClosedRange<TimeInterval> = 0...0.350
    static let hitsNeededToAdjust = 8
    static let errorTolerance: TimeInterval = 0.025

    static func judge(error: TimeInterval, window: TimeInterval) -> Judgement {
        abs(error) <= window * perfectShare ? .perfect : .good
    }

    /// `streak` includes the hit being scored.
    static func points(_ judgement: Judgement, streak: Int) -> Int {
        (judgement == .perfect ? 100 : 60) + min(50, streak * 2)
    }

    /// 1 for finishing, 2 for at least 85% of tiles hit, 3 for at least 95%.
    static func stars(finished: Bool, hits: Int, total: Int) -> Int {
        guard finished, total > 0 else { return 0 }
        if hits * 100 >= total * 95 { return 3 }
        return hits * 100 >= total * 85 ? 2 : 1
    }

    /// The new delay correction after a round, or nil when nothing needs to change.
    static func adjustedDelay(current: TimeInterval, errors: [TimeInterval]) -> TimeInterval? {
        guard errors.count >= hitsNeededToAdjust else { return nil }
        let median = errors.median
        guard abs(median) > errorTolerance else { return nil }
        let adjusted = min(delayRange.upperBound, max(delayRange.lowerBound, current + median))
        return adjusted == current ? nil : adjusted
    }
}

extension Array where Element == Double {
    /// The middle value, or the mean of the two middle values. 0 when empty.
    var median: Double {
        guard !isEmpty else { return 0 }
        let sorted = sorted()
        let middle = count / 2
        return count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }

    /// Nearest-rank percentile. The array must already be sorted and not empty.
    func percentile(_ share: Double) -> Double {
        self[Int((Double(count - 1) * share).rounded())]
    }
}
