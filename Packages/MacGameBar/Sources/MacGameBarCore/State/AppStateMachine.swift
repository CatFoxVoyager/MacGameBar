import Foundation

public struct AppStateMachine: Sendable {
    public private(set) var presentation: OverlayPresentation
    public private(set) var modal: OverlayModal
    public private(set) var navigationEngine: FocusNavigationEngine
    public let drainDuration: TimeInterval
    public let timingEpsilon: TimeInterval
    public var longPressOpensFullScreenHub: Bool
    public var defaultSummonPresentation: OverlayPresentation
    public private(set) var drainUntil: TimeInterval?

    public var focusedNodeID: FocusNodeID? {
        navigationEngine.focusedNodeID
    }

    public var activeGlyphPrompts: [XboxGlyphPrompt] {
        navigationEngine.activeGlyphPrompts(for: presentation, modal: modal)
    }

    public var nextDeadline: TimeInterval? {
        switch (drainUntil, navigationEngine.nextRepeatDeadline) {
        case (.some(let drain), .some(let repeatDeadline)):
            return min(drain, repeatDeadline)
        case (.some(let drain), .none):
            return drain
        case (.none, .some(let repeatDeadline)):
            return repeatDeadline
        case (.none, .none):
            return nil
        }
    }

    public init(
        graph: FocusGraph = .empty,
        navigationEngine: FocusNavigationEngine? = nil,
        drainDuration: TimeInterval = 0.120,
        timingEpsilon: TimeInterval = 1e-6,
        longPressOpensFullScreenHub: Bool = false,
        defaultSummonPresentation: OverlayPresentation = .compactBar
    ) {
        self.presentation = .hidden
        self.modal = .none
        self.navigationEngine = navigationEngine ?? FocusNavigationEngine(graph: graph, timingEpsilon: timingEpsilon)
        self.drainDuration = drainDuration
        self.timingEpsilon = timingEpsilon
        self.longPressOpensFullScreenHub = longPressOpensFullScreenHub
        self.defaultSummonPresentation = defaultSummonPresentation.isVisible ? defaultSummonPresentation : .compactBar
        self.drainUntil = nil
    }

    public func isInputDraining(at now: TimeInterval) -> Bool {
        guard let drainUntil else {
            return false
        }
        return now < drainUntil - timingEpsilon
    }

    public mutating func setRootGraph(_ graph: FocusGraph, preservingFocus: Bool = true) {
        navigationEngine.setGraph(graph, preservingFocus: preservingFocus)
    }

    @discardableResult
    public mutating func handleTrigger(
        _ event: TriggerEvent,
        at now: TimeInterval,
        activeXboxStream: XboxActiveStreamSession? = nil,
        hasActiveGameSession: Bool = false,
        fallbackChordEnabled: Bool = true
    ) -> [AppEffect] {
        switch GuideArbitrationPolicy.decide(
            triggerKind: event.kind,
            overlayPresentation: presentation,
            activeXboxStream: activeXboxStream,
            hasActiveGameSession: hasActiveGameSession,
            fallbackChordEnabled: fallbackChordEnabled
        ) {
        case .dismissOverlay:
            return dismissOverlay(at: now)
        case .passThroughToXboxStream:
            return []
        case .summonOverlay:
            let target: OverlayPresentation
            if event.kind == .guideLongPress && longPressOpensFullScreenHub {
                target = .fullScreenHub
            } else {
                target = defaultSummonPresentation.isVisible ? defaultSummonPresentation : .compactBar
            }
            return showOverlay(target, at: now)
        }
    }

    @discardableResult
    public mutating func showOverlay(
        _ target: OverlayPresentation = .compactBar,
        at now: TimeInterval
    ) -> [AppEffect] {
        guard target.isVisible else {
            return dismissOverlay(at: now)
        }

        let previousDeadline = nextDeadline
        let wasVisible = presentation.isVisible
        presentation = target
        navigationEngine.resetHeldInputs()
        drainUntil = now + drainDuration

        var effects: [AppEffect] = []
        if !wasVisible {
            effects.append(.presentOverlay(target))
            effects.append(.setNavigationForwarding(true))
            effects.append(.playFeedback(.modalOpen))
        } else {
            effects.append(.presentOverlay(target))
            effects.append(.playFeedback(.focusMove))
        }
        effects.append(contentsOf: timerTransitionEffects(from: previousDeadline, to: nextDeadline))
        return effects
    }

    @discardableResult
    public mutating func dismissOverlay(at now: TimeInterval) -> [AppEffect] {
        guard presentation.isVisible else {
            return []
        }

        let previousDeadline = nextDeadline
        var effects: [AppEffect] = []

        if case .confirmation(let modalState) = modal {
            modal = .none
            navigationEngine.popModal()
            effects.append(.cancelModal(modalID: modalState.id))
        }

        presentation = .hidden
        navigationEngine.resetHeldInputs()
        drainUntil = now + drainDuration

        effects.append(.setNavigationForwarding(false))
        effects.append(.dismissOverlay)
        effects.append(.playFeedback(.modalClose))
        effects.append(contentsOf: timerTransitionEffects(from: previousDeadline, to: nextDeadline))
        return effects
    }

    @discardableResult
    public mutating func presentConfirmationModal(
        _ modalState: ConfirmationModalState,
        at now: TimeInterval
    ) -> [AppEffect] {
        guard presentation.isVisible else {
            return []
        }

        let previousDeadline = nextDeadline
        if modal.isPresented {
            navigationEngine.popModal()
        }

        let modalGraph = FocusGraph(
            zones: [
                FocusZone(
                    id: "modal.\(modalState.id)",
                    title: modalState.title,
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(
                            id: modalState.cancelNodeID,
                            title: modalState.cancelLabel,
                            isEnabled: true,
                            contextualPrompts: [
                                XboxGlyphPrompt(button: .a, label: modalState.cancelLabel, isEmphasized: true)
                            ]
                        ),
                        FocusNode(
                            id: modalState.confirmNodeID,
                            title: modalState.confirmLabel,
                            isEnabled: true,
                            contextualPrompts: [
                                XboxGlyphPrompt(button: .a, label: modalState.confirmLabel, isEmphasized: true)
                            ]
                        )
                    ]
                )
            ],
            initialFocusID: modalState.cancelNodeID
        )

        modal = .confirmation(modalState)
        navigationEngine.pushModal(graph: modalGraph, initialFocusID: modalState.cancelNodeID)

        var effects: [AppEffect] = [.playFeedback(.modalOpen)]
        effects.append(contentsOf: timerTransitionEffects(from: previousDeadline, to: nextDeadline))
        return effects
    }

    @discardableResult
    public mutating func handleNavigation(
        _ signal: NavigationInputSignal,
        at now: TimeInterval
    ) -> [AppEffect] {
        let previousDeadline = nextDeadline

        if case .resetAllInputs = signal {
            navigationEngine.resetHeldInputs()
            return timerTransitionEffects(from: previousDeadline, to: nextDeadline)
        }

        guard presentation.isVisible else {
            return []
        }

        if isInputDraining(at: now) {
            return []
        }

        if drainUntil != nil {
            drainUntil = nil
        }

        let step = navigationEngine.handle(signal, at: now)
        var effects = mapStepToEffects(step, at: now)
        effects.append(contentsOf: timerTransitionEffects(from: previousDeadline, to: nextDeadline))
        return effects
    }

    @discardableResult
    public mutating func tick(at now: TimeInterval) -> [AppEffect] {
        let previousDeadline = nextDeadline
        var effects: [AppEffect] = []

        if let currentDrainUntil = drainUntil, now >= currentDrainUntil - timingEpsilon {
            drainUntil = nil
        }

        if presentation.isVisible && !isInputDraining(at: now) {
            let step = navigationEngine.tick(at: now)
            if !step.commands.isEmpty {
                if step.focusChanged {
                    effects.append(.playFeedback(.focusMove))
                } else if step.hitBoundary {
                    effects.append(.playFeedback(.boundaryBump))
                }
            }
        }

        effects.append(contentsOf: timerTransitionEffects(from: previousDeadline, to: nextDeadline))
        return effects
    }

    @discardableResult
    public mutating func handleSystemWakeOrDisconnect(at now: TimeInterval) -> [AppEffect] {
        let previousDeadline = nextDeadline
        navigationEngine.resetHeldInputs()
        if let currentDrainUntil = drainUntil, now >= currentDrainUntil - timingEpsilon {
            drainUntil = nil
        }
        return timerTransitionEffects(from: previousDeadline, to: nextDeadline)
    }

    // MARK: - Private Helpers

    private mutating func mapStepToEffects(
        _ step: FocusNavigationStepResult,
        at now: TimeInterval
    ) -> [AppEffect] {
        var effects: [AppEffect] = []

        let hasMovementCommand = step.commands.contains { command in
            switch command {
            case .move, .previousSection, .nextSection:
                return true
            case .confirm, .back, .secondaryAction, .expandToggle:
                return false
            }
        }

        if hasMovementCommand {
            if step.focusChanged {
                effects.append(.playFeedback(.focusMove))
            } else if step.hitBoundary {
                effects.append(.playFeedback(.boundaryBump))
            }
        } else if step.hitBoundary {
            effects.append(.playFeedback(.boundaryBump))
        }

        for command in step.commands {
            switch command {
            case .move, .previousSection, .nextSection:
                break

            case .confirm:
                if case .confirmation(let modalState) = modal {
                    let currentFocus = focusedNodeID
                    modal = .none
                    navigationEngine.popModal()
                    if currentFocus == modalState.confirmNodeID {
                        effects.append(.confirmModal(modalID: modalState.id, sourceNodeID: modalState.sourceNodeID))
                        effects.append(.playFeedback(.confirm))
                    } else {
                        effects.append(.cancelModal(modalID: modalState.id))
                        effects.append(.playFeedback(.back))
                    }
                } else if let nodeID = focusedNodeID {
                    effects.append(.activateNode(nodeID: nodeID, button: .a))
                    effects.append(.playFeedback(.confirm))
                }

            case .back:
                if case .confirmation(let modalState) = modal {
                    modal = .none
                    navigationEngine.popModal()
                    effects.append(.cancelModal(modalID: modalState.id))
                    effects.append(.playFeedback(.back))
                } else if presentation == .fullScreenHub {
                    presentation = .compactBar
                    effects.append(.presentOverlay(.compactBar))
                    effects.append(.playFeedback(.back))
                } else if presentation == .compactBar && defaultSummonPresentation == .ultraCompactStrip {
                    presentation = .ultraCompactStrip
                    effects.append(.presentOverlay(.ultraCompactStrip))
                    effects.append(.playFeedback(.back))
                } else if presentation == .compactBar || presentation == .ultraCompactStrip {
                    presentation = .hidden
                    navigationEngine.resetHeldInputs()
                    drainUntil = now + drainDuration
                    effects.append(.setNavigationForwarding(false))
                    effects.append(.dismissOverlay)
                    effects.append(.playFeedback(.modalClose))
                }

            case .secondaryAction:
                if case .none = modal, let nodeID = focusedNodeID {
                    effects.append(.activateNode(nodeID: nodeID, button: .x))
                    effects.append(.playFeedback(.confirm))
                }

            case .expandToggle:
                if case .none = modal {
                    let toggled: OverlayPresentation
                    switch presentation {
                    case .ultraCompactStrip:
                        toggled = .compactBar
                    case .compactBar:
                        toggled = .fullScreenHub
                    case .fullScreenHub:
                        toggled = defaultSummonPresentation.isVisible ? defaultSummonPresentation : .compactBar
                    case .hidden:
                        toggled = defaultSummonPresentation.isVisible ? defaultSummonPresentation : .compactBar
                    }
                    presentation = toggled
                    effects.append(.presentOverlay(toggled))
                    effects.append(.playFeedback(.focusMove))
                }
            }
        }

        return effects
    }

    private func timerTransitionEffects(
        from previousDeadline: TimeInterval?,
        to updatedDeadline: TimeInterval?
    ) -> [AppEffect] {
        switch (previousDeadline, updatedDeadline) {
        case (.some, .none):
            return [.cancelTimers]
        case (.none, .some(let deadline)):
            return [.scheduleTimer(deadline: deadline)]
        case (.some(let old), .some(let new)):
            if abs(old - new) > timingEpsilon {
                return [.scheduleTimer(deadline: new)]
            }
            return []
        case (.none, .none):
            return []
        }
    }
}
