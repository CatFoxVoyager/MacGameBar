import Foundation

public enum XboxHapticEffectKind: String, Sendable, Equatable, CaseIterable {
    case dualRumble = "dual-rumble"
    case triggerRumble = "trigger-rumble"
}

public struct XboxHapticPlayRequest: Sendable, Equatable {
    public static let maximumDurationSeconds: Double = 5.0
    public static let maximumStartDelaySeconds: Double = 5.0

    public let effect: XboxHapticEffectKind
    public let durationSeconds: Double
    public let startDelaySeconds: Double
    public let leftMagnitude: Float
    public let rightMagnitude: Float

    public init(
        effect: XboxHapticEffectKind,
        durationSeconds: Double,
        startDelaySeconds: Double,
        leftMagnitude: Float,
        rightMagnitude: Float
    ) {
        self.effect = effect
        self.durationSeconds = durationSeconds
        self.startDelaySeconds = startDelaySeconds
        self.leftMagnitude = leftMagnitude
        self.rightMagnitude = rightMagnitude
    }
}

public enum XboxHapticCommand: Sendable, Equatable {
    case play(XboxHapticPlayRequest)
    case reset(XboxHapticEffectKind?)

    public static func parse(payload: [String: Any]) -> XboxHapticCommand? {
        guard let action = (payload["action"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return nil
        }

        switch action {
        case "reset":
            let effect = (payload["type"] as? String).flatMap(XboxHapticEffectKind.init(rawValue:))
            return .reset(effect)

        case "play":
            guard let rawType = payload["type"] as? String,
                  let effect = XboxHapticEffectKind(rawValue: rawType) else {
                return nil
            }

            let rawDurationMs = finiteDouble(payload["duration"]) ?? 0
            let clampedDurationSeconds = min(
                max(rawDurationMs / 1000.0, 0),
                XboxHapticPlayRequest.maximumDurationSeconds
            )
            // Xbox games send duration=0 playEffect calls to cancel active vibration.
            guard clampedDurationSeconds > 0 else {
                return .reset(effect)
            }

            let rawStartDelayMs = finiteDouble(payload["startDelay"]) ?? 0
            let clampedStartDelaySeconds = min(
                max(rawStartDelayMs / 1000.0, 0),
                XboxHapticPlayRequest.maximumStartDelaySeconds
            )

            let leftRaw: Double
            let rightRaw: Double
            switch effect {
            case .dualRumble:
                leftRaw = finiteDouble(payload["strongMagnitude"]) ?? 0
                rightRaw = finiteDouble(payload["weakMagnitude"]) ?? 0
            case .triggerRumble:
                leftRaw = finiteDouble(payload["leftTrigger"]) ?? 0
                rightRaw = finiteDouble(payload["rightTrigger"]) ?? 0
            }

            let leftMagnitude = Float(min(max(leftRaw, 0), 1))
            let rightMagnitude = Float(min(max(rightRaw, 0), 1))
            guard leftMagnitude > 0 || rightMagnitude > 0 else {
                return .reset(effect)
            }

            return .play(
                XboxHapticPlayRequest(
                    effect: effect,
                    durationSeconds: clampedDurationSeconds,
                    startDelaySeconds: clampedStartDelaySeconds,
                    leftMagnitude: leftMagnitude,
                    rightMagnitude: rightMagnitude
                )
            )

        default:
            return nil
        }
    }

    private static func finiteDouble(_ value: Any?) -> Double? {
        let number: Double?
        switch value {
        case let d as Double:
            number = d
        case let f as Float:
            number = Double(f)
        case let i as Int:
            number = Double(i)
        case let n as NSNumber:
            // Reject booleans bridged as NSNumber.
            if CFGetTypeID(n) == CFBooleanGetTypeID() {
                number = nil
            } else {
                number = n.doubleValue
            }
        default:
            number = nil
        }

        guard let number, number.isFinite else {
            return nil
        }
        return number
    }
}

/// Intercepts the Web Gamepad Haptics API inside `WKWebView` before WebKit invokes
/// `WebCore::GameControllerHapticEffect::registerNotification`, working around an upstream
/// Apple WebKit use-after-move null-dereference (`SIGSEGV` on `notifyWhenPlayersFinished`)
/// while routing Dual-Rumble and Trigger-Rumble to MacGameBar's native CoreHaptics bridge.
public enum XboxHapticBridgeScript {
    public static let messageHandlerName = "macGameBarHaptics"

    public static let userScriptSource: String = """
    (() => {
      if (window.__macGameBarHapticsGuardInstalled) return;
      window.__macGameBarHapticsGuardInstalled = true;

      const handlerName = "\(messageHandlerName)";
      const post = (payload) => {
        try {
          const handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers[handlerName];
          if (handler && typeof handler.postMessage === "function") {
            handler.postMessage(payload);
          }
        } catch (_) {}
      };

      const patchActuatorProto = (proto) => {
        if (!proto || proto.__macGameBarHapticsPatched) return;
        try {
          Object.defineProperty(proto, "__macGameBarHapticsPatched", {
            value: true,
            configurable: false,
            enumerable: false,
            writable: false
          });
        } catch (_) {
          proto.__macGameBarHapticsPatched = true;
        }

        const safePlayEffect = function(type, params) {
          const p = params && typeof params === "object" ? params : {};
          post({
            action: "play",
            type: typeof type === "string" ? type : "",
            duration: Number(p.duration || 0),
            startDelay: Number(p.startDelay || 0),
            strongMagnitude: Number(p.strongMagnitude || 0),
            weakMagnitude: Number(p.weakMagnitude || 0),
            leftTrigger: Number(p.leftTrigger || 0),
            rightTrigger: Number(p.rightTrigger || 0)
          });
          return Promise.resolve("complete");
        };

        const safeReset = function() {
          post({ action: "reset" });
          return Promise.resolve("complete");
        };

        const safePulse = function(value, duration) {
          const intensity = Number(value || 0);
          post({
            action: "play",
            type: "dual-rumble",
            duration: Number(duration || 0),
            startDelay: 0,
            strongMagnitude: intensity,
            weakMagnitude: intensity
          });
          return Promise.resolve(true);
        };

        try { proto.playEffect = safePlayEffect; } catch (_) {}
        try { proto.reset = safeReset; } catch (_) {}
        try { proto.pulse = safePulse; } catch (_) {}
      };

      if (typeof window.GamepadHapticActuator === "function" && window.GamepadHapticActuator.prototype) {
        patchActuatorProto(window.GamepadHapticActuator.prototype);
      }

      if (typeof navigator !== "undefined" && typeof navigator.getGamepads === "function") {
        const originalGetGamepads = navigator.getGamepads.bind(navigator);
        try {
          navigator.getGamepads = function() {
            const pads = originalGetGamepads();
            if (pads) {
              for (let i = 0; i < pads.length; i++) {
                const pad = pads[i];
                if (pad && pad.vibrationActuator) {
                  patchActuatorProto(Object.getPrototypeOf(pad.vibrationActuator));
                }
              }
            }
            return pads;
          };
        } catch (_) {}
      }
    })();
    """
}
