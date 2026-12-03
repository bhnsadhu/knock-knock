import Testing
import KnockCore
@testable import KnockKnock

@MainActor
struct DetectionStateTests {
    @Test func overlappingActionsCannotLaunchCompetingApps() {
        var config = AppConfig()
        config.triggers[TriggerSlot.left2.rawValue] = TriggerAction(kind: .open, value: "/Applications/First.app")
        config.triggers[TriggerSlot.right2.rawValue] = TriggerAction(kind: .open, value: "/Applications/Second.app")
        var actions: [TriggerAction] = []
        var complete: ((String?) -> Void)?
        let model = AppModel(config: config, startServices: false, saveConfiguration: { _ in }, runAction: {
            actions.append($0)
            complete = $1
        })

        model.test(.left2)
        model.test(.left2)
        model.test(.right2)
        #expect(actions.count == 1)
        #expect(model.runningSlots == [.left2])

        complete?(nil)
        #expect(model.runningSlots.isEmpty)
        #expect(actions.count == 1) // Ignored actions are not queued to open later.
        model.test(.right2)
        #expect(actions.count == 2)
        #expect(model.runningSlots == [.right2])

        complete?("The app closed.")
        #expect(model.runningSlots.isEmpty)
        model.test(.right2)
        #expect(actions.count == 3)
    }

    private func tap(_ time: Double, side: Double = 1) -> Tap {
        Tap(time: time, magnitude: 0.2, accelFirst: Vec3(side, 0, 0), accelPeak: Vec3(side, 0, 0),
            gyroSum: Vec3(0, side, 0), gyroPeak: Vec3(0, side, 0))
    }

    private var healthy: SensorStatus {
        SensorStatus(level: 0, noise: 0, threshold: 0.05, accelRate: 1000, gyroRate: 1000, moving: false, sensorOK: true)
    }

    private func model() -> AppModel {
        var config = AppConfig()
        config.playSound = false
        config.sideModel = SideModel.train(left: Array(repeating: tap(0).features, count: 4),
                                           right: Array(repeating: tap(0, side: -1).features, count: 4))
        let model = AppModel(config: config, startServices: false, saveConfiguration: { _ in })
        model.connected = true
        model.status = healthy
        return model
    }

    private func addDouble(_ model: AppModel, start: Double = 10) {
        model.handleTap(tap(start))
        model.handleTap(tap(start + 0.3))
    }

    @Test func detectsHealthyDoubleKnock() {
        let model = model()
        addDouble(model)
        model.tick(now: 11)
        #expect(model.lastSlot == .left2)
    }

    @Test func outdatedServiceCannotClaimToBeListeningOrFireActions() {
        let model = model()
        model.handle(DaemonMessage(kind: .hello, message: "knockd 1.0"))
        addDouble(model)
        model.tick(now: 11)
        #expect(model.serviceNeedsUpdate)
        #expect(model.health == .error)
        #expect(model.statusText.contains("outdated"))
        #expect(model.lastSlot == nil)

        model.handle(DaemonMessage(kind: .hello, detectorRevision: TapDetector.revision))
        #expect(!model.serviceNeedsUpdate)
        addDouble(model, start: 12)
        model.tick(now: 13)
        #expect(model.lastSlot == .left2)
    }

    @Test func commandPickerDiscardsKnocksAndResumesAfterClosing() {
        let model = model()
        addDouble(model)
        model.isPopoverOpen = true
        model.isEditingAppCommand = true
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
        #expect(model.statusText == "Paused while choosing a command")
        addDouble(model, start: 12)
        model.isPopoverOpen = false
        model.tick(now: 13)
        #expect(model.lastSlot == nil)

        addDouble(model, start: 14)
        model.tick(now: 15)
        #expect(model.lastSlot == .left2)
        #expect(model.config.enabled) // Temporary suppression never changes the saved setting.
    }

    @Test func leavingCommandEditorResumesWithoutReplayingOldKnocks() {
        let model = model()
        model.isPopoverOpen = true
        model.isEditingAppCommand = true
        addDouble(model)
        model.isEditingAppCommand = false
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
        addDouble(model, start: 12)
        model.tick(now: 13)
        #expect(model.lastSlot == .left2)
    }

    @Test func pauseDiscardsPendingPatternEvenAfterResume() {
        let model = model()
        addDouble(model)
        model.config.enabled = false
        model.config.enabled = true
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
        addDouble(model, start: 12)
        model.tick(now: 13)
        #expect(model.lastSlot == .left2)
    }

    @Test func disconnectDiscardsPendingPattern() {
        let model = model()
        addDouble(model)
        model.connected = false
        model.connected = true
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
    }

    @Test func movementDiscardsPendingPattern() {
        let model = model()
        addDouble(model)
        var status = healthy
        status.moving = true
        model.status = status
        model.status = healthy
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
    }

    @Test func lateKeyboardEventCancelsVibrationPattern() {
        let model = model()
        addDouble(model)
        model.noteInput(at: 10.35)
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
    }

    @Test func suppressedTapCannotBridgeTwoUnrelatedKnocks() {
        let model = model()
        model.handleTap(tap(10))
        model.noteInput(at: 10.2)
        model.handleTap(tap(10.3))
        model.handleTap(tap(10.59))
        model.tick(now: 11.3)
        #expect(model.lastSlot == nil)
    }

    @Test func uncalibratedKnocksCannotDefaultToLeftAction() {
        let model = model()
        model.config.sideModel = nil
        addDouble(model)
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
        #expect(model.log.last?.text.contains("Set up") == true)
    }

    @Test func calibrationDiscardsPendingActions() {
        let model = model()
        addDouble(model)
        model.startCalibration()
        model.cancelCalibration()
        model.tick(now: 11)
        #expect(model.lastSlot == nil)
    }
}
