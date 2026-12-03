import Testing
@testable import KnockCore

struct SideModelValidationTests {
    @Test func malformedModelFailsClosed() {
        let model = SideModel(meanLeft: [1, 2], meanRight: [1], variance: [], accuracy: 1, samples: 16)
        #expect(!model.isValid)
        #expect(model.score([1, 2]) == 0)
        #expect(model.activeFeatures.isEmpty)
    }

    @Test func invalidTrainingDataIsRejected() {
        #expect(SideModel.train(left: [[Double.nan], [1]], right: [[-1], [-1]]) == nil)
        #expect(SideModel.train(left: [[1, 2], [1]], right: [[-1], [-1]]) == nil)
    }
}
