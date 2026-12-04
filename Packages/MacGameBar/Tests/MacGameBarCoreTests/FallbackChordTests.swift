import Foundation
import Testing
import MacGameBarCore

private extension Array where Element == TriggerEngineOutput {
    var triggeredEvents: [TriggerEvent] {
        compactMap { output in
            if case .trigger(let event) = output {
                return event
            }
            return nil
        }
    }

    var scheduledDeadlines: [TimeInterval] {
        compactMap { output in
            if case .scheduleTimer(let deadline) = output {
                return deadline
            }
            return nil
        }
    }

    var containsCancelTimers: Bool {
        contains(.cancelTimers)
    }
}

@Suite("Curated Fallback Chord Tests")
struct FallbackChordTests {
    private static let activePresets: [FallbackChordPreset] = [
        .lbRbViewMenu,
        .viewMenu,
        .lbRbView,
        .lbRbMenu,
        .menuL3
    ]

    private let controller1 = ControllerID(rawValue: "gc:controller-1")
    private let controller2 = ControllerID(rawValue: "gc:controller-2")
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("All 4 active curated presets require exact 250ms simultaneous hold and reject 249ms", arguments: activePresets)
    func activePreset250msBoundary(preset: FallbackChordPreset) throws {
        var engine = TriggerEngine(fallbackChordPreset: preset)
        let buttons = Array(preset.requiredButtons)

        // Press all buttons except the last at t = 1.000 — must not schedule yet.
        for button in buttons.dropLast() {
            let outputs = engine.handle(
                .chordButtonChanged(controllerID: controller1, button: button, isPressed: true),
                at: 1.000,
                wallDate: fixedDate
            )
            #expect(outputs.isEmpty)
            #expect(engine.nextDeadline == nil)
        }

        // Press the final required button at t = 1.100 — 250ms hold timer starts at 1.100 -> deadline 1.350.
        let finalButton = try #require(buttons.last)
        let armOutputs = engine.handle(
            .chordButtonChanged(controllerID: controller1, button: finalButton, isPressed: true),
            at: 1.100,
            wallDate: fixedDate.addingTimeInterval(0.100)
        )
        #expect(armOutputs.scheduledDeadlines.count == 1)
        let deadline = try #require(armOutputs.scheduledDeadlines.first)
        #expect(abs(deadline - 1.350) < 1e-6)

        // At 249ms (t = 1.349): must emit nothing.
        #expect(engine.tick(at: 1.349, wallDate: fixedDate.addingTimeInterval(0.349)).isEmpty)

        // At 250ms (t = 1.350): must emit exactly one fallbackChord trigger.
        let fireOutputs = engine.tick(
            at: 1.350,
            wallDate: fixedDate.addingTimeInterval(0.350),
            controllerNameResolver: { _ in "Xbox Wireless Controller" }
        )
        #expect(fireOutputs.triggeredEvents.count == 1)
        let event = try #require(fireOutputs.triggeredEvents.first)
        #expect(event.kind == .fallbackChord(preset))
        #expect(event.source == .gcController)
        #expect(event.controllerID == controller1)
        #expect(event.controllerName == "Xbox Wireless Controller")
        #expect(event.holdDurationMs == 250)
        #expect(engine.activeControllerID == controller1)
        #expect(engine.nextDeadline == nil)
    }

    @Test("Quick taps under 250ms cancel chord and emit zero triggers")
    func quickTapRejection() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        let armOutputs = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.000)
        #expect(armOutputs == [.scheduleTimer(deadline: 0.250)])

        // Release View at 249ms
        let cancelOutputs = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: false), at: 0.249)
        #expect(cancelOutputs.containsCancelTimers)
        #expect(cancelOutputs.triggeredEvents.isEmpty)
        #expect(engine.nextDeadline == nil)

        // Subsequent tick past 250ms emits nothing
        #expect(engine.tick(at: 0.300).isEmpty)
    }

    @Test("Chord fires once per hold and requires releasing at least one button before re-arming")
    func singleFireUntilReleaseThenRearm() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.000)

        let firstFire = engine.tick(at: 0.250)
        #expect(firstFire.triggeredEvents.count == 1)
        #expect(firstFire.triggeredEvents.first?.kind == .fallbackChord(.viewMenu))

        // Holding continuously through 1.000s must not re-fire
        #expect(engine.tick(at: 0.500).isEmpty)
        #expect(engine.tick(at: 1.000).isEmpty)

        // Releasing one button and pressing it again re-arms a fresh 250ms hold
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: false), at: 1.100)
        let rearm = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 1.200)
        #expect(rearm.scheduledDeadlines.count == 1)

        #expect(engine.tick(at: 1.449).isEmpty)
        let secondFire = engine.tick(at: 1.450)
        #expect(secondFire.triggeredEvents.count == 1)
        #expect(secondFire.triggeredEvents.first?.kind == .fallbackChord(.viewMenu))
        #expect(secondFire.triggeredEvents.first?.holdDurationMs == 250)
    }

    @Test("Disabled preset suppresses all chord triggers even during 1000ms hold")
    func disabledPresetNeverFires() {
        var engine = TriggerEngine(fallbackChordPreset: .disabled)

        for button in ChordButton.allCases {
            let outputs = engine.handle(
                .chordButtonChanged(controllerID: controller1, button: button, isPressed: true),
                at: 0.000
            )
            #expect(outputs.isEmpty)
        }

        #expect(engine.nextDeadline == nil)
        #expect(engine.tick(at: 0.250).isEmpty)
        #expect(engine.tick(at: 1.000).isEmpty)
    }

    @Test("Changing fallbackChordPreset mid-hold cancels pending chord arm cleanly")
    func changingPresetMidHoldResetsPendingArm() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        let arm = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.000)
        #expect(arm == [.scheduleTimer(deadline: 0.250)])

        let switchOutputs = engine.setFallbackChordPreset(.menuL3)
        #expect(switchOutputs.containsCancelTimers)
        #expect(engine.nextDeadline == nil)

        // Even after 250ms, old View+Menu hold must not fire
        #expect(engine.tick(at: 0.300).isEmpty)
        #expect(engine.tick(at: 0.600).isEmpty)
    }

    @Test("Cross-controller non-contamination: Controller 1 View + Controller 2 Menu never triggers chord")
    func crossControllerIsolation() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        let c1Outputs = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        let c2Outputs = engine.handle(.chordButtonChanged(controllerID: controller2, button: .menu, isPressed: true), at: 0.000)

        #expect(c1Outputs.isEmpty)
        #expect(c2Outputs.isEmpty)
        #expect(engine.nextDeadline == nil)
        #expect(engine.tick(at: 0.250).isEmpty)
        #expect(engine.tick(at: 0.500).isEmpty)
    }
}
