import Foundation
import Testing
@testable import KnockCore

struct DetectorRingingTests {
    /// A decaying vibration lasts beyond the detector's refractory period.
    private func detect(knocks: [Double], frequency: Double, decay: Double = 0.13) -> [Tap] {
        let detector = TapDetector()
        detector.settings.threshold = 0.03
        var result: [Tap] = []
        for i in 0..<2400 {
            let time = Double(i) / 800
            var vibration = 0.0
            for knock in knocks where time >= knock {
                let elapsed = time - knock
                vibration += 0.6 * exp(-elapsed / decay) * cos(2 * .pi * frequency * elapsed)
            }
            detector.addGyro(.zero, at: time)
            if let tap = detector.addAccel(Vec3(vibration, 0, -1), at: time) {
                result.append(tap)
            }
        }
        return result
    }

    @Test(arguments: [20.0, 40.0, 80.0])
    func oneImpactWithSustainedRingingCountsOnce(_ frequency: Double) {
        #expect(detect(knocks: [1], frequency: frequency).count == 1)
    }

    @Test(arguments: [20.0, 40.0, 80.0])
    func renewedImpactsDuringRingingStillCount(_ frequency: Double) {
        #expect(detect(knocks: [1, 1.3], frequency: frequency).count == 2)
        #expect(detect(knocks: [1, 1.3, 1.6], frequency: frequency).count == 3)
    }

    @Test func freshImpactAfterRefractoryStillCounts() {
        #expect(detect(knocks: [1, 1.13], frequency: 40, decay: 0.002).count == 2)
    }
}
