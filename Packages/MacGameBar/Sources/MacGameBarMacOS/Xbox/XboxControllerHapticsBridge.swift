import CoreHaptics
import Foundation
import GameController
import OSLog
import WebKit
import MacGameBarCore

/// Non-retaining `WKScriptMessageHandler` trampoline so `WKUserContentController`
/// cannot create a retain cycle with `WKWebViewSessionHost`.
@MainActor
final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: (any WKScriptMessageHandler)?

    init(target: any WKScriptMessageHandler) {
        self.target = target
        super.init()
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        target?.userContentController(userContentController, didReceive: message)
    }
}

/// Native CoreHaptics bridge for `WKWebView` Xbox Cloud Gaming / Remote Play sessions.
/// Replaces Apple WebCore's `GameControllerHapticEffect` (which can crash on macOS when
/// `CHHapticEngine.notifyWhenPlayersFinished` invokes its move-only completion block twice)
/// while keeping full Xbox Dual-Rumble and Trigger-Rumble support.
@MainActor
final class XboxControllerHapticsBridge: NSObject, WKScriptMessageHandler {
    private struct EngineKey: Hashable, Sendable {
        let controllerID: ObjectIdentifier
        let localityRawValue: String

        init(controllerID: ObjectIdentifier, locality: GCHapticsLocality) {
            self.controllerID = controllerID
            self.localityRawValue = locality.rawValue
        }
    }

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "XboxControllerHapticsBridge"
    )

    private var engines: [EngineKey: CHHapticEngine] = [:]
    private var startedEngines: Set<EngineKey> = []
    private var activePlayers: [EngineKey: any CHHapticPatternPlayer] = [:]
    private nonisolated(unsafe) var disconnectObserverToken: NSObjectProtocol?

    override init() {
        super.init()
        disconnectObserverToken = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let disconnectedController = notification.object as? GCController
            let controllerID = disconnectedController.map(ObjectIdentifier.init)
            MainActor.assumeIsolated {
                guard let self, let controllerID else { return }
                self.evictController(controllerID)
            }
        }
    }

    deinit {
        if let token = disconnectObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard message.name == XboxHapticBridgeScript.messageHandlerName,
              let body = message.body as? [String: Any],
              let command = XboxHapticCommand.parse(payload: body) else {
            return
        }

        switch command {
        case let .play(request):
            play(request)
        case let .reset(effect):
            stopActivePlayers(for: effect)
        }
    }

    func stopAll() {
        stopActivePlayers(for: nil)
        for engine in engines.values {
            engine.stop(completionHandler: nil)
        }
        engines.removeAll()
        startedEngines.removeAll()
    }

    // MARK: - Private

    private func play(_ request: XboxHapticPlayRequest) {
        guard let controller = GCController.current ?? GCController.controllers().first,
              let haptics = controller.haptics else {
            return
        }

        let (leftLocality, rightLocality) = localities(for: request.effect)
        let supported = haptics.supportedLocalities

        // Fallback to `.default` if per-handle/per-trigger localities are not exposed by the controller.
        if supported.contains(leftLocality) || supported.contains(rightLocality) {
            if supported.contains(leftLocality) {
                playSingleChannel(
                    controller: controller,
                    haptics: haptics,
                    locality: leftLocality,
                    intensity: request.leftMagnitude,
                    duration: request.durationSeconds,
                    startDelay: request.startDelaySeconds
                )
            }
            if supported.contains(rightLocality) {
                playSingleChannel(
                    controller: controller,
                    haptics: haptics,
                    locality: rightLocality,
                    intensity: request.rightMagnitude,
                    duration: request.durationSeconds,
                    startDelay: request.startDelaySeconds
                )
            }
        } else if supported.contains(.default) {
            let combined = max(request.leftMagnitude, request.rightMagnitude)
            playSingleChannel(
                controller: controller,
                haptics: haptics,
                locality: .default,
                intensity: combined,
                duration: request.durationSeconds,
                startDelay: request.startDelaySeconds
            )
        }
    }

    private func playSingleChannel(
        controller: GCController,
        haptics: GCDeviceHaptics,
        locality: GCHapticsLocality,
        intensity: Float,
        duration: Double,
        startDelay: Double
    ) {
        let key = EngineKey(controllerID: ObjectIdentifier(controller), locality: locality)

        if let existingPlayer = activePlayers.removeValue(forKey: key) {
            try? existingPlayer.cancel()
        }

        guard intensity > 0, duration > 0 else {
            return
        }

        do {
            let engine = try resolveEngine(for: key, locality: locality, haptics: haptics)
            if !startedEngines.contains(key) {
                try engine.start()
                startedEngines.insert(key)
            }

            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity)
                ],
                relativeTime: startDelay,
                duration: duration
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            activePlayers[key] = player
        } catch {
            clearEngine(for: key)
            logger.debug("Xbox haptic playback skipped for \(locality.rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
        }
    }

    private func resolveEngine(
        for key: EngineKey,
        locality: GCHapticsLocality,
        haptics: GCDeviceHaptics
    ) throws -> CHHapticEngine {
        if let existing = engines[key] {
            return existing
        }

        guard let created = haptics.createEngine(withLocality: locality) else {
            throw NSError(
                domain: "com.macgamebar.XboxControllerHapticsBridge",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Haptics locality \(locality.rawValue) unavailable"]
            )
        }

        created.isAutoShutdownEnabled = true
        created.stoppedHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.clearEngine(for: key)
            }
        }
        created.resetHandler = { [weak self] in
            Task { @MainActor [weak self] in
                self?.clearEngine(for: key)
            }
        }

        engines[key] = created
        return created
    }

    private func stopActivePlayers(for effect: XboxHapticEffectKind?) {
        let targetLocalityRawValues: Set<String>?
        if let effect {
            let (left, right) = localities(for: effect)
            targetLocalityRawValues = [left.rawValue, right.rawValue, GCHapticsLocality.default.rawValue]
        } else {
            targetLocalityRawValues = nil
        }

        let keysToStop = activePlayers.keys.filter { key in
            guard let targetLocalityRawValues else { return true }
            return targetLocalityRawValues.contains(key.localityRawValue)
        }

        for key in keysToStop {
            if let player = activePlayers.removeValue(forKey: key) {
                try? player.cancel()
            }
        }
    }

    private func evictController(_ controllerID: ObjectIdentifier) {
        let playerKeys = activePlayers.keys.filter { $0.controllerID == controllerID }
        for key in playerKeys {
            if let player = activePlayers.removeValue(forKey: key) {
                try? player.cancel()
            }
        }

        let engineKeys = engines.keys.filter { $0.controllerID == controllerID }
        for key in engineKeys {
            if let engine = engines.removeValue(forKey: key) {
                engine.stop(completionHandler: nil)
            }
            startedEngines.remove(key)
        }
    }

    private func clearEngine(for key: EngineKey) {
        activePlayers.removeValue(forKey: key)
        engines.removeValue(forKey: key)
        startedEngines.remove(key)
    }

    private func localities(for effect: XboxHapticEffectKind) -> (GCHapticsLocality, GCHapticsLocality) {
        switch effect {
        case .dualRumble:
            return (.leftHandle, .rightHandle)
        case .triggerRumble:
            return (.leftTrigger, .rightTrigger)
        }
    }
}
