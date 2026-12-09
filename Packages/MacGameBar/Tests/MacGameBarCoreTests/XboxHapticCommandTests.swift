import Foundation
import Testing
import MacGameBarCore

@Suite("XboxHapticCommand & WebKit Haptics Guard Script Tests")
struct XboxHapticCommandTests {
    @Test("Parses valid dual-rumble payload with millisecond-to-second conversion")
    func parsesDualRumblePayload() {
        let payload: [String: Any] = [
            "action": "play",
            "type": "dual-rumble",
            "duration": 250.0,
            "startDelay": 50.0,
            "strongMagnitude": 0.8,
            "weakMagnitude": 0.35
        ]

        let command = XboxHapticCommand.parse(payload: payload)
        #expect(
            command == .play(
                XboxHapticPlayRequest(
                    effect: .dualRumble,
                    durationSeconds: 0.25,
                    startDelaySeconds: 0.05,
                    leftMagnitude: 0.8,
                    rightMagnitude: 0.35
                )
            )
        )
    }

    @Test("Parses valid trigger-rumble payload using leftTrigger and rightTrigger fields")
    func parsesTriggerRumblePayload() {
        let payload: [String: Any] = [
            "action": "play",
            "type": "trigger-rumble",
            "duration": 120,
            "startDelay": 0,
            "leftTrigger": 0.6,
            "rightTrigger": 0.9
        ]

        let command = XboxHapticCommand.parse(payload: payload)
        #expect(
            command == .play(
                XboxHapticPlayRequest(
                    effect: .triggerRumble,
                    durationSeconds: 0.12,
                    startDelaySeconds: 0,
                    leftMagnitude: 0.6,
                    rightMagnitude: 0.9
                )
            )
        )
    }

    @Test("Maps zero-duration and zero-magnitude play requests to effect-scoped reset")
    func zeroDurationOrMagnitudeMapsToReset() {
        let zeroDuration: [String: Any] = [
            "action": "play",
            "type": "dual-rumble",
            "duration": 0,
            "strongMagnitude": 1.0,
            "weakMagnitude": 1.0
        ]
        #expect(XboxHapticCommand.parse(payload: zeroDuration) == .reset(.dualRumble))

        let zeroIntensity: [String: Any] = [
            "action": "play",
            "type": "trigger-rumble",
            "duration": 200,
            "leftTrigger": 0.0,
            "rightTrigger": 0.0
        ]
        #expect(XboxHapticCommand.parse(payload: zeroIntensity) == .reset(.triggerRumble))
    }

    @Test("Clamps excessive duration, delay, and out-of-range magnitudes safely")
    func clampsOutOfBoundsValues() {
        let payload: [String: Any] = [
            "action": "play",
            "type": "dual-rumble",
            "duration": 99_999.0,
            "startDelay": -100.0,
            "strongMagnitude": 2.5,
            "weakMagnitude": -0.5
        ]

        let command = XboxHapticCommand.parse(payload: payload)
        #expect(
            command == .play(
                XboxHapticPlayRequest(
                    effect: .dualRumble,
                    durationSeconds: XboxHapticPlayRequest.maximumDurationSeconds,
                    startDelaySeconds: 0,
                    leftMagnitude: 1.0,
                    rightMagnitude: 0.0
                )
            )
        )
    }

    @Test("Rejects NaN, infinity, booleans, and unknown actions or effect types")
    func rejectsMalformedPayloads() {
        #expect(XboxHapticCommand.parse(payload: ["action": "unknown"]) == nil)
        #expect(XboxHapticCommand.parse(payload: ["action": "play", "type": "invalid"]) == nil)
        #expect(
            XboxHapticCommand.parse(payload: [
                "action": "play",
                "type": "dual-rumble",
                "duration": Double.nan,
                "strongMagnitude": 0.5
            ]) == .reset(.dualRumble)
        )
        #expect(
            XboxHapticCommand.parse(payload: [
                "action": "play",
                "type": "dual-rumble",
                "duration": 200,
                "strongMagnitude": true,
                "weakMagnitude": Double.infinity
            ]) == .reset(.dualRumble)
        )
        #expect(XboxHapticCommand.parse(payload: ["action": "reset"]) == .reset(nil))
    }

    @Test("WebKit haptics guard script intercepts GamepadHapticActuator and posts to macGameBarHaptics")
    func guardScriptContainsExpectedHooks() {
        let script = XboxHapticBridgeScript.userScriptSource
        #expect(script.contains(XboxHapticBridgeScript.messageHandlerName))
        #expect(script.contains("GamepadHapticActuator"))
        #expect(script.contains("playEffect"))
        #expect(script.contains("navigator.getGamepads"))
        #expect(script.contains("Promise.resolve(\"complete\")"))
    }
}
