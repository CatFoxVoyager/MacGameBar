import Foundation
import Testing
import MacGameBarCore

@Suite("120ms Open & Close Input Drain Guard Tests")
struct DrainGuardTests {
    private let controllerID = ControllerID(rawValue: "gc:xbox-1")

    private func makeGraph() -> FocusGraph {
        FocusGraph(
            zones: [
                FocusZone(
                    id: "zone.main",
                    title: "Main",
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(id: "node.0", title: "Xbox Play"),
                        FocusNode(id: "node.1", title: "Steam"),
                        FocusNode(id: "node.2", title: "Settings")
                    ]
                )
            ],
            initialFocusID: "node.0"
        )
    }

    private func makeTrigger(_ kind: TriggerKind = .guideShortPress) -> TriggerEvent {
        TriggerEvent(
            kind: kind,
            source: .gcController,
            controllerID: controllerID,
            controllerName: "Xbox Wireless Controller",
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            holdDurationMs: 100
        )
    }

    @Test("120ms open drain guard drops all buttons and directional inputs at 0ms, 50ms, and 119ms")
    func openDrainGuardDropsGhostInputsBefore120ms() {
        var machine = AppStateMachine(graph: makeGraph())
        let openEffects = machine.showOverlay(.compactBar, at: 10.000)
        #expect(openEffects.contains(.scheduleTimer(deadline: 10.120)))

        for timestamp in [10.000, 10.050, 10.119] {
            #expect(machine.isInputDraining(at: timestamp))

            #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .a, isPressed: true), at: timestamp).isEmpty)
            #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: true), at: timestamp).isEmpty)
            #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .x, isPressed: true), at: timestamp).isEmpty)
            #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .y, isPressed: true), at: timestamp).isEmpty)
            #expect(machine.handleNavigation(.dpadChanged(controllerID: controllerID, direction: .right), at: timestamp).isEmpty)
            #expect(machine.handleNavigation(.leftStickChanged(controllerID: controllerID, x: 0.9, y: 0.0), at: timestamp).isEmpty)

            #expect(machine.presentation == .compactBar)
            #expect(machine.focusedNodeID == "node.0")
        }
    }

    @Test("Inputs at exact 120ms boundary succeed deterministically across fractional timestamps")
    func openDrainGuardAcceptsAtExact120msBoundary() {
        var machine = AppStateMachine(graph: makeGraph())
        _ = machine.showOverlay(.compactBar, at: 10.000)

        #expect(machine.isInputDraining(at: 10.119))
        #expect(!machine.isInputDraining(at: 10.120))

        // Navigation succeeds immediately at exact 10.120 boundary
        let moveEffects = machine.handleNavigation(
            .dpadChanged(controllerID: controllerID, direction: .right),
            at: 10.120
        )
        #expect(machine.focusedNodeID == "node.1")
        #expect(moveEffects.contains(.playFeedback(.focusMove)))

        // Confirm button A succeeds immediately afterward
        let confirmEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .a, isPressed: true),
            at: 10.120
        )
        #expect(confirmEffects.contains(.activateNode(nodeID: "node.1", button: .a)))
        #expect(confirmEffects.contains(.playFeedback(.confirm)))

        // IEEE 754 fractional base timestamp check: 0.100 + 0.120 = 0.220
        var fractionalMachine = AppStateMachine(graph: makeGraph())
        _ = fractionalMachine.showOverlay(.compactBar, at: 0.100)
        #expect(fractionalMachine.isInputDraining(at: 0.219))
        #expect(!fractionalMachine.isInputDraining(at: 0.220))
        let fractionalConfirm = fractionalMachine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .a, isPressed: true),
            at: 0.220
        )
        #expect(fractionalConfirm.contains(.activateNode(nodeID: "node.0", button: .a)))
    }

    @Test("120ms close drain guard stays active after B or Guide dismissal and expires cleanly at +120ms")
    func closeDrainGuardAfterDismissal() {
        var machine = AppStateMachine(graph: makeGraph())
        _ = machine.showOverlay(.compactBar, at: 10.000)
        _ = machine.tick(at: 10.120)

        // Dismiss via B at 20.000 -> engages close drain guard until 20.120
        let dismissEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 20.000
        )
        #expect(machine.presentation == .hidden)
        #expect(dismissEffects.contains(.dismissOverlay))
        #expect(dismissEffects.contains(.scheduleTimer(deadline: 20.120)))

        #expect(machine.isInputDraining(at: 20.000))
        #expect(machine.isInputDraining(at: 20.050))
        #expect(machine.isInputDraining(at: 20.119))
        #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .a, isPressed: true), at: 20.060).isEmpty)

        // Tick at 20.119 does not expire drain yet
        #expect(machine.tick(at: 20.119).isEmpty)
        #expect(machine.drainUntil == 20.120)

        // Tick at 20.120 expires drain cleanly and cancels timers
        let expireEffects = machine.tick(at: 20.120)
        #expect(!machine.isInputDraining(at: 20.120))
        #expect(machine.drainUntil == nil)
        #expect(expireEffects == [.cancelTimers])
    }

    @Test("Rapid open followed immediately by B within 120ms cannot accidentally re-dismiss overlay")
    func rapidOpenThenImmediateBCannotReDismiss() {
        var machine = AppStateMachine(graph: makeGraph())
        _ = machine.handleTrigger(makeTrigger(.guideShortPress), at: 5.000)
        #expect(machine.presentation == .compactBar)

        // Stray B press at 5.040 and 5.119 must be strictly ignored
        #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: true), at: 5.040).isEmpty)
        #expect(machine.presentation == .compactBar)
        #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: true), at: 5.119).isEmpty)
        #expect(machine.presentation == .compactBar)

        // Intentional B press at 5.120 dismisses cleanly
        let validDismiss = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: true), at: 5.120)
        #expect(machine.presentation == .hidden)
        #expect(validDismiss.contains(.dismissOverlay))
    }

    @Test("Rapid re-open during close drain guard resets drain deadline cleanly without stale timers")
    func rapidReopenResetsDrainDeadline() {
        var machine = AppStateMachine(graph: makeGraph())
        _ = machine.handleTrigger(makeTrigger(.guideShortPress), at: 10.000)
        _ = machine.tick(at: 10.120)

        // Dismiss at 20.000 -> drainUntil = 20.120
        let dismissEffects = machine.handleTrigger(makeTrigger(.guideShortPress), at: 20.000)
        #expect(machine.presentation == .hidden)
        #expect(dismissEffects.contains(.scheduleTimer(deadline: 20.120)))

        // Re-open at 20.050 -> drainUntil shifts cleanly to 20.170
        let reopenEffects = machine.handleTrigger(makeTrigger(.guideShortPress), at: 20.050)
        #expect(machine.presentation == .compactBar)
        #expect(reopenEffects.contains(.scheduleTimer(deadline: 20.170)))

        // Old deadline 20.120 must still drain under the new open window
        #expect(machine.isInputDraining(at: 20.120))
        #expect(machine.isInputDraining(at: 20.169))
        #expect(machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .a, isPressed: true), at: 20.150).isEmpty)

        // Exact new deadline 20.170 unlocks cleanly
        #expect(!machine.isInputDraining(at: 20.170))
        let accepted = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .a, isPressed: true), at: 20.170)
        #expect(accepted.contains(.activateNode(nodeID: "node.0", button: .a)))
    }
}
