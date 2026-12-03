import Foundation

public enum TriggerEngineOutput: Equatable, Sendable {
    case trigger(TriggerEvent)
    case scheduleTimer(deadline: TimeInterval)
    case cancelTimers
}

public struct TriggerEngine: Sendable {
    private static let timingEpsilon: TimeInterval = 1e-6

    private struct GuideHoldState: Sendable {
        var pressStart: TimeInterval
        var primarySource: InputSource
        var controllerID: ControllerID
        var sourceControllerIDs: Set<ControllerID>
        var longPressFired: Bool
    }

    private struct ChordHoldState: Sendable {
        var holdStart: TimeInterval
        var firedForCurrentHold: Bool
    }

    public var fallbackChordPreset: FallbackChordPreset {
        didSet {
            if fallbackChordPreset != oldValue {
                chordStateByController.removeAll()
            }
        }
    }

    public private(set) var activeControllerID: ControllerID?
    public let guideLongPressThreshold: TimeInterval
    public let fallbackChordHoldThreshold: TimeInterval

    private var deduplicator: GuideDeduplicator
    private var guideHold: GuideHoldState?
    private var pressedButtonsByController: [ControllerID: Set<ChordButton>] = [:]
    private var chordStateByController: [ControllerID: ChordHoldState] = [:]

    public var nextDeadline: TimeInterval? {
        var earliest: TimeInterval?

        if let guideHold, !guideHold.longPressFired {
            earliest = guideHold.pressStart + guideLongPressThreshold
        }

        for state in chordStateByController.values where !state.firedForCurrentHold {
            let chordDeadline = state.holdStart + fallbackChordHoldThreshold
            if let current = earliest {
                earliest = min(current, chordDeadline)
            } else {
                earliest = chordDeadline
            }
        }

        return earliest
    }

    public init(
        fallbackChordPreset: FallbackChordPreset = .defaultPreset,
        guideLongPressThreshold: TimeInterval = 0.500,
        fallbackChordHoldThreshold: TimeInterval = 0.250,
        deduplicationWindow: TimeInterval = 0.050
    ) {
        self.fallbackChordPreset = fallbackChordPreset
        self.guideLongPressThreshold = guideLongPressThreshold
        self.fallbackChordHoldThreshold = fallbackChordHoldThreshold
        self.deduplicator = GuideDeduplicator(deduplicationWindow: deduplicationWindow)
    }

    @discardableResult
    public mutating func setFallbackChordPreset(_ preset: FallbackChordPreset) -> [TriggerEngineOutput] {
        let previousDeadline = nextDeadline
        fallbackChordPreset = preset
        chordStateByController.removeAll()
        return timerTransitionOutputs(from: previousDeadline, to: nextDeadline)
    }

    public mutating func handle(
        _ signal: RawInputSignal,
        at now: TimeInterval,
        wallDate: Date = Date(),
        controllerNameResolver: (ControllerID) -> String = { $0.rawValue }
    ) -> [TriggerEngineOutput] {
        let previousDeadline = nextDeadline
        var outputs: [TriggerEngineOutput] = []

        switch signal {
        case .guideButtonChanged(let controllerID, let isPressed, let source, _):
            let decision = deduplicator.ingest(
                controllerID: controllerID,
                isPressed: isPressed,
                source: source,
                at: now
            )

            switch decision {
            case .pressed(let resolvedSource, let resolvedControllerID):
                guideHold = GuideHoldState(
                    pressStart: now,
                    primarySource: resolvedSource,
                    controllerID: resolvedControllerID,
                    sourceControllerIDs: [resolvedControllerID],
                    longPressFired: false
                )
                activeControllerID = resolvedControllerID

            case .controllerIDHint(let preferredControllerID):
                if var hold = guideHold {
                    hold.controllerID = preferredControllerID
                    hold.sourceControllerIDs.insert(preferredControllerID)
                    guideHold = hold
                    activeControllerID = preferredControllerID
                }

            case .released:
                if let hold = guideHold {
                    guideHold = nil
                    if !hold.longPressFired {
                        let elapsed = max(0.0, now - hold.pressStart)
                        let holdDurationMs = Int((elapsed * 1000.0).rounded())
                        let kind: TriggerKind = elapsed < guideLongPressThreshold - Self.timingEpsilon
                            ? .guideShortPress
                            : .guideLongPress
                        let event = TriggerEvent(
                            kind: kind,
                            source: hold.primarySource,
                            controllerID: hold.controllerID,
                            controllerName: controllerNameResolver(hold.controllerID),
                            timestamp: wallDate,
                            holdDurationMs: holdDurationMs
                        )
                        outputs.append(.trigger(event))
                    }
                }

            case .ignored:
                break
            }

            outputs.append(contentsOf: timerTransitionOutputs(from: previousDeadline, to: nextDeadline))

        case .chordButtonChanged(let controllerID, let button, let isPressed):
            var pressedSet = pressedButtonsByController[controllerID] ?? []
            if isPressed {
                pressedSet.insert(button)
                pressedButtonsByController[controllerID] = pressedSet
            } else {
                pressedSet.remove(button)
                if pressedSet.isEmpty {
                    pressedButtonsByController.removeValue(forKey: controllerID)
                } else {
                    pressedButtonsByController[controllerID] = pressedSet
                }
            }

            let requiredButtons = fallbackChordPreset.requiredButtons
            if fallbackChordPreset == .disabled || requiredButtons.isEmpty {
                chordStateByController.removeValue(forKey: controllerID)
            } else if requiredButtons.isSubset(of: pressedSet) {
                if chordStateByController[controllerID] == nil {
                    chordStateByController[controllerID] = ChordHoldState(
                        holdStart: now,
                        firedForCurrentHold: false
                    )
                }
            } else {
                chordStateByController.removeValue(forKey: controllerID)
            }

            outputs.append(contentsOf: timerTransitionOutputs(from: previousDeadline, to: nextDeadline))

        case .controllerDisconnected(let controllerID):
            pressedButtonsByController.removeValue(forKey: controllerID)
            chordStateByController.removeValue(forKey: controllerID)

            if let hold = guideHold,
               hold.controllerID == controllerID || hold.sourceControllerIDs.contains(controllerID) {
                guideHold = nil
                deduplicator.reset()
            }

            if activeControllerID == controllerID {
                activeControllerID = nil
            }

            outputs.append(contentsOf: timerTransitionOutputs(from: previousDeadline, to: nextDeadline))

        case .systemDidWake:
            pressedButtonsByController.removeAll()
            chordStateByController.removeAll()
            guideHold = nil
            deduplicator.reset()
            outputs.append(.cancelTimers)
        }

        return outputs
    }

    public mutating func tick(
        at now: TimeInterval,
        wallDate: Date = Date(),
        controllerNameResolver: (ControllerID) -> String = { $0.rawValue }
    ) -> [TriggerEngineOutput] {
        let previousDeadline = nextDeadline
        var outputs: [TriggerEngineOutput] = []

        if var hold = guideHold, !hold.longPressFired {
            let elapsed = now - hold.pressStart
            if elapsed >= guideLongPressThreshold - Self.timingEpsilon {
                hold.longPressFired = true
                guideHold = hold
                let holdDurationMs = Int((max(0.0, elapsed) * 1000.0).rounded())
                let event = TriggerEvent(
                    kind: .guideLongPress,
                    source: hold.primarySource,
                    controllerID: hold.controllerID,
                    controllerName: controllerNameResolver(hold.controllerID),
                    timestamp: wallDate,
                    holdDurationMs: holdDurationMs
                )
                outputs.append(.trigger(event))
            }
        }

        let readyChordControllers = chordStateByController
            .filter { _, state in
                !state.firedForCurrentHold && (now - state.holdStart >= fallbackChordHoldThreshold - Self.timingEpsilon)
            }
            .sorted { lhs, rhs in
                if lhs.value.holdStart != rhs.value.holdStart {
                    return lhs.value.holdStart < rhs.value.holdStart
                }
                return lhs.key.rawValue < rhs.key.rawValue
            }

        for (controllerID, var state) in readyChordControllers {
            let elapsed = max(0.0, now - state.holdStart)
            state.firedForCurrentHold = true
            chordStateByController[controllerID] = state
            activeControllerID = controllerID

            let holdDurationMs = Int((elapsed * 1000.0).rounded())
            let event = TriggerEvent(
                kind: .fallbackChord(fallbackChordPreset),
                source: .gcController,
                controllerID: controllerID,
                controllerName: controllerNameResolver(controllerID),
                timestamp: wallDate,
                holdDurationMs: holdDurationMs
            )
            outputs.append(.trigger(event))
        }

        if let updatedDeadline = nextDeadline {
            if previousDeadline == nil || abs(updatedDeadline - previousDeadline!) > Self.timingEpsilon {
                outputs.append(.scheduleTimer(deadline: updatedDeadline))
            }
        }

        return outputs
    }

    private func timerTransitionOutputs(
        from previousDeadline: TimeInterval?,
        to updatedDeadline: TimeInterval?
    ) -> [TriggerEngineOutput] {
        switch (previousDeadline, updatedDeadline) {
        case (.some, .none):
            return [.cancelTimers]
        case (.none, .some(let deadline)):
            return [.scheduleTimer(deadline: deadline)]
        case (.some(let old), .some(let new)):
            if abs(old - new) > Self.timingEpsilon {
                return [.scheduleTimer(deadline: new)]
            }
            return []
        case (.none, .none):
            return []
        }
    }
}
