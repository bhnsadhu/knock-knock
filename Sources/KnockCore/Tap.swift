import Foundation

public enum Side: String, Codable, Sendable {
    case left, right, unknown
}

/// One detected knock, with the motion signature used to tell left from right.
public struct Tap: Codable, Equatable, Sendable {
    /// Unix time (seconds) when the knock started.
    public var time: Double
    /// Peak high-passed acceleration, in g.
    public var magnitude: Double
    /// High-passed acceleration at the first sample over the threshold.
    public var accelFirst: Vec3
    /// High-passed acceleration at the peak.
    public var accelPeak: Vec3
    /// Sum of high-passed rotation rate over the knock window.
    public var gyroSum: Vec3
    /// High-passed rotation rate at its peak.
    public var gyroPeak: Vec3

    public init(time: Double, magnitude: Double, accelFirst: Vec3, accelPeak: Vec3, gyroSum: Vec3, gyroPeak: Vec3) {
        self.time = time
        self.magnitude = magnitude
        self.accelFirst = accelFirst
        self.accelPeak = accelPeak
        self.gyroSum = gyroSum
        self.gyroPeak = gyroPeak
    }

    /// Strength-independent direction features (12 values) for the side classifier.
    public var features: [Double] {
        accelFirst.unit.array + gyroSum.unit.array + accelPeak.unit.array + gyroPeak.unit.array
    }
}

/// A burst of knocks close together in time.
public struct KnockPattern: Equatable, Sendable {
    public var taps: [Tap]
    public var count: Int { taps.count }

    public init(taps: [Tap]) {
        self.taps = taps
    }
}
