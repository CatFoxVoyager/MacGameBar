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
}

@Suite("Multi-Controller Active Routing Tests")
struct MultiControllerTrackerTests {
    private let controller1 = ControllerID(rawValue: "gc:player-1")
    private let controller2 = ControllerID(rawValue: "gc:player-2")
    private let hidOnlyID = ControllerID(hidVendorID: 0x045E, locationID: 0x00ABCDEF, fallbackName: "Xbox")

    @Test("Any connected controller can trigger Guide or chord and becomes activeControllerID with no Player 1 lock")
    func activeControllerHandoffAcrossGuideAndChord() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)
        #expect(engine.activeControllerID == nil)

        // Controller 1 triggers Guide
        _ = engine.handle(
            .guideButtonChanged(controllerID: controller1, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 0.000
        )
        #expect(engine.activeControllerID == controller1)
        let c1Guide = engine.handle(
            .guideButtonChanged(controllerID: controller1, isPressed: false, source: .gcController, transportHint: .bluetoothLE),
            at: 0.100
        )
        #expect(c1Guide.triggeredEvents.first?.controllerID == controller1)

        // Controller 2 triggers Guide — seamless handoff (no Player 1 lock)
        _ = engine.handle(
            .guideButtonChanged(controllerID: controller2, isPressed: true, source: .gcController, transportHint: .usb),
            at: 1.000
        )
        #expect(engine.activeControllerID == controller2)
        let c2Guide = engine.handle(
            .guideButtonChanged(controllerID: controller2, isPressed: false, source: .gcController, transportHint: .usb),
            at: 1.150
        )
        #expect(c2Guide.triggeredEvents.first?.controllerID == controller2)

        // Controller 1 reclaims via fallback chord
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 2.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 2.000)
        let c1Chord = engine.tick(at: 2.250)
        #expect(c1Chord.triggeredEvents.count == 1)
        #expect(c1Chord.triggeredEvents.first?.controllerID == controller1)
        #expect(engine.activeControllerID == controller1)

        // Controller 2 reclaims via fallback chord
        _ = engine.handle(.chordButtonChanged(controllerID: controller2, button: .view, isPressed: true), at: 3.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller2, button: .menu, isPressed: true), at: 3.000)
        let c2Chord = engine.tick(at: 3.250)
        #expect(c2Chord.triggeredEvents.count == 1)
        #expect(c2Chord.triggeredEvents.first?.controllerID == controller2)
        #expect(engine.activeControllerID == controller2)
    }

    @Test("Disconnecting an inactive controller preserves activeControllerID and other controller's pending chord")
    func inactiveControllerDisconnectDoesNotDisruptActiveController() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        // Controller 1 becomes active and starts holding View+Menu
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.000)
        let fire1 = engine.tick(at: 0.250)
        #expect(fire1.triggeredEvents.count == 1)
        #expect(engine.activeControllerID == controller1)

        // Re-arm chord on Controller 1
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: false), at: 0.300)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.400)
        #expect(engine.nextDeadline == 0.650)

        // Controller 2 disconnects — Controller 1's active status and deadline must remain intact
        let disconnectOutputs = engine.handle(.controllerDisconnected(controllerID: controller2), at: 0.500)
        #expect(disconnectOutputs.isEmpty)
        #expect(engine.activeControllerID == controller1)
        #expect(engine.nextDeadline == 0.650)

        let fire2 = engine.tick(at: 0.650)
        #expect(fire2.triggeredEvents.count == 1)
        #expect(fire2.triggeredEvents.first?.controllerID == controller1)
    }

    @Test("Unmatched IOHID-only trigger preserves clean attribution and hands off cleanly to GCController")
    func ioHIDAttributionWithoutMatchingGCController() {
        var engine = TriggerEngine()

        _ = engine.handle(
            .guideButtonChanged(controllerID: hidOnlyID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.000
        )
        let hidRelease = engine.handle(
            .guideButtonChanged(controllerID: hidOnlyID, isPressed: false, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.120
        )

        #expect(engine.activeControllerID == hidOnlyID)
        #expect(hidRelease.triggeredEvents.count == 1)
        #expect(hidRelease.triggeredEvents.first?.controllerID == hidOnlyID)
        #expect(hidRelease.triggeredEvents.first?.source == .ioHID)

        // Subsequent GCController trigger takes over cleanly
        _ = engine.handle(
            .guideButtonChanged(controllerID: controller2, isPressed: true, source: .gcController, transportHint: .usb),
            at: 1.000
        )
        #expect(engine.activeControllerID == controller2)
    }
}
