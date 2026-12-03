import Foundation
import Testing
@testable import MacGameBarCore

@Suite("Ultra-Compact Strip Overlay Mode Tests")
struct UltraCompactStripTests {
    private let controllerID = ControllerID(rawValue: "gc:test-1")

    private func makeGraph() -> FocusGraph {
        FocusGraph(
            zones: [
                FocusZone(
                    id: "zone.strip",
                    title: "Quick Bar",
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(id: "launcher.xbox-cloud", title: "Xbox Cloud"),
                        FocusNode(id: "launcher.xbox-remote", title: "Remote Play"),
                        FocusNode(id: "action.expand-compact", title: "Dashboard")
                    ]
                )
            ],
            initialFocusID: "launcher.xbox-cloud"
        )
    }

    private func makeShortGuideEvent() -> TriggerEvent {
        TriggerEvent(
            kind: .guideShortPress,
            source: .gcController,
            controllerID: controllerID,
            controllerName: "Xbox Controller",
            holdDurationMs: 120
        )
    }

    @Test("DefaultOverlayStyle persists cleanly and falls back to ultraCompactStrip on unknown values")
    func defaultOverlayStylePersistence() {
        #expect(DefaultOverlayStyle(persistedRawValue: nil) == .ultraCompactStrip)
        #expect(DefaultOverlayStyle(persistedRawValue: "corrupted") == .ultraCompactStrip)
        #expect(DefaultOverlayStyle(persistedRawValue: "ultraCompactStrip") == .ultraCompactStrip)
        #expect(DefaultOverlayStyle(persistedRawValue: "compactBar") == .compactBar)
        #expect(DefaultOverlayStyle.ultraCompactStrip.presentation == .ultraCompactStrip)
        #expect(DefaultOverlayStyle.compactBar.presentation == .compactBar)
    }

    @Test("Y cycles cleanly through ultraCompactStrip -> compactBar -> fullScreenHub -> ultraCompactStrip")
    func yCyclesThreePresentationLevels() {
        var machine = AppStateMachine(
            graph: makeGraph(),
            defaultSummonPresentation: .ultraCompactStrip
        )

        let summonEffects = machine.handleTrigger(makeShortGuideEvent(), at: 1.000)
        #expect(machine.presentation == .ultraCompactStrip)
        #expect(summonEffects.contains(.presentOverlay(.ultraCompactStrip)))
        #expect(machine.activeGlyphPrompts.contains(where: { $0.button == .y && $0.label == "Dashboard" }))
        #expect(machine.activeGlyphPrompts.contains(where: { $0.button == .b && $0.label == "Close" }))

        // Y -> compactBar
        let expandToDashboard = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .y, isPressed: true),
            at: 1.200
        )
        #expect(machine.presentation == .compactBar)
        #expect(expandToDashboard.contains(.presentOverlay(.compactBar)))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .y, isPressed: false), at: 1.250)

        // Y -> fullScreenHub
        let expandToHub = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .y, isPressed: true),
            at: 1.300
        )
        #expect(machine.presentation == .fullScreenHub)
        #expect(expandToHub.contains(.presentOverlay(.fullScreenHub)))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .y, isPressed: false), at: 1.350)

        // Y -> returns to default ultraCompactStrip
        let collapseToStrip = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .y, isPressed: true),
            at: 1.400
        )
        #expect(machine.presentation == .ultraCompactStrip)
        #expect(collapseToStrip.contains(.presentOverlay(.ultraCompactStrip)))
    }

    @Test("B steps back cleanly from fullScreenHub -> compactBar -> ultraCompactStrip -> hidden with drain guard")
    func backStepsDownThreePresentationLevels() {
        var machine = AppStateMachine(
            graph: makeGraph(),
            defaultSummonPresentation: .ultraCompactStrip
        )

        _ = machine.showOverlay(.fullScreenHub, at: 2.000)
        #expect(machine.presentation == .fullScreenHub)

        // B -> compactBar
        let step1 = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 2.200
        )
        #expect(machine.presentation == .compactBar)
        #expect(step1.contains(.presentOverlay(.compactBar)))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: false), at: 2.250)

        // B -> ultraCompactStrip
        let step2 = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 2.300
        )
        #expect(machine.presentation == .ultraCompactStrip)
        #expect(step2.contains(.presentOverlay(.ultraCompactStrip)))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: false), at: 2.350)

        // B -> hidden + 120ms close drain guard
        let step3 = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 2.400
        )
        #expect(machine.presentation == .hidden)
        #expect(step3.contains(.dismissOverlay))
        #expect(step3.contains(.setNavigationForwarding(false)))
        #expect(machine.isInputDraining(at: 2.519))
        #expect(!machine.isInputDraining(at: 2.520))
    }
}
