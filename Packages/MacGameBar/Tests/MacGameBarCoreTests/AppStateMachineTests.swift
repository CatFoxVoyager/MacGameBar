import Foundation
import Testing
import MacGameBarCore

@Suite("AppStateMachine Orthogonal Presentation & Modal Tests")
struct AppStateMachineTests {
    private let controllerID = ControllerID(rawValue: "gc:xbox-1")

    private func makeRootGraph() -> FocusGraph {
        FocusGraph(
            zones: [
                FocusZone(
                    id: "zone.actions",
                    title: "Quick Actions",
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(id: "tile.xbox", title: "Xbox Play"),
                        FocusNode(id: "tile.steam", title: "Steam"),
                        FocusNode(id: "tile.settings", title: "Settings")
                    ]
                )
            ],
            initialFocusID: "tile.xbox"
        )
    }

    private func makeTrigger(_ kind: TriggerKind) -> TriggerEvent {
        TriggerEvent(
            kind: kind,
            source: .gcController,
            controllerID: controllerID,
            controllerName: "Xbox Wireless Controller",
            timestamp: Date(timeIntervalSince1970: 1_700_000_000),
            holdDurationMs: 120
        )
    }

    @Test("TriggerEvent toggles compactBar and gates navigation forwarding while hidden ignores inputs")
    func triggerToggleAndNavigationForwardingGating() {
        var machine = AppStateMachine(graph: makeRootGraph())
        #expect(machine.presentation == .hidden)
        #expect(machine.modal == .none)

        // Navigation while hidden produces zero effects
        let hiddenInput = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .a, isPressed: true),
            at: 1.000
        )
        #expect(hiddenInput.isEmpty)
        #expect(machine.presentation == .hidden)

        // Guide short press opens compactBar and enables navigation forwarding
        let openEffects = machine.handleTrigger(makeTrigger(.guideShortPress), at: 10.000)
        #expect(machine.presentation == .compactBar)
        #expect(openEffects.contains(.presentOverlay(.compactBar)))
        #expect(openEffects.contains(.setNavigationForwarding(true)))
        #expect(openEffects.contains(.playFeedback(.modalOpen)))
        #expect(openEffects.contains(.scheduleTimer(deadline: 10.120)))

        // Trigger while visible dismisses overlay and disables navigation forwarding
        let closeEffects = machine.handleTrigger(makeTrigger(.fallbackChord(.viewMenu)), at: 12.000)
        #expect(machine.presentation == .hidden)
        #expect(closeEffects.contains(.setNavigationForwarding(false)))
        #expect(closeEffects.contains(.dismissOverlay))
        #expect(closeEffects.contains(.playFeedback(.modalClose)))

        // Long press opens fullScreenHub when configured
        machine.longPressOpensFullScreenHub = true
        let hubOpenEffects = machine.handleTrigger(makeTrigger(.guideLongPress), at: 15.000)
        #expect(machine.presentation == .fullScreenHub)
        #expect(hubOpenEffects.contains(.presentOverlay(.fullScreenHub)))
        #expect(hubOpenEffects.contains(.setNavigationForwarding(true)))
    }

    @Test("Y toggles compactBar and fullScreenHub while B collapses hub before dismissing overlay")
    func expandCollapseAndBackDismissHierarchy() {
        var machine = AppStateMachine(graph: makeRootGraph())
        _ = machine.showOverlay(.compactBar, at: 10.000)
        _ = machine.tick(at: 10.120)

        // Y expands compactBar -> fullScreenHub
        let expandEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .y, isPressed: true),
            at: 10.200
        )
        #expect(machine.presentation == .fullScreenHub)
        #expect(expandEffects.contains(.presentOverlay(.fullScreenHub)))
        #expect(expandEffects.contains(.playFeedback(.focusMove)))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .y, isPressed: false), at: 10.210)

        // B collapses fullScreenHub -> compactBar WITHOUT hiding overlay
        let collapseEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 10.300
        )
        #expect(machine.presentation == .compactBar)
        #expect(collapseEffects.contains(.presentOverlay(.compactBar)))
        #expect(!collapseEffects.contains(.dismissOverlay))
        #expect(collapseEffects.contains(.playFeedback(.back)))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: false), at: 10.310)

        // A and X emit activateNode for the focused tile
        let aEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .a, isPressed: true),
            at: 10.400
        )
        #expect(aEffects.contains(.activateNode(nodeID: "tile.xbox", button: .a)))
        #expect(aEffects.contains(.playFeedback(.confirm)))

        let xEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .x, isPressed: true),
            at: 10.500
        )
        #expect(xEffects.contains(.activateNode(nodeID: "tile.xbox", button: .x)))

        // Second B at compactBar root dismisses overlay cleanly
        let dismissEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 10.600
        )
        #expect(machine.presentation == .hidden)
        #expect(dismissEffects.contains(.setNavigationForwarding(false)))
        #expect(dismissEffects.contains(.dismissOverlay))
        #expect(dismissEffects.contains(.playFeedback(.modalClose)))
    }

    @Test("Confirmation modal defaults focus to Cancel, B cancels without hiding overlay, and confirm emits confirmModal")
    func confirmationModalLifecycleAndFocusRestoration() {
        var machine = AppStateMachine(graph: makeRootGraph())
        _ = machine.showOverlay(.compactBar, at: 1.000)
        _ = machine.tick(at: 1.120)

        // Move focus from tile.xbox -> tile.steam
        _ = machine.handleNavigation(.dpadChanged(controllerID: controllerID, direction: .right), at: 1.200)
        _ = machine.handleNavigation(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.210)
        #expect(machine.focusedNodeID == "tile.steam")

        let modalState = ConfirmationModalState(
            id: "force-quit-steam",
            title: "Force Quit Steam?",
            message: "Close the active session?",
            confirmLabel: "Force Quit",
            cancelLabel: "Cancel",
            isDestructive: true,
            sourceNodeID: "tile.steam"
        )

        // Present modal -> Cancel is focused by default
        let modalEffects = machine.presentConfirmationModal(modalState, at: 1.300)
        #expect(machine.modal == .confirmation(modalState))
        #expect(machine.focusedNodeID == modalState.cancelNodeID)
        #expect(modalEffects.contains(.playFeedback(.modalOpen)))

        // Pressing B cancels modal and restores tile.steam WITHOUT dismissing compactBar
        let bCancelEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 1.400
        )
        #expect(machine.modal == .none)
        #expect(machine.presentation == .compactBar)
        #expect(machine.focusedNodeID == "tile.steam")
        #expect(bCancelEffects.contains(.cancelModal(modalID: "force-quit-steam")))
        #expect(!bCancelEffects.contains(.dismissOverlay))
        _ = machine.handleNavigation(.buttonChanged(controllerID: controllerID, button: .b, isPressed: false), at: 1.410)

        // Re-present modal, move Right to Confirm, press A -> emits confirmModal and restores tile.steam
        _ = machine.presentConfirmationModal(modalState, at: 1.500)
        #expect(machine.focusedNodeID == modalState.cancelNodeID)

        _ = machine.handleNavigation(.dpadChanged(controllerID: controllerID, direction: .right), at: 1.550)
        #expect(machine.focusedNodeID == modalState.confirmNodeID)
        _ = machine.handleNavigation(.dpadChanged(controllerID: controllerID, direction: nil), at: 1.560)

        let confirmEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .a, isPressed: true),
            at: 1.600
        )
        #expect(machine.modal == .none)
        #expect(machine.presentation == .compactBar)
        #expect(machine.focusedNodeID == "tile.steam")
        #expect(confirmEffects.contains(.confirmModal(modalID: "force-quit-steam", sourceNodeID: "tile.steam")))
        #expect(confirmEffects.contains(.playFeedback(.confirm)))

        // Next B at compactBar root dismisses overlay
        let rootDismissEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 1.700
        )
        #expect(machine.presentation == .hidden)
        #expect(rootDismissEffects.contains(.dismissOverlay))
    }

    @Test("AgentSettings defaults audio and haptic feedback ON while preserving Phase 1 initializer compatibility")
    func agentSettingsDefaultsAndBackwardCompatibility() {
        let defaults = AgentSettings.default
        #expect(defaults.uiAudioFeedbackEnabled == true)
        #expect(defaults.hapticFeedbackEnabled == true)
        #expect(defaults.elevatedOverlayLevel == false)
        #expect(defaults.fallbackChordPreset == .lbRbViewMenu)
        #expect(defaults.diagnosticSoundEnabled == false)
        #expect(defaults.diagnosticBannerEnabled == false)

        // Phase 1 initializer signature continues compiling unchanged
        let legacyInit = AgentSettings(
            fallbackChordPreset: .lbRbView,
            diagnosticSoundEnabled: true,
            diagnosticBannerEnabled: true
        )
        #expect(legacyInit.fallbackChordPreset == .lbRbView)
        #expect(legacyInit.uiAudioFeedbackEnabled == true)
        #expect(legacyInit.hapticFeedbackEnabled == true)
        #expect(legacyInit.elevatedOverlayLevel == false)
    }

    @Test("System wake or controller disconnect cancels active repeat timers without corrupting focus state")
    func systemWakeOrDisconnectCancelsRepeatTimers() {
        var machine = AppStateMachine(graph: makeRootGraph())
        _ = machine.showOverlay(.compactBar, at: 10.000)
        _ = machine.tick(at: 10.120)

        // Hold D-pad right -> moves to tile.steam and schedules repeat deadline at 10.600
        let moveEffects = machine.handleNavigation(.dpadChanged(controllerID: controllerID, direction: .right), at: 10.200)
        #expect(machine.focusedNodeID == "tile.steam")
        #expect(moveEffects.contains(.scheduleTimer(deadline: 10.600)))
        #expect(machine.nextDeadline == 10.600)

        // System wake / disconnect cancels timers cleanly and preserves focusedNodeID & presentation
        let wakeEffects = machine.handleSystemWakeOrDisconnect(at: 10.300)
        #expect(wakeEffects.contains(.cancelTimers))
        #expect(machine.nextDeadline == nil)
        #expect(machine.focusedNodeID == "tile.steam")
        #expect(machine.presentation == .compactBar)

        // Subsequent tick does not fire orphaned repeat movement
        let postWakeTick = machine.tick(at: 11.000)
        #expect(postWakeTick.isEmpty)
        #expect(machine.focusedNodeID == "tile.steam")
    }
}
