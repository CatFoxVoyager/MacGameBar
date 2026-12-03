import Foundation

public struct FocusNavigationStepResult: Equatable, Sendable {
    public let commands: [NavigationCommand]
    public let focusChanged: Bool
    public let hitBoundary: Bool
    public let focusedNodeID: FocusNodeID?
    public let nextDeadline: TimeInterval?

    public init(
        commands: [NavigationCommand] = [],
        focusChanged: Bool = false,
        hitBoundary: Bool = false,
        focusedNodeID: FocusNodeID? = nil,
        nextDeadline: TimeInterval? = nil
    ) {
        self.commands = commands
        self.focusChanged = focusChanged
        self.hitBoundary = hitBoundary
        self.focusedNodeID = focusedNodeID
        self.nextDeadline = nextDeadline
    }
}

public struct FocusNavigationEngine: Sendable {
    private struct ModalFrame: Equatable, Sendable {
        let graph: FocusGraph
        let savedFocusID: FocusNodeID?
        let savedZoneIndex: Int
        let savedPreferredGridColumn: Int
    }

    public let radialDeadzone: Double
    public let releaseDeadzone: Double
    public let cardinalLockHalfAngleDegrees: Double
    public let initialRepeatDelay: TimeInterval
    public let repeatInterval: TimeInterval
    public let timingEpsilon: TimeInterval

    public private(set) var graph: FocusGraph
    public private(set) var focusedNodeID: FocusNodeID?
    public private(set) var activeZoneIndex: Int
    public private(set) var preferredGridColumn: Int
    public private(set) var nextRepeatDeadline: TimeInterval?

    private var modalStack: [ModalFrame] = []
    private var activeDPadDirection: NavigationDirection?
    private var activeStickDirection: NavigationDirection?
    private var heldRepeatDirection: NavigationDirection?
    private var pressedButtonsByController: [ControllerID: Set<NavigationButton>] = [:]

    public var isModalActive: Bool {
        !modalStack.isEmpty
    }

    public var activeGraph: FocusGraph {
        modalStack.last?.graph ?? graph
    }

    private var effectiveDirection: NavigationDirection? {
        activeDPadDirection ?? activeStickDirection
    }

    public init(
        graph: FocusGraph = .empty,
        radialDeadzone: Double = 0.18,
        releaseDeadzone: Double = 0.14,
        cardinalLockHalfAngleDegrees: Double = 32.0,
        initialRepeatDelay: TimeInterval = 0.400,
        repeatInterval: TimeInterval = 0.100,
        timingEpsilon: TimeInterval = 1e-6
    ) {
        self.radialDeadzone = radialDeadzone
        self.releaseDeadzone = min(releaseDeadzone, radialDeadzone)
        self.cardinalLockHalfAngleDegrees = min(max(cardinalLockHalfAngleDegrees, 1.0), 44.0)
        self.initialRepeatDelay = initialRepeatDelay
        self.repeatInterval = repeatInterval
        self.timingEpsilon = timingEpsilon
        self.graph = graph
        self.focusedNodeID = nil
        self.activeZoneIndex = 0
        self.preferredGridColumn = 0
        self.nextRepeatDeadline = nil
        resolveInitialFocus(in: graph, preferredNodeID: graph.initialFocusID)
    }

    public mutating func setGraph(_ newGraph: FocusGraph, preservingFocus: Bool = true) {
        graph = newGraph
        guard !isModalActive else {
            return
        }
        let candidate = preservingFocus ? focusedNodeID : nil
        resolveInitialFocus(in: newGraph, preferredNodeID: candidate ?? newGraph.initialFocusID)
    }

    public mutating func pushModal(graph modalGraph: FocusGraph, initialFocusID: FocusNodeID? = nil) {
        let frame = ModalFrame(
            graph: modalGraph,
            savedFocusID: focusedNodeID,
            savedZoneIndex: activeZoneIndex,
            savedPreferredGridColumn: preferredGridColumn
        )
        modalStack.append(frame)
        resetHeldInputs()
        resolveInitialFocus(in: modalGraph, preferredNodeID: initialFocusID ?? modalGraph.initialFocusID)
    }

    @discardableResult
    public mutating func popModal() -> Bool {
        guard let frame = modalStack.popLast() else {
            return false
        }
        resetHeldInputs()
        let restoredGraph = activeGraph
        if let savedID = frame.savedFocusID, restoredGraph.isNodeEnabled(savedID) {
            focusedNodeID = savedID
            activeZoneIndex = restoredGraph.zoneIndex(for: savedID) ?? frame.savedZoneIndex
            preferredGridColumn = frame.savedPreferredGridColumn
        } else {
            resolveInitialFocus(in: restoredGraph, preferredNodeID: restoredGraph.initialFocusID)
        }
        return true
    }

    public mutating func resetHeldInputs() {
        activeDPadDirection = nil
        activeStickDirection = nil
        heldRepeatDirection = nil
        nextRepeatDeadline = nil
        pressedButtonsByController.removeAll()
    }

    public mutating func handle(
        _ signal: NavigationInputSignal,
        at now: TimeInterval
    ) -> FocusNavigationStepResult {
        switch signal {
        case .resetAllInputs:
            resetHeldInputs()
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )

        case .dpadChanged(_, let direction):
            activeDPadDirection = direction
            return reconcileDirectionalState(at: now)

        case .leftStickChanged(_, let x, let y):
            activeStickDirection = evaluateStickDirection(x: x, y: y)
            return reconcileDirectionalState(at: now)

        case .buttonChanged(let controllerID, let button, let isPressed):
            return handleButtonChange(controllerID: controllerID, button: button, isPressed: isPressed)
        }
    }

    public mutating func tick(at now: TimeInterval) -> FocusNavigationStepResult {
        guard let direction = heldRepeatDirection,
              let deadline = nextRepeatDeadline,
              now >= deadline - timingEpsilon else {
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        let moveOutcome = performMove(direction)
        nextRepeatDeadline = now + repeatInterval

        return FocusNavigationStepResult(
            commands: [.move(direction)],
            focusChanged: moveOutcome.focusChanged,
            hitBoundary: moveOutcome.hitBoundary,
            focusedNodeID: focusedNodeID,
            nextDeadline: nextRepeatDeadline
        )
    }

    public func activeGlyphPrompts(
        for presentation: OverlayPresentation,
        modal: OverlayModal
    ) -> [XboxGlyphPrompt] {
        guard presentation.isVisible else {
            return []
        }

        switch modal {
        case .confirmation(let modalState):
            let primaryLabel: String
            if focusedNodeID == modalState.confirmNodeID {
                primaryLabel = modalState.confirmLabel
            } else if focusedNodeID == modalState.cancelNodeID {
                primaryLabel = "Select"
            } else {
                primaryLabel = modalState.confirmLabel
            }
            return [
                XboxGlyphPrompt(button: .a, label: primaryLabel, isEmphasized: true),
                XboxGlyphPrompt(button: .b, label: modalState.cancelLabel, isEmphasized: false)
            ]

        case .none:
            var prompts: [XboxGlyphPrompt] = []
            if let focusedNodeID,
               let node = activeGraph.node(for: focusedNodeID),
               !node.contextualPrompts.isEmpty {
                prompts.append(contentsOf: node.contextualPrompts)
            } else if !activeGraph.defaultPrompts.isEmpty {
                prompts.append(contentsOf: activeGraph.defaultPrompts)
            } else {
                prompts.append(XboxGlyphPrompt(button: .a, label: "Select", isEmphasized: true))
            }

            if !prompts.contains(where: { $0.button == .y }) {
                let expandLabel: String
                switch presentation {
                case .ultraCompactStrip:
                    expandLabel = "Dashboard"
                case .compactBar:
                    expandLabel = "Expand Hub"
                case .fullScreenHub:
                    expandLabel = "Compact Bar"
                case .hidden:
                    expandLabel = "Expand"
                }
                prompts.append(XboxGlyphPrompt(button: .y, label: expandLabel, isEmphasized: false))
            }

            if !prompts.contains(where: { $0.button == .b }) {
                let backLabel: String
                switch presentation {
                case .ultraCompactStrip, .compactBar:
                    backLabel = "Close"
                case .fullScreenHub, .hidden:
                    backLabel = "Back"
                }
                prompts.append(XboxGlyphPrompt(button: .b, label: backLabel, isEmphasized: false))
            }

            return prompts
        }
    }

    // MARK: - Private Helpers

    private mutating func resolveInitialFocus(in targetGraph: FocusGraph, preferredNodeID: FocusNodeID?) {
        let resolvedID: FocusNodeID?
        if let preferredNodeID, targetGraph.isNodeEnabled(preferredNodeID) {
            resolvedID = preferredNodeID
        } else if let initialID = targetGraph.initialFocusID, targetGraph.isNodeEnabled(initialID) {
            resolvedID = initialID
        } else {
            resolvedID = targetGraph.firstEnabledNodeID()
        }

        focusedNodeID = resolvedID
        if let resolvedID, let location = locate(resolvedID, in: targetGraph) {
            activeZoneIndex = location.zoneIndex
            preferredGridColumn = columnFor(nodeIndex: location.nodeIndex, layout: targetGraph.zones[location.zoneIndex].layout)
        } else {
            activeZoneIndex = 0
            preferredGridColumn = 0
        }
    }

    private func evaluateStickDirection(x: Double, y: Double) -> NavigationDirection? {
        let magnitude = hypot(x, y)

        if activeStickDirection == nil {
            guard magnitude > radialDeadzone else {
                return nil
            }
        } else {
            guard magnitude > releaseDeadzone else {
                return nil
            }
        }

        return quantizeCardinalDirection(x: x, y: y)
    }

    private func quantizeCardinalDirection(x: Double, y: Double) -> NavigationDirection? {
        let angleDegrees = atan2(y, x) * 180.0 / .pi
        let halfAngle = cardinalLockHalfAngleDegrees

        if abs(angleDegrees) <= halfAngle {
            return .right
        }
        if abs(angleDegrees - 90.0) <= halfAngle {
            return .up
        }
        if abs(angleDegrees) >= 180.0 - halfAngle {
            return .left
        }
        if abs(angleDegrees + 90.0) <= halfAngle {
            return .down
        }
        return nil
    }

    private mutating func reconcileDirectionalState(at now: TimeInterval) -> FocusNavigationStepResult {
        guard let direction = effectiveDirection else {
            heldRepeatDirection = nil
            nextRepeatDeadline = nil
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nil
            )
        }

        if heldRepeatDirection == direction {
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        heldRepeatDirection = direction
        nextRepeatDeadline = now + initialRepeatDelay
        let moveOutcome = performMove(direction)

        return FocusNavigationStepResult(
            commands: [.move(direction)],
            focusChanged: moveOutcome.focusChanged,
            hitBoundary: moveOutcome.hitBoundary,
            focusedNodeID: focusedNodeID,
            nextDeadline: nextRepeatDeadline
        )
    }

    private mutating func handleButtonChange(
        controllerID: ControllerID,
        button: NavigationButton,
        isPressed: Bool
    ) -> FocusNavigationStepResult {
        var pressedSet = pressedButtonsByController[controllerID] ?? []

        if !isPressed {
            pressedSet.remove(button)
            if pressedSet.isEmpty {
                pressedButtonsByController.removeValue(forKey: controllerID)
            } else {
                pressedButtonsByController[controllerID] = pressedSet
            }
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        if pressedSet.contains(button) {
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        pressedSet.insert(button)
        pressedButtonsByController[controllerID] = pressedSet

        switch button {
        case .a:
            return FocusNavigationStepResult(
                commands: [.confirm],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        case .b:
            return FocusNavigationStepResult(
                commands: [.back],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        case .x:
            return FocusNavigationStepResult(
                commands: [.secondaryAction],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        case .y:
            return FocusNavigationStepResult(
                commands: [.expandToggle],
                focusChanged: false,
                hitBoundary: false,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        case .lb:
            return cycleZone(delta: -1, command: .previousSection)
        case .rb:
            return cycleZone(delta: 1, command: .nextSection)
        }
    }

    private mutating func cycleZone(delta: Int, command: NavigationCommand) -> FocusNavigationStepResult {
        if isModalActive {
            return FocusNavigationStepResult(
                commands: [],
                focusChanged: false,
                hitBoundary: true,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        let currentGraph = activeGraph
        let enabledZoneIndices = currentGraph.zones.indices.filter { index in
            currentGraph.firstEnabledNodeID(inZoneIndex: index) != nil
        }

        guard enabledZoneIndices.count > 1 else {
            return FocusNavigationStepResult(
                commands: [command],
                focusChanged: false,
                hitBoundary: true,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        let currentPosition = enabledZoneIndices.firstIndex(of: activeZoneIndex) ?? 0
        let count = enabledZoneIndices.count
        let nextPosition = (currentPosition + delta + count) % count
        let targetZoneIndex = enabledZoneIndices[nextPosition]

        guard let targetNodeID = currentGraph.firstEnabledNodeID(inZoneIndex: targetZoneIndex),
              let location = locate(targetNodeID, in: currentGraph) else {
            return FocusNavigationStepResult(
                commands: [command],
                focusChanged: false,
                hitBoundary: true,
                focusedNodeID: focusedNodeID,
                nextDeadline: nextRepeatDeadline
            )
        }

        let didChange = focusedNodeID != targetNodeID
        focusedNodeID = targetNodeID
        activeZoneIndex = targetZoneIndex
        preferredGridColumn = columnFor(nodeIndex: location.nodeIndex, layout: currentGraph.zones[targetZoneIndex].layout)

        return FocusNavigationStepResult(
            commands: [command],
            focusChanged: didChange,
            hitBoundary: !didChange,
            focusedNodeID: focusedNodeID,
            nextDeadline: nextRepeatDeadline
        )
    }

    private mutating func performMove(_ direction: NavigationDirection) -> (focusChanged: Bool, hitBoundary: Bool) {
        let currentGraph = activeGraph
        if focusedNodeID == nil || !currentGraph.isNodeEnabled(focusedNodeID!) {
            resolveInitialFocus(in: currentGraph, preferredNodeID: currentGraph.initialFocusID)
            if focusedNodeID != nil {
                return (focusChanged: true, hitBoundary: false)
            }
            return (focusChanged: false, hitBoundary: true)
        }

        guard let currentID = focusedNodeID,
              let location = locate(currentID, in: currentGraph) else {
            return (focusChanged: false, hitBoundary: true)
        }

        let zone = currentGraph.zones[location.zoneIndex]
        switch zone.layout {
        case .horizontalStrip:
            return moveInHorizontalStrip(
                direction: direction,
                zoneIndex: location.zoneIndex,
                nodeIndex: location.nodeIndex,
                in: currentGraph
            )

        case .verticalList:
            return moveInVerticalList(
                direction: direction,
                zoneIndex: location.zoneIndex,
                nodeIndex: location.nodeIndex,
                in: currentGraph
            )

        case .grid(let rawColumns):
            return moveInGrid(
                direction: direction,
                columns: max(1, rawColumns),
                zoneIndex: location.zoneIndex,
                nodeIndex: location.nodeIndex,
                in: currentGraph
            )
        }
    }

    private mutating func moveInHorizontalStrip(
        direction: NavigationDirection,
        zoneIndex: Int,
        nodeIndex: Int,
        in currentGraph: FocusGraph
    ) -> (focusChanged: Bool, hitBoundary: Bool) {
        let nodes = currentGraph.zones[zoneIndex].nodes
        switch direction {
        case .left:
            if let nextIndex = nearestEnabledIndex(in: nodes, from: nodeIndex, step: -1) {
                focusedNodeID = nodes[nextIndex].id
                activeZoneIndex = zoneIndex
                preferredGridColumn = nextIndex
                return (true, false)
            }
            return (false, true)

        case .right:
            if let nextIndex = nearestEnabledIndex(in: nodes, from: nodeIndex, step: 1) {
                focusedNodeID = nodes[nextIndex].id
                activeZoneIndex = zoneIndex
                preferredGridColumn = nextIndex
                return (true, false)
            }
            return (false, true)

        case .up:
            return moveAcrossZones(from: zoneIndex, direction: .up, in: currentGraph)

        case .down:
            return moveAcrossZones(from: zoneIndex, direction: .down, in: currentGraph)
        }
    }

    private mutating func moveInVerticalList(
        direction: NavigationDirection,
        zoneIndex: Int,
        nodeIndex: Int,
        in currentGraph: FocusGraph
    ) -> (focusChanged: Bool, hitBoundary: Bool) {
        let nodes = currentGraph.zones[zoneIndex].nodes
        switch direction {
        case .up:
            if let nextIndex = nearestEnabledIndex(in: nodes, from: nodeIndex, step: -1) {
                focusedNodeID = nodes[nextIndex].id
                activeZoneIndex = zoneIndex
                return (true, false)
            }
            return moveAcrossZones(from: zoneIndex, direction: .up, in: currentGraph)

        case .down:
            if let nextIndex = nearestEnabledIndex(in: nodes, from: nodeIndex, step: 1) {
                focusedNodeID = nodes[nextIndex].id
                activeZoneIndex = zoneIndex
                return (true, false)
            }
            return moveAcrossZones(from: zoneIndex, direction: .down, in: currentGraph)

        case .left, .right:
            return (false, true)
        }
    }

    private mutating func moveInGrid(
        direction: NavigationDirection,
        columns: Int,
        zoneIndex: Int,
        nodeIndex: Int,
        in currentGraph: FocusGraph
    ) -> (focusChanged: Bool, hitBoundary: Bool) {
        let nodes = currentGraph.zones[zoneIndex].nodes
        let row = nodeIndex / columns
        let col = nodeIndex % columns
        let rowStart = row * columns
        let rowEnd = min(rowStart + columns - 1, nodes.count - 1)
        let totalRows = (nodes.count + columns - 1) / columns

        switch direction {
        case .left:
            if col > 0 {
                for candidateCol in stride(from: col - 1, through: 0, by: -1) {
                    let candidateIndex = rowStart + candidateCol
                    if nodes[candidateIndex].isEnabled {
                        focusedNodeID = nodes[candidateIndex].id
                        activeZoneIndex = zoneIndex
                        preferredGridColumn = candidateCol
                        return (true, false)
                    }
                }
            }
            return (false, true)

        case .right:
            let maxColInRow = rowEnd - rowStart
            if col < maxColInRow {
                for candidateCol in (col + 1)...maxColInRow {
                    let candidateIndex = rowStart + candidateCol
                    if nodes[candidateIndex].isEnabled {
                        focusedNodeID = nodes[candidateIndex].id
                        activeZoneIndex = zoneIndex
                        preferredGridColumn = candidateCol
                        return (true, false)
                    }
                }
            }
            return (false, true)

        case .up:
            if row > 0 {
                for targetRow in stride(from: row - 1, through: 0, by: -1) {
                    if let targetIndex = enabledIndexInGridRow(
                        targetRow,
                        columns: columns,
                        preferredColumn: preferredGridColumn,
                        nodes: nodes
                    ) {
                        focusedNodeID = nodes[targetIndex].id
                        activeZoneIndex = zoneIndex
                        return (true, false)
                    }
                }
            }
            return moveAcrossZones(from: zoneIndex, direction: .up, in: currentGraph)

        case .down:
            if row + 1 < totalRows {
                for targetRow in (row + 1)..<totalRows {
                    if let targetIndex = enabledIndexInGridRow(
                        targetRow,
                        columns: columns,
                        preferredColumn: preferredGridColumn,
                        nodes: nodes
                    ) {
                        focusedNodeID = nodes[targetIndex].id
                        activeZoneIndex = zoneIndex
                        return (true, false)
                    }
                }
            }
            return moveAcrossZones(from: zoneIndex, direction: .down, in: currentGraph)
        }
    }

    private mutating func moveAcrossZones(
        from zoneIndex: Int,
        direction: NavigationDirection,
        in currentGraph: FocusGraph
    ) -> (focusChanged: Bool, hitBoundary: Bool) {
        let step = (direction == .up) ? -1 : 1
        var candidateZone = zoneIndex + step

        while currentGraph.zones.indices.contains(candidateZone) {
            let zone = currentGraph.zones[candidateZone]
            if let landingIndex = landingNodeIndex(
                in: zone,
                preferredColumn: preferredGridColumn,
                moving: direction
            ) {
                focusedNodeID = zone.nodes[landingIndex].id
                activeZoneIndex = candidateZone
                return (true, false)
            }
            candidateZone += step
        }

        return (false, true)
    }

    private func landingNodeIndex(
        in zone: FocusZone,
        preferredColumn: Int,
        moving direction: NavigationDirection
    ) -> Int? {
        guard !zone.nodes.isEmpty else { return nil }

        switch zone.layout {
        case .horizontalStrip:
            let clampedTarget = min(max(preferredColumn, 0), zone.nodes.count - 1)
            return nearestEnabledIndex(in: zone.nodes, toTarget: clampedTarget)

        case .verticalList:
            if direction == .up {
                return zone.nodes.lastIndex(where: \.isEnabled)
            }
            return zone.nodes.firstIndex(where: \.isEnabled)

        case .grid(let rawColumns):
            let columns = max(1, rawColumns)
            let totalRows = (zone.nodes.count + columns - 1) / columns
            if direction == .up {
                for targetRow in stride(from: totalRows - 1, through: 0, by: -1) {
                    if let index = enabledIndexInGridRow(
                        targetRow,
                        columns: columns,
                        preferredColumn: preferredColumn,
                        nodes: zone.nodes
                    ) {
                        return index
                    }
                }
            } else {
                for targetRow in 0..<totalRows {
                    if let index = enabledIndexInGridRow(
                        targetRow,
                        columns: columns,
                        preferredColumn: preferredColumn,
                        nodes: zone.nodes
                    ) {
                        return index
                    }
                }
            }
            return nil
        }
    }

    private func enabledIndexInGridRow(
        _ row: Int,
        columns: Int,
        preferredColumn: Int,
        nodes: [FocusNode]
    ) -> Int? {
        let rowStart = row * columns
        guard rowStart < nodes.count else { return nil }
        let rowEnd = min(rowStart + columns - 1, nodes.count - 1)
        let rowLength = rowEnd - rowStart + 1
        let clampedCol = min(max(preferredColumn, 0), rowLength - 1)
        let preferredIndex = rowStart + clampedCol

        if nodes[preferredIndex].isEnabled {
            return preferredIndex
        }

        var bestIndex: Int?
        var bestDistance = Int.max
        for candidateIndex in rowStart...rowEnd where nodes[candidateIndex].isEnabled {
            let distance = abs(candidateIndex - preferredIndex)
            if distance < bestDistance {
                bestDistance = distance
                bestIndex = candidateIndex
            }
        }
        return bestIndex
    }

    private func nearestEnabledIndex(in nodes: [FocusNode], from startIndex: Int, step: Int) -> Int? {
        var index = startIndex + step
        while nodes.indices.contains(index) {
            if nodes[index].isEnabled {
                return index
            }
            index += step
        }
        return nil
    }

    private func nearestEnabledIndex(in nodes: [FocusNode], toTarget target: Int) -> Int? {
        guard nodes.indices.contains(target) else { return nil }
        if nodes[target].isEnabled {
            return target
        }

        var bestIndex: Int?
        var bestDistance = Int.max
        for index in nodes.indices where nodes[index].isEnabled {
            let distance = abs(index - target)
            if distance < bestDistance {
                bestDistance = distance
                bestIndex = index
            }
        }
        return bestIndex
    }

    private func locate(_ nodeID: FocusNodeID, in targetGraph: FocusGraph) -> (zoneIndex: Int, nodeIndex: Int)? {
        for (zoneIndex, zone) in targetGraph.zones.enumerated() {
            if let nodeIndex = zone.nodes.firstIndex(where: { $0.id == nodeID }) {
                return (zoneIndex, nodeIndex)
            }
        }
        return nil
    }

    private func columnFor(nodeIndex: Int, layout: FocusZoneLayout) -> Int {
        switch layout {
        case .horizontalStrip:
            return nodeIndex
        case .verticalList:
            return 0
        case .grid(let rawColumns):
            return nodeIndex % max(1, rawColumns)
        }
    }
}
