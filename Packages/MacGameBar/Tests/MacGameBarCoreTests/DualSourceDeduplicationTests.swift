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

@Suite("Dual-Source Guide Deduplication Tests")
struct DualSourceDeduplicationTests {
    private let hidID = ControllerID(hidVendorID: 0x045E, locationID: 0x00123456, fallbackName: "Xbox")
    private let gcID = ControllerID(rawValue: "gc:xbox-primary")
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("ioHID then gcController Guide press within 15ms coalesces and prefers gcController ID")
    func ioHIDThenGCControllerCoalescesWithin15ms() throws {
        var engine = TriggerEngine()

        let hidDown = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 1.000,
            wallDate: fixedDate
        )
        #expect(hidDown == [.scheduleTimer(deadline: 1.500)])
        #expect(engine.activeControllerID == hidID)

        let gcDown = engine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 1.015,
            wallDate: fixedDate.addingTimeInterval(0.015)
        )
        #expect(gcDown.isEmpty)
        #expect(engine.activeControllerID == gcID)

        let hidUp = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: false, source: .ioHID, transportHint: .bluetoothLE),
            at: 1.120,
            wallDate: fixedDate.addingTimeInterval(0.120),
            controllerNameResolver: { id in id == gcID ? "Xbox Wireless Controller" : id.rawValue }
        )
        #expect(hidUp.triggeredEvents.count == 1)
        let event = try #require(hidUp.triggeredEvents.first)
        #expect(event.kind == .guideShortPress)
        #expect(event.source == .ioHID)
        #expect(event.controllerID == gcID)
        #expect(event.controllerName == "Xbox Wireless Controller")
        #expect(event.holdDurationMs == 120)

        let gcUp = engine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: false, source: .gcController, transportHint: .bluetoothLE),
            at: 1.135,
            wallDate: fixedDate.addingTimeInterval(0.135)
        )
        #expect(gcUp.triggeredEvents.isEmpty)
    }

    @Test("gcController then ioHID Guide press within 20ms preserves gcController attribution")
    func gcControllerThenIOHIDCoalesces() {
        var engine = TriggerEngine()

        let gcDown = engine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: true, source: .gcController, transportHint: .usb),
            at: 2.000,
            wallDate: fixedDate
        )
        #expect(gcDown == [.scheduleTimer(deadline: 2.500)])

        let hidDown = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: true, source: .ioHID, transportHint: .usb),
            at: 2.020,
            wallDate: fixedDate.addingTimeInterval(0.020)
        )
        #expect(hidDown.isEmpty)
        #expect(engine.activeControllerID == gcID)

        let gcUp = engine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: false, source: .gcController, transportHint: .usb),
            at: 2.100,
            wallDate: fixedDate.addingTimeInterval(0.100)
        )
        #expect(gcUp.triggeredEvents.count == 1)
        #expect(gcUp.triggeredEvents.first?.source == .gcController)
        #expect(gcUp.triggeredEvents.first?.controllerID == gcID)

        let hidUp = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: false, source: .ioHID, transportHint: .usb),
            at: 2.115,
            wallDate: fixedDate.addingTimeInterval(0.115)
        )
        #expect(hidUp.triggeredEvents.isEmpty)
    }

    @Test("Exact 49ms and 50ms boundaries coalesce while 51ms after release starts a fresh logical press")
    func exact49ms50msBoundaryVs51msFreshPress() {
        // Exact 49ms while held
        var dedup49 = GuideDeduplicator(deduplicationWindow: 0.050)
        #expect(
            dedup49.ingest(controllerID: hidID, isPressed: true, source: .ioHID, at: 1.000)
                == .pressed(source: .ioHID, controllerID: hidID)
        )
        #expect(
            dedup49.ingest(controllerID: gcID, isPressed: true, source: .gcController, at: 1.049)
                == .controllerIDHint(gcID)
        )
        #expect(
            dedup49.ingest(controllerID: hidID, isPressed: false, source: .ioHID, at: 1.100)
                == .released
        )
        #expect(
            dedup49.ingest(controllerID: gcID, isPressed: false, source: .gcController, at: 1.149)
                == .ignored
        )

        // Exact 50ms while held
        var heldDedup = GuideDeduplicator(deduplicationWindow: 0.050)
        #expect(
            heldDedup.ingest(controllerID: hidID, isPressed: true, source: .ioHID, at: 1.000)
                == .pressed(source: .ioHID, controllerID: hidID)
        )
        #expect(
            heldDedup.ingest(controllerID: gcID, isPressed: true, source: .gcController, at: 1.050)
                == .controllerIDHint(gcID)
        )
        #expect(
            heldDedup.ingest(controllerID: hidID, isPressed: false, source: .ioHID, at: 1.100)
                == .released
        )
        #expect(
            heldDedup.ingest(controllerID: gcID, isPressed: false, source: .gcController, at: 1.150)
                == .ignored
        )

        // Exact 50ms delayed sibling down after fast release is still coalesced, while 51ms starts fresh
        var postReleaseDedup = GuideDeduplicator(deduplicationWindow: 0.050)
        #expect(
            postReleaseDedup.ingest(controllerID: hidID, isPressed: true, source: .ioHID, at: 1.000)
                == .pressed(source: .ioHID, controllerID: hidID)
        )
        #expect(
            postReleaseDedup.ingest(controllerID: hidID, isPressed: false, source: .ioHID, at: 1.020)
                == .released
        )
        #expect(
            postReleaseDedup.ingest(controllerID: gcID, isPressed: true, source: .gcController, at: 1.050)
                == .ignored
        )
        #expect(
            postReleaseDedup.ingest(controllerID: gcID, isPressed: false, source: .gcController, at: 1.050)
                == .ignored
        )

        // At 1.051 (51ms after 1.000), a new press starts a fresh logical press
        var freshPressEngine = TriggerEngine()
        _ = freshPressEngine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 1.000
        )
        let firstRelease = freshPressEngine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: false, source: .ioHID, transportHint: .bluetoothLE),
            at: 1.020
        )
        #expect(firstRelease.triggeredEvents.count == 1)

        let secondDown = freshPressEngine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 1.051
        )
        #expect(secondDown == [.scheduleTimer(deadline: 1.551)])

        let secondRelease = freshPressEngine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: false, source: .gcController, transportHint: .bluetoothLE),
            at: 1.151
        )
        #expect(secondRelease.triggeredEvents.count == 1)
        #expect(secondRelease.triggeredEvents.first?.kind == .guideShortPress)
        #expect(secondRelease.triggeredEvents.first?.source == .gcController)
        #expect(secondRelease.triggeredEvents.first?.holdDurationMs == 100)
    }

    @Test("IOHIDManager alone fires short and long press when GCController is swallowed by OS or Steam")
    func ioHIDOnlyFallback() {
        var engine = TriggerEngine()

        // Short press via ioHID only
        _ = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.000
        )
        let shortUp = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: false, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.150
        )
        #expect(shortUp.triggeredEvents.count == 1)
        #expect(shortUp.triggeredEvents.first?.kind == .guideShortPress)
        #expect(shortUp.triggeredEvents.first?.source == .ioHID)

        // Long press via ioHID only
        _ = engine.handle(
            .guideButtonChanged(controllerID: hidID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 1.000
        )
        let longTick = engine.tick(at: 1.500)
        #expect(longTick.triggeredEvents.count == 1)
        #expect(longTick.triggeredEvents.first?.kind == .guideLongPress)
        #expect(longTick.triggeredEvents.first?.source == .ioHID)
    }

    @Test("GCController alone fires cleanly when Input Monitoring TCC is denied")
    func gcControllerOnlyFallback() {
        var engine = TriggerEngine()

        _ = engine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: true, source: .gcController, transportHint: .bluetooth),
            at: 5.000
        )
        let upOutputs = engine.handle(
            .guideButtonChanged(controllerID: gcID, isPressed: false, source: .gcController, transportHint: .bluetooth),
            at: 5.080
        )
        #expect(upOutputs.triggeredEvents.count == 1)
        #expect(upOutputs.triggeredEvents.first?.kind == .guideShortPress)
        #expect(upOutputs.triggeredEvents.first?.source == .gcController)
        #expect(upOutputs.triggeredEvents.first?.holdDurationMs == 80)
    }
}
