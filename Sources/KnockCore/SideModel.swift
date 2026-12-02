import Foundation

/// Left/right classifier trained from calibration knocks.
///
/// Diagonal linear discriminant: each feature is modelled as a Gaussian with a
/// per-side mean and a shared variance, so `score` is the log-likelihood ratio
/// of left over right. Scores from several knocks in one pattern simply add up.
public struct SideModel: Codable, Equatable, Sendable {
    public var meanLeft: [Double]
    public var meanRight: [Double]
    public var variance: [Double]
    /// Leave-one-out accuracy on the calibration knocks, 0...1.
    public var accuracy: Double
    public var samples: Int

    static let regularization = 0.02

    /// Positive means left, negative means right.
    public func score(_ f: [Double]) -> Double {
        var s = 0.0
        for i in 0..<min(f.count, meanLeft.count) {
            let d = meanLeft[i] - meanRight[i]
            let mid = (meanLeft[i] + meanRight[i]) / 2
            s += d / variance[i] * (f[i] - mid)
        }
        return s
    }

    public func classify(_ taps: [Tap]) -> (side: Side, confidence: Double) {
        guard !taps.isEmpty else { return (.unknown, 0) }
        let s = taps.reduce(0.0) { $0 + score($1.features) }
        let p = 1 / (1 + exp(-s))
        return (s >= 0 ? .left : .right, max(p, 1 - p))
    }

    public static func train(left: [[Double]], right: [[Double]]) -> SideModel? {
        guard var model = fit(left: left, right: right) else { return nil }
        var correct = 0
        for i in left.indices {
            var rest = left
            let x = rest.remove(at: i)
            if let m = fit(left: rest, right: right), m.score(x) > 0 { correct += 1 }
        }
        for i in right.indices {
            var rest = right
            let x = rest.remove(at: i)
            if let m = fit(left: left, right: rest), m.score(x) < 0 { correct += 1 }
        }
        model.accuracy = Double(correct) / Double(left.count + right.count)
        return model
    }

    static func fit(left: [[Double]], right: [[Double]]) -> SideModel? {
        guard !left.isEmpty, !right.isEmpty, left.count + right.count > 2 else { return nil }
        let dims = left[0].count
        guard dims > 0, (left + right).allSatisfy({ $0.count == dims }) else { return nil }

        func mean(_ rows: [[Double]]) -> [Double] {
            (0..<dims).map { d in rows.reduce(0.0) { $0 + $1[d] } / Double(rows.count) }
        }
        let ml = mean(left)
        let mr = mean(right)
        let dof = Double(left.count + right.count - 2)
        let variance = (0..<dims).map { d -> Double in
            let ss = left.reduce(0.0) { $0 + pow($1[d] - ml[d], 2) }
                + right.reduce(0.0) { $0 + pow($1[d] - mr[d], 2) }
            return ss / dof + regularization
        }
        return SideModel(meanLeft: ml, meanRight: mr, variance: variance, accuracy: 0,
                         samples: left.count + right.count)
    }
}
