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

    var containsCancelTimers: Bool {
        contains(.cancelTimers)
    }
}

@Suite("Disconnect & Sleep-Wake Resilience Tests")
struct ReconnectResilienceTests {
    private let controller1 = ControllerID(rawValue: "gc:controller-1")
    private let controller2 = ControllerID(rawValue: "gc:controller-2")
    private let hidID = ControllerID(hidVendorID: 0x045E, locationID: 0x00123456, fallbackName: "Xbox")

    @Test("Disconnecting mid-Guide hold flushes hold state with zero phantom triggers and re-arms on reconnect")
    func disconnectMidGuideHold() {
        var engine = TriggerEngine()

        // Press Guide with dual-source attribution (ioHID + gcController hint)
        _ = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.000
        )
        _ = engine.handle(
            .guideButtonChanged(controllerID: controller1, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 0.015
        )
        #expect(engine.nextDeadline == 0.500)
        #expect(engine.activeControllerID == controller1)

        // Controller disconnects mid-hold at t = 0.200
        let disconnectOutputs = engine.handle(.controllerDisconnected(controllerID: controller1), at: 0.200)
        #expect(disconnectOutputs.containsCancelTimers)
        #expect(disconnectOutputs.triggeredEvents.isEmpty)
        #expect(engine.nextDeadline == nil)
        #expect(engine.activeControllerID == nil)

        // Tick past 500ms must emit ZERO phantom triggers
        #expect(engine.tick(at: 0.600).isEmpty)

        // Fresh press after reconnect triggers cleanly
        let reconnectDown = engine.handle(
            .guideButtonChanged(controllerID: controller1, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 1.000
        )
        #expect(reconnectDown == [.scheduleTimer(deadline: 1.500)])

        let reconnectUp = engine.handle(
            .guideButtonChanged(controllerID: controller1, isPressed: false, source: .gcController, transportHint: .bluetoothLE),
            at: 1.120
        )
        #expect(reconnectUp.triggeredEvents.count == 1)
        #expect(reconnectUp.triggeredEvents.first?.kind == .guideShortPress)
        #expect(reconnectUp.triggeredEvents.first?.holdDurationMs == 120)
    }

    @Test("Disconnecting mid-chord hold flushes button and chord state with zero phantom triggers")
    func disconnectMidChordHold() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.000)
        #expect(engine.nextDeadline == 0.250)

        let disconnectOutputs = engine.handle(.controllerDisconnected(controllerID: controller1), at: 0.200)
        #expect(disconnectOutputs.containsCancelTimers)
        #expect(disconnectOutputs.triggeredEvents.isEmpty)
        #expect(engine.nextDeadline == nil)

        // Tick past 250ms must emit ZERO phantom triggers
        #expect(engine.tick(at: 0.600).isEmpty)

        // After reconnect, pressing only Menu must NOT combine with stale pre-disconnect View
        let menuOnly = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 1.000)
        #expect(menuOnly.isEmpty)
        #expect(engine.tick(at: 1.300).isEmpty)

        // Pressing View alongside Menu arms and fires cleanly
        let viewAdded = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 1.400)
        #expect(viewAdded == [.scheduleTimer(deadline: 1.650)])
        let fired = engine.tick(at: 1.650)
        #expect(fired.triggeredEvents.count == 1)
        #expect(fired.triggeredEvents.first?.kind == .fallbackChord(.viewMenu))
    }

    @Test("systemDidWake flushes all Guide holds, multi-controller chords, and deduplicator state")
    func systemDidWakeFlushesAllHeldStates() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        // Hold Guide on controller1 and View+Menu on controller2 simultaneously
        _ = engine.handle(
            .guideButtonChanged(controllerID: controller1, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.000
        )
        _ = engine.handle(.chordButtonChanged(controllerID: controller2, button: .view, isPressed: true), at: 0.050)
        _ = engine.handle(.chordButtonChanged(controllerID: controller2, button: .menu, isPressed: true), at: 0.050)
        #expect(engine.nextDeadline == 0.300)

        // System wakes from sleep at t = 0.200
        let wakeOutputs = engine.handle(.systemDidWake, at: 0.200)
        #expect(wakeOutputs == [.cancelTimers])
        #expect(engine.nextDeadline == nil)

        // Subsequent ticks emit ZERO phantom triggers
        #expect(engine.tick(at: 0.350).isEmpty)
        #expect(engine.tick(at: 0.600).isEmpty)

        // Deduplicator was also reset: a fresh press even 20ms after wake immediately arms and fires
        let postWakeDown = engine.handle(
            .guideButtonChanged(controllerID: controller2, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 0.220
        )
        #expect(postWakeDown == [.scheduleTimer(deadline: 0.720)])

        let postWakeUp = engine.handle(
            .guideButtonChanged(controllerID: controller2, isPressed: false, source: .gcController, transportHint: .bluetoothLE),
            at: 0.320
        )
        #expect(postWakeUp.triggeredEvents.count == 1)
        #expect(postWakeUp.triggeredEvents.first?.kind == .guideShortPress)
        #expect(postWakeUp.triggeredEvents.first?.controllerID == controller2)
        #expect(postWakeUp.triggeredEvents.first?.holdDurationMs == 100)
    }

    @Test("Disconnecting controller1 while controller2 holds a chord reschedules controller2 deadline")
    func disconnectReschedulesRemainingControllerDeadline() {
        var engine = TriggerEngine(fallbackChordPreset: .viewMenu)

        // Controller 1 arms at 0.000 (deadline 0.250), Controller 2 arms at 0.100 (deadline 0.350)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .view, isPressed: true), at: 0.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller1, button: .menu, isPressed: true), at: 0.000)
        _ = engine.handle(.chordButtonChanged(controllerID: controller2, button: .view, isPressed: true), at: 0.100)
        _ = engine.handle(.chordButtonChanged(controllerID: controller2, button: .menu, isPressed: true), at: 0.100)
        #expect(engine.nextDeadline == 0.250)

        // Controller 1 disconnects at 0.200 -> should reschedule to Controller 2's 0.350 deadline
        let disconnectOutputs = engine.handle(.controllerDisconnected(controllerID: controller1), at: 0.200)
        #expect(disconnectOutputs == [.scheduleTimer(deadline: 0.350)])
        #expect(engine.nextDeadline == 0.350)

        #expect(engine.tick(at: 0.250).isEmpty)
        let c2Fire = engine.tick(at: 0.350)
        #expect(c2Fire.triggeredEvents.count == 1)
        #expect(c2Fire.triggeredEvents.first?.controllerID == controller2)
    }
}
