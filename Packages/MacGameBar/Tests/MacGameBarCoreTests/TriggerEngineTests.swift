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

@Suite("TriggerEngine Guide Short & Long Press Tests")
struct TriggerEngineTests {
    private let controllerID = ControllerID(rawValue: "gc:xbox-1")
    private let fixedDate = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Guide press released at 120ms emits guideShortPress once and cancels pending timer")
    func guideShortPressAt120ms() throws {
        var engine = TriggerEngine()

        let downOutputs = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: true, source: .gcController, transportHint: .bluetoothLE),
            at: 0.000,
            wallDate: fixedDate,
            controllerNameResolver: { _ in "Xbox Wireless Controller" }
        )

        #expect(downOutputs == [.scheduleTimer(deadline: 0.500)])
        #expect(engine.nextDeadline == 0.500)
        #expect(engine.activeControllerID == controllerID)

        let upOutputs = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: false, source: .gcController, transportHint: .bluetoothLE),
            at: 0.120,
            wallDate: fixedDate.addingTimeInterval(0.120),
            controllerNameResolver: { _ in "Xbox Wireless Controller" }
        )

        #expect(upOutputs.containsCancelTimers)
        #expect(engine.nextDeadline == nil)
        #expect(upOutputs.triggeredEvents.count == 1)
        let event = try #require(upOutputs.triggeredEvents.first)
        #expect(event.kind == .guideShortPress)
        #expect(event.source == .gcController)
        #expect(event.controllerID == controllerID)
        #expect(event.controllerName == "Xbox Wireless Controller")
        #expect(event.holdDurationMs == 120)
        #expect(event.timestamp == fixedDate.addingTimeInterval(0.120))
    }

    @Test("Guide press released at exact 499ms boundary emits guideShortPress with 499ms duration")
    func guideShortPressAt499msBoundary() throws {
        var engine = TriggerEngine()

        let downOutputs = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: true, source: .gcController, transportHint: .usb),
            at: 10.000,
            wallDate: fixedDate
        )
        #expect(downOutputs.scheduledDeadlines == [10.500])

        let tickBeforeBoundary = engine.tick(at: 10.499, wallDate: fixedDate.addingTimeInterval(0.499))
        #expect(tickBeforeBoundary.isEmpty)

        let upOutputs = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: false, source: .gcController, transportHint: .usb),
            at: 10.499,
            wallDate: fixedDate.addingTimeInterval(0.499)
        )

        #expect(upOutputs.containsCancelTimers)
        #expect(upOutputs.triggeredEvents.count == 1)
        let event = try #require(upOutputs.triggeredEvents.first)
        #expect(event.kind == .guideShortPress)
        #expect(event.holdDurationMs == 499)
    }

    @Test("Guide press held to 500ms emits guideLongPress once and suppresses ticks and release through 6.1s")
    func guideLongPressAt500msAndHardwarePowerOffSuppression() throws {
        var engine = TriggerEngine()

        _ = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: true, source: .ioHID, transportHint: .bluetoothLE),
            at: 0.000,
            wallDate: fixedDate,
            controllerNameResolver: { _ in "Xbox Series X Controller" }
        )

        #expect(engine.tick(at: 0.499, wallDate: fixedDate.addingTimeInterval(0.499)).isEmpty)

        let longPressOutputs = engine.tick(
            at: 0.500,
            wallDate: fixedDate.addingTimeInterval(0.500),
            controllerNameResolver: { _ in "Xbox Series X Controller" }
        )

        #expect(longPressOutputs.triggeredEvents.count == 1)
        let event = try #require(longPressOutputs.triggeredEvents.first)
        #expect(event.kind == .guideLongPress)
        #expect(event.source == .ioHID)
        #expect(event.controllerID == controllerID)
        #expect(event.controllerName == "Xbox Series X Controller")
        #expect(event.holdDurationMs == 500)
        #expect(engine.nextDeadline == nil)

        // Holding through 1s and 6s (Xbox hardware power-off duration) must never re-fire.
        #expect(engine.tick(at: 1.000, wallDate: fixedDate.addingTimeInterval(1.000)).isEmpty)
        #expect(engine.tick(at: 6.000, wallDate: fixedDate.addingTimeInterval(6.000)).isEmpty)

        // Releasing after long press must emit zero additional triggers.
        let releaseOutputs = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: false, source: .ioHID, transportHint: .bluetoothLE),
            at: 6.100,
            wallDate: fixedDate.addingTimeInterval(6.100)
        )
        #expect(releaseOutputs.triggeredEvents.isEmpty)
    }

    @Test("Guide press works across IEEE 754 fractional timestamps like 0.100 -> 0.600")
    func guideLongPressAtFractionalBaseTimestamp() {
        var engine = TriggerEngine()

        _ = engine.handle(
            .guideButtonChanged(controllerID: controllerID, isPressed: true, source: .gcController, transportHint: nil),
            at: 0.100,
            wallDate: fixedDate
        )

        #expect(engine.tick(at: 0.599, wallDate: fixedDate).isEmpty)

        let outputs = engine.tick(at: 0.600, wallDate: fixedDate)
        #expect(outputs.triggeredEvents.count == 1)
        #expect(outputs.triggeredEvents.first?.kind == .guideLongPress)
        #expect(outputs.triggeredEvents.first?.holdDurationMs == 500)
    }

    @Test("SystemMonotonicClock exposes positive monotonic uptime and current wall date")
    func systemMonotonicClockSmoke() {
        let clock = SystemMonotonicClock()
        #expect(clock.now >= 0)
        #expect(clock.wallDate.timeIntervalSince1970 > 0)
    }
}
