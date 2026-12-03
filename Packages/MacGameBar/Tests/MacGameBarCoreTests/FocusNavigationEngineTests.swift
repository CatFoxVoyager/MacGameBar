import Foundation
import Testing
import MacGameBarCore

@Suite("FocusNavigationEngine Input, Spatial & Modal Tests")
struct FocusNavigationEngineTests {
    private let controllerID = ControllerID(rawValue: "gc:xbox-1")

    private func makeMultiZoneGraph() -> FocusGraph {
        let stripZone = FocusZone(
            id: "zone.strip",
            title: "Quick Actions",
            layout: .horizontalStrip,
            nodes: [
                FocusNode(
                    id: "strip.0",
                    title: "Resume",
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Resume", isEmphasized: true),
                        XboxGlyphPrompt(button: .x, label: "Quit Game")
                    ]
                ),
                FocusNode(id: "strip.1", title: "Disabled Action", isEnabled: false),
                FocusNode(id: "strip.2", title: "Settings")
            ]
        )

        let gridZone = FocusZone(
            id: "zone.grid",
            title: "Launchers",
            layout: .grid(columns: 3),
            nodes: [
                FocusNode(id: "grid.0", title: "Xbox Cloud"),
                FocusNode(id: "grid.1", title: "Remote Play"),
                FocusNode(
                    id: "grid.2",
                    title: "Steam Big Picture",
                    contextualPrompts: [
                        XboxGlyphPrompt(button: .a, label: "Launch Steam", isEmphasized: true)
                    ]
                ),
                FocusNode(id: "grid.3", title: "Game A"),
                FocusNode(id: "grid.4", title: "Game B")
            ]
        )

        let listZone = FocusZone(
            id: "zone.list",
            title: "System",
            layout: .verticalList,
            nodes: [
                FocusNode(id: "list.0", title: "Audio"),
                FocusNode(id: "list.1", title: "Unavailable", isEnabled: false),
                FocusNode(id: "list.2", title: "Diagnostics")
            ]
        )

        return FocusGraph(
            zones: [stripZone, gridZone, listZone],
            initialFocusID: "strip.0"
        )
    }

    @Test("18% radial deadzone suppresses drift and release hysteresis prevents boundary chatter")
    func radialDeadzoneAndHysteresis() {
        var engine = FocusNavigationEngine(graph: makeMultiZoneGraph())
        #expect(engine.focusedNodeID == "strip.0")

        // (0.12, 0.12) has hypot ~0.1697 <= 0.18 -> must ignore
        let driftResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.12, y: 0.12),
            at: 1.000
        )
        #expect(driftResult.commands.isEmpty)
        #expect(!driftResult.focusChanged)
        #expect(driftResult.nextDeadline == nil)
        #expect(engine.focusedNodeID == "strip.0")

        // Exact 0.18 radial boundary -> still inside deadzone (must strictly exceed 0.18)
        let boundaryResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.18, y: 0.0),
            at: 1.010
        )
        #expect(boundaryResult.commands.isEmpty)
        #expect(engine.focusedNodeID == "strip.0")

        // Magnitude 0.25 > 0.18 -> moves right immediately (skipping disabled strip.1 -> strip.2)
        let activeResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.25, y: 0.0),
            at: 1.020
        )
        #expect(activeResult.commands == [.move(.right)])
        #expect(activeResult.focusChanged)
        #expect(engine.focusedNodeID == "strip.2")
        #expect(activeResult.nextDeadline == 1.420)

        // Hysteresis zone (0.14 < 0.16 <= 0.18): stays engaged without releasing or re-triggering
        let dipResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.16, y: 0.0),
            at: 1.050
        )
        #expect(dipResult.commands.isEmpty)
        #expect(dipResult.nextDeadline == 1.420)

        // Pushing back above 0.18 while already held does NOT double-fire an immediate step
        let reboundResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.22, y: 0.0),
            at: 1.080
        )
        #expect(reboundResult.commands.isEmpty)
        #expect(reboundResult.nextDeadline == 1.420)

        // Dropping <= 0.14 releases cleanly and cancels repeat timer
        let releaseResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.13, y: 0.0),
            at: 1.100
        )
        #expect(releaseResult.commands.isEmpty)
        #expect(releaseResult.nextDeadline == nil)

        // After release, 0.16 stays inactive because it is <= 0.18 activation threshold
        let reenterTooSmall = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: 0.16, y: 0.0),
            at: 1.120
        )
        #expect(reenterTooSmall.commands.isEmpty)
        #expect(reenterTooSmall.nextDeadline == nil)
    }

    @Test("Cardinal angle lock accepts near-cardinal inputs and ignores ambiguous 45-degree diagonals")
    func cardinalAngleLockAndDiagonalSuppression() {
        let graph = FocusGraph(
            zones: [
                FocusZone(
                    id: "grid",
                    title: "Grid",
                    layout: .grid(columns: 3),
                    nodes: [
                        FocusNode(id: "n0", title: "0"),
                        FocusNode(id: "n1", title: "1"),
                        FocusNode(id: "n2", title: "2"),
                        FocusNode(id: "n3", title: "3"),
                        FocusNode(id: "n4", title: "4"),
                        FocusNode(id: "n5", title: "5")
                    ]
                )
            ],
            initialFocusID: "n0"
        )
        var engine = FocusNavigationEngine(graph: graph)

        // 45-degree diagonals must produce zero movement
        for (x, y) in [(0.7, 0.7), (-0.7, 0.7), (-0.7, -0.7), (0.7, -0.7)] {
            let diag = engine.handle(.leftStickChanged(controllerID: controllerID, x: x, y: y), at: 1.0)
            #expect(diag.commands.isEmpty)
            #expect(!diag.focusChanged)
            #expect(engine.focusedNodeID == "n0")
        }

        // 15 degrees off +X axis -> pure single-axis .right (n0 -> n1)
        let angle15 = 15.0 * Double.pi / 180.0
        let rightResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: cos(angle15) * 0.8, y: sin(angle15) * 0.8),
            at: 2.0
        )
        #expect(rightResult.commands == [.move(.right)])
        #expect(engine.focusedNodeID == "n1")

        // 15 degrees off -Y axis -> pure single-axis .down (n1 -> n4)
        let angleDown = -75.0 * Double.pi / 180.0
        let downResult = engine.handle(
            .leftStickChanged(controllerID: controllerID, x: cos(angleDown) * 0.8, y: sin(angleDown) * 0.8),
            at: 2.1
        )
        #expect(downResult.commands == [.move(.down)])
        #expect(engine.focusedNodeID == "n4")
    }

    @Test("Delta-time key repeat fires at 400ms initial delay then 100ms intervals and cancels on release")
    func deltaTimeKeyRepeatCadence() {
        let strip = FocusGraph(
            zones: [
                FocusZone(
                    id: "row",
                    title: "Row",
                    layout: .horizontalStrip,
                    nodes: (0..<6).map { FocusNode(id: FocusNodeID(rawValue: "item.\($0)"), title: "Item \($0)") }
                )
            ],
            initialFocusID: "item.0"
        )
        var engine = FocusNavigationEngine(graph: strip)

        // t = 0.000 -> immediate step to item.1, next repeat at 0.400
        let initial = engine.handle(.dpadChanged(controllerID: controllerID, direction: .right), at: 0.000)
        #expect(initial.commands == [.move(.right)])
        #expect(engine.focusedNodeID == "item.1")
        #expect(initial.nextDeadline == 0.400)

        // t = 0.399 -> must NOT repeat yet
        let beforeInitialDelay = engine.tick(at: 0.399)
        #expect(beforeInitialDelay.commands.isEmpty)
        #expect(engine.focusedNodeID == "item.1")
        #expect(beforeInitialDelay.nextDeadline == 0.400)

        // t = 0.400 -> first repeat fires (item.2), next repeat at 0.500
        let firstRepeat = engine.tick(at: 0.400)
        #expect(firstRepeat.commands == [.move(.right)])
        #expect(firstRepeat.focusChanged)
        #expect(engine.focusedNodeID == "item.2")
        #expect(firstRepeat.nextDeadline == 0.500)

        // t = 0.499 -> must NOT repeat yet
        #expect(engine.tick(at: 0.499).commands.isEmpty)

        // t = 0.500 -> second repeat (item.3)
        let secondRepeat = engine.tick(at: 0.500)
        #expect(secondRepeat.commands == [.move(.right)])
        #expect(engine.focusedNodeID == "item.3")
        #expect(secondRepeat.nextDeadline == 0.600)

        // t = 0.600 -> third repeat (item.4)
        let thirdRepeat = engine.tick(at: 0.600)
        #expect(thirdRepeat.commands == [.move(.right)])
        #expect(engine.focusedNodeID == "item.4")
        #expect(thirdRepeat.nextDeadline == 0.700)

        // Direction reversal at 0.650 moves immediately left (item.3) and resets initial 400ms delay (1.050)
        let reverse = engine.handle(.dpadChanged(controllerID: controllerID, direction: .left), at: 0.650)
        #expect(reverse.commands == [.move(.left)])
        #expect(engine.focusedNodeID == "item.3")
        #expect(reverse.nextDeadline == 1.050)

        // Neutral release cancels repeat timer immediately
        let release = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 0.700)
        #expect(release.commands.isEmpty)
        #expect(release.nextDeadline == nil)
        #expect(engine.nextRepeatDeadline == nil)
        #expect(engine.tick(at: 2.000).commands.isEmpty)
    }

    @Test("2D grid preserves preferred column on partial bottom row, crosses zones, and skips disabled nodes")
    func spatialGridZoneTraversalAndDisabledSkipping() {
        var engine = FocusNavigationEngine(graph: makeMultiZoneGraph())

        // Start at strip.0 -> Right skips disabled strip.1 and lands on strip.2 (col 2)
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .right), at: 1.0)
        #expect(engine.focusedNodeID == "strip.2")
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.05)

        // Down crosses into grid row 0 at preferred column 2 -> grid.2
        let intoGrid = engine.handle(.dpadChanged(controllerID: controllerID, direction: .down), at: 1.1)
        #expect(intoGrid.focusChanged)
        #expect(engine.focusedNodeID == "grid.2")
        #expect(engine.preferredGridColumn == 2)
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.15)

        // Down into partial bottom row (grid.3 col 0, grid.4 col 1) clamps to grid.4 while preserving preferred col 2
        let toPartialRow = engine.handle(.dpadChanged(controllerID: controllerID, direction: .down), at: 1.2)
        #expect(toPartialRow.focusChanged)
        #expect(engine.focusedNodeID == "grid.4")
        #expect(engine.preferredGridColumn == 2)
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.25)

        // Up returns to grid.2 using preserved preferred column 2
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .up), at: 1.3)
        #expect(engine.focusedNodeID == "grid.2")
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.35)

        // Down twice exits grid into vertical list zone (list.0), then Down skips disabled list.1 -> list.2
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .down), at: 1.4)
        #expect(engine.focusedNodeID == "grid.4")
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.45)

        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .down), at: 1.5)
        #expect(engine.focusedNodeID == "list.0")
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.55)

        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .down), at: 1.6)
        #expect(engine.focusedNodeID == "list.2")
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.65)

        // Left/Right inside vertical list clamps with hitBoundary
        let listRight = engine.handle(.dpadChanged(controllerID: controllerID, direction: .right), at: 1.7)
        #expect(!listRight.focusChanged)
        #expect(listRight.hitBoundary)
        #expect(engine.focusedNodeID == "list.2")
    }

    @Test("LB/RB cycles enabled zones and face buttons emit commands strictly on press edge")
    func bumperZoneCyclingAndButtonPressEdges() {
        var engine = FocusNavigationEngine(graph: makeMultiZoneGraph())
        #expect(engine.focusedNodeID == "strip.0")

        // RB cycles strip -> grid -> list -> wraps to strip
        let rb1 = engine.handle(.buttonChanged(controllerID: controllerID, button: .rb, isPressed: true), at: 1.0)
        #expect(rb1.commands == [.nextSection])
        #expect(rb1.focusChanged)
        #expect(engine.focusedNodeID == "grid.0")

        // Repeated pressed packet while held must be ignored
        let rbRepeat = engine.handle(.buttonChanged(controllerID: controllerID, button: .rb, isPressed: true), at: 1.01)
        #expect(rbRepeat.commands.isEmpty)
        #expect(engine.focusedNodeID == "grid.0")

        // Release packet must be ignored
        let rbRelease = engine.handle(.buttonChanged(controllerID: controllerID, button: .rb, isPressed: false), at: 1.02)
        #expect(rbRelease.commands.isEmpty)

        // Second RB advances to list.0
        _ = engine.handle(.buttonChanged(controllerID: controllerID, button: .rb, isPressed: true), at: 1.05)
        #expect(engine.focusedNodeID == "list.0")
        _ = engine.handle(.buttonChanged(controllerID: controllerID, button: .rb, isPressed: false), at: 1.06)

        // LB cycles back to grid.0
        let lb1 = engine.handle(.buttonChanged(controllerID: controllerID, button: .lb, isPressed: true), at: 1.10)
        #expect(lb1.commands == [.previousSection])
        #expect(engine.focusedNodeID == "grid.0")

        // Universal A/B/X/Y press-edge commands
        let aPress = engine.handle(.buttonChanged(controllerID: controllerID, button: .a, isPressed: true), at: 1.2)
        let bPress = engine.handle(.buttonChanged(controllerID: controllerID, button: .b, isPressed: true), at: 1.3)
        let xPress = engine.handle(.buttonChanged(controllerID: controllerID, button: .x, isPressed: true), at: 1.4)
        let yPress = engine.handle(.buttonChanged(controllerID: controllerID, button: .y, isPressed: true), at: 1.5)
        #expect(aPress.commands == [.confirm])
        #expect(bPress.commands == [.back])
        #expect(xPress.commands == [.secondaryAction])
        #expect(yPress.commands == [.expandToggle])
    }

    @Test("Modal focus trap blocks escape via D-pad, stick, and LB/RB and popModal restores exact prior focus")
    func modalFocusTrapAndExactFocusRestoration() {
        var engine = FocusNavigationEngine(graph: makeMultiZoneGraph())

        // Move focus to grid.2 and leave a direction held
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .right), at: 1.0)
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .down), at: 1.1)
        #expect(engine.focusedNodeID == "grid.2")
        #expect(engine.nextRepeatDeadline != nil)

        // Push confirmation modal focusing cancel
        let modalGraph = FocusGraph(
            zones: [
                FocusZone(
                    id: "modal.quit",
                    title: "Quit Game",
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(id: "modal.cancel", title: "Cancel"),
                        FocusNode(id: "modal.confirm", title: "Quit")
                    ]
                )
            ],
            initialFocusID: "modal.cancel"
        )
        engine.pushModal(graph: modalGraph, initialFocusID: "modal.cancel")
        #expect(engine.isModalActive)
        #expect(engine.focusedNodeID == "modal.cancel")
        #expect(engine.nextRepeatDeadline == nil)

        // Up/Down cannot escape modal to root zones
        let upEscape = engine.handle(.dpadChanged(controllerID: controllerID, direction: .up), at: 2.0)
        #expect(!upEscape.focusChanged)
        #expect(upEscape.hitBoundary)
        #expect(engine.focusedNodeID == "modal.cancel")
        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: nil), at: 2.05)

        // LB/RB cannot escape modal
        let rbEscape = engine.handle(.buttonChanged(controllerID: controllerID, button: .rb, isPressed: true), at: 2.1)
        #expect(rbEscape.commands.isEmpty)
        #expect(!rbEscape.focusChanged)
        #expect(rbEscape.hitBoundary)
        #expect(engine.focusedNodeID == "modal.cancel")

        // Right moves cleanly inside modal to confirm
        let rightModal = engine.handle(.dpadChanged(controllerID: controllerID, direction: .right), at: 2.2)
        #expect(rightModal.focusChanged)
        #expect(engine.focusedNodeID == "modal.confirm")

        // Pop modal restores exact prior root focus (grid.2) and clears repeat state
        let didPop = engine.popModal()
        #expect(didPop)
        #expect(!engine.isModalActive)
        #expect(engine.focusedNodeID == "grid.2")
        #expect(engine.nextRepeatDeadline == nil)
    }

    @Test("Contextual XboxGlyphPrompt adapts between root focus nodes, presentation mode, and modals")
    func contextualXboxGlyphPrompts() {
        var engine = FocusNavigationEngine(graph: makeMultiZoneGraph())

        // Hidden overlay yields no prompts
        #expect(engine.activeGlyphPrompts(for: .hidden, modal: .none).isEmpty)

        // Root focused node strip.0 has custom [A] Resume & [X] Quit Game merged with [Y] Expand Hub & [B] Close
        let compactPrompts = engine.activeGlyphPrompts(for: .compactBar, modal: .none)
        #expect(compactPrompts.map(\.button) == [.a, .x, .y, .b])
        #expect(compactPrompts[0].label == "Resume")
        #expect(compactPrompts[1].label == "Quit Game")
        #expect(compactPrompts[2].label == "Expand Hub")
        #expect(compactPrompts[3].label == "Close")

        // Full-screen hub swaps Y/B labels to Compact Bar / Back
        let hubPrompts = engine.activeGlyphPrompts(for: .fullScreenHub, modal: .none)
        #expect(hubPrompts.first(where: { $0.button == .y })?.label == "Compact Bar")
        #expect(hubPrompts.first(where: { $0.button == .b })?.label == "Back")

        // Confirmation modal overrides with clean [A] / [B] prompts
        let modalState = ConfirmationModalState(
            id: "quit",
            title: "Quit Game?",
            message: "Unsaved progress may be lost.",
            confirmLabel: "Quit",
            cancelLabel: "Cancel"
        )
        let modalGraph = FocusGraph(
            zones: [
                FocusZone(
                    id: "modal.quit",
                    title: "Quit",
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(id: modalState.cancelNodeID, title: "Cancel"),
                        FocusNode(id: modalState.confirmNodeID, title: "Quit")
                    ]
                )
            ],
            initialFocusID: modalState.cancelNodeID
        )
        engine.pushModal(graph: modalGraph, initialFocusID: modalState.cancelNodeID)

        let cancelFocusedPrompts = engine.activeGlyphPrompts(for: .compactBar, modal: .confirmation(modalState))
        #expect(cancelFocusedPrompts.map(\.button) == [.a, .b])
        #expect(cancelFocusedPrompts[0].label == "Select")
        #expect(cancelFocusedPrompts[1].label == "Cancel")

        _ = engine.handle(.dpadChanged(controllerID: controllerID, direction: .right), at: 3.0)
        let confirmFocusedPrompts = engine.activeGlyphPrompts(for: .compactBar, modal: .confirmation(modalState))
        #expect(confirmFocusedPrompts.map(\.button) == [.a, .b])
        #expect(confirmFocusedPrompts[0].label == "Quit")
        #expect(confirmFocusedPrompts[1].label == "Cancel")
    }
}
