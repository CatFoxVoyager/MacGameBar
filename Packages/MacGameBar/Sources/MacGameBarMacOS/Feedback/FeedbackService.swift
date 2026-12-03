import AppKit
import CoreHaptics
import Foundation
import GameController
import OSLog
import MacGameBarCore

@MainActor
public final class FeedbackService {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "FeedbackService"
    )

    private var hapticEngines: [ObjectIdentifier: CHHapticEngine] = [:]
    private var startedEngineIDs: Set<ObjectIdentifier> = []

    public init() {}

    public func play(
        _ cue: FeedbackCue,
        audioEnabled: Bool,
        hapticsEnabled: Bool,
        controller: GCController?
    ) {
        if audioEnabled {
            playAudioCue(cue)
        }

        if hapticsEnabled, let controller {
            playHapticCue(cue, on: controller)
        }
    }

    public func stop() {
        for engine in hapticEngines.values {
            engine.stop(completionHandler: nil)
        }
        hapticEngines.removeAll()
        startedEngineIDs.removeAll()
    }

    private func playAudioCue(_ cue: FeedbackCue) {
        let (soundName, volume) = audioConfiguration(for: cue)
        guard let template = NSSound(named: NSSound.Name(soundName)) else {
            logger.debug("System UI sound '\(soundName, privacy: .public)' unavailable")
            return
        }

        if let copy = template.copy() as? NSSound {
            copy.volume = volume
            copy.play()
        } else {
            template.stop()
            template.volume = volume
            template.play()
        }
    }

    private func audioConfiguration(for cue: FeedbackCue) -> (name: String, volume: Float) {
        switch cue {
        case .focusMove:
            return ("Tink", 0.25)
        case .confirm:
            return ("Pop", 0.35)
        case .back:
            return ("Morse", 0.25)
        case .modalOpen:
            return ("Pop", 0.30)
        case .modalClose:
            return ("Bottle", 0.25)
        case .boundaryBump:
            return ("Funk", 0.20)
        }
    }

    private func playHapticCue(_ cue: FeedbackCue, on controller: GCController) {
        guard let haptics = controller.haptics else {
            return
        }

        let controllerKey = ObjectIdentifier(controller)
        do {
            let engine = try resolveHapticEngine(for: controllerKey, haptics: haptics)
            if !startedEngineIDs.contains(controllerKey) {
                try engine.start()
                startedEngineIDs.insert(controllerKey)
            }

            let (intensity, sharpness) = hapticParameters(for: cue)
            let event = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                ],
                relativeTime: 0,
                duration: 0.02
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            hapticEngines.removeValue(forKey: controllerKey)
            startedEngineIDs.remove(controllerKey)
            logger.debug("Controller haptic cue '\(cue.rawValue, privacy: .public)' skipped: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func resolveHapticEngine(
        for controllerKey: ObjectIdentifier,
        haptics: GCDeviceHaptics
    ) throws -> CHHapticEngine {
        if let existing = hapticEngines[controllerKey] {
            return existing
        }

        guard let created = haptics.createEngine(withLocality: .default) else {
            throw NSError(
                domain: "com.macgamebar.FeedbackService",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Controller haptics locality .default unavailable"]
            )
        }

        created.isAutoShutdownEnabled = true
        created.stoppedHandler = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.clearCachedEngine(for: controllerKey)
            }
        }
        created.resetHandler = { [weak self] in
            Task { @MainActor [weak self] in
                self?.clearCachedEngine(for: controllerKey)
            }
        }

        hapticEngines[controllerKey] = created
        return created
    }

    private func clearCachedEngine(for controllerKey: ObjectIdentifier) {
        hapticEngines.removeValue(forKey: controllerKey)
        startedEngineIDs.remove(controllerKey)
    }

    private func hapticParameters(for cue: FeedbackCue) -> (intensity: Float, sharpness: Float) {
        switch cue {
        case .focusMove:
            return (0.24, 0.62)
        case .confirm:
            return (0.42, 0.78)
        case .back:
            return (0.28, 0.58)
        case .modalOpen:
            return (0.38, 0.72)
        case .modalClose:
            return (0.30, 0.56)
        case .boundaryBump:
            return (0.45, 0.80)
        }
    }
}
