import AppKit
import ApplicationServices
import Foundation
import OSLog
import MacGameBarCore

public final class SteamLauncherService: SteamLaunching, Sendable {
    public static let steamBundleIdentifier = "com.valvesoftware.steam"

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "SteamLauncherService"
    )

    public init() {}

    public func isSteamInstalled() -> Bool {
        if NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.steamBundleIdentifier) != nil {
            return true
        }
        return FileManager.default.fileExists(atPath: "/Applications/Steam.app")
    }

    public func isSteamRunning() -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: Self.steamBundleIdentifier).isEmpty
    }

    public func launchBigPicture(
        progressHandler: @escaping @Sendable (LaunchProgressState) -> Void
    ) async -> LaunchProgressState {
        let targetTitle = "Steam Big Picture"
        guard isSteamInstalled() else {
            return .failed(
                targetTitle: targetTitle,
                errorMessage: "Steam is not installed in /Applications."
            )
        }

        if isSteamRunning() {
            progressHandler(
                .launching(
                    targetTitle: targetTitle,
                    detailMessage: "Opening Steam Big Picture...",
                    isColdStart: false
                )
            )

            let opened = await openURLOnMainActor(GameLaunchTarget.steamBigPictureURL)
            guard opened else {
                logger.error("NSWorkspace failed to open steam://open/bigpicture while Steam was running")
                return .failed(
                    targetTitle: targetTitle,
                    errorMessage: "macOS could not open Steam Big Picture."
                )
            }

            _ = await activateRunningSteamOnMainActor()
            await promoteSteamBigPictureWindowToFullScreenIfTrusted()
            logger.info("Opened and activated Steam Big Picture (warm path)")
            return .idle
        }

        progressHandler(
            .launching(
                targetTitle: targetTitle,
                detailMessage: "Starting Steam Big Picture...",
                isColdStart: true
            )
        )

        let launchedViaGamepadUI = await launchSteamColdStartWithGamepadUIOnMainActor()
        if !launchedViaGamepadUI {
            let opened = await openURLOnMainActor(GameLaunchTarget.steamBigPictureURL)
            guard opened else {
                logger.error("NSWorkspace failed to launch steam://open/bigpicture on cold start")
                return .failed(
                    targetTitle: targetTitle,
                    errorMessage: "macOS could not start Steam Big Picture."
                )
            }
        }

        let maxIterations = 48 // 12 seconds at 250ms per poll
        let postDetectionGraceIterations = 6 // 1.5 seconds grace if isFinishedLaunching stays false
        var firstDetectedIteration: Int?

        for iteration in 0..<maxIterations {
            if Task.isCancelled {
                return .idle
            }

            let state = await runningSteamStatusOnMainActor()
            if state.isRunning {
                if firstDetectedIteration == nil {
                    firstDetectedIteration = iteration
                }

                let elapsedSinceDetect = iteration - (firstDetectedIteration ?? iteration)
                if state.isFinishedLaunching || elapsedSinceDetect >= postDetectionGraceIterations {
                    progressHandler(
                        .launching(
                            targetTitle: targetTitle,
                            detailMessage: "Activating Steam Big Picture...",
                            isColdStart: true
                        )
                    )
                    _ = await activateRunningSteamOnMainActor()
                    await promoteSteamBigPictureWindowToFullScreenIfTrusted()
                    try? await Task.sleep(for: .milliseconds(300))
                    logger.info("Cold-started and activated Steam Big Picture")
                    return .idle
                }
            }

            try? await Task.sleep(for: .milliseconds(250))
        }

        if await activateRunningSteamOnMainActor() {
            await promoteSteamBigPictureWindowToFullScreenIfTrusted()
            try? await Task.sleep(for: .milliseconds(300))
        }
        logger.notice("Steam Big Picture cold start exceeded 12s poll window; continuing while Steam initializes")
        return .idle
    }

    public func launchGame(
        appID: Int,
        title: String,
        progressHandler: @escaping @Sendable (LaunchProgressState) -> Void
    ) async -> LaunchProgressState {
        guard let runURL = GameLaunchTarget.validatedSteamRunGameURL(appID: appID) else {
            return .failed(
                targetTitle: title,
                errorMessage: "Invalid Steam AppID."
            )
        }

        guard isSteamInstalled() else {
            return .failed(
                targetTitle: title,
                errorMessage: "Steam is not installed in /Applications."
            )
        }

        let isColdStart = !isSteamRunning()
        let detailMessage = isColdStart
            ? "Starting Steam and launching \(title)..."
            : "Launching \(title)..."

        progressHandler(
            .launching(
                targetTitle: title,
                detailMessage: detailMessage,
                isColdStart: isColdStart
            )
        )

        let opened = await openURLOnMainActor(runURL)
        guard opened else {
            logger.error("NSWorkspace failed to open \(runURL.absoluteString, privacy: .public)")
            return .failed(
                targetTitle: title,
                errorMessage: "macOS could not open Steam for \(title)."
            )
        }

        if isColdStart {
            let maxIterations = 24 // 6 seconds at 250ms per poll
            var firstDetectedIteration: Int?

            for iteration in 0..<maxIterations {
                if Task.isCancelled {
                    return .idle
                }

                let state = await runningSteamStatusOnMainActor()
                if state.isRunning {
                    if firstDetectedIteration == nil {
                        firstDetectedIteration = iteration
                    }

                    let elapsedSinceDetect = iteration - (firstDetectedIteration ?? iteration)
                    if state.isFinishedLaunching || elapsedSinceDetect >= 4 {
                        _ = await activateRunningSteamOnMainActor()
                        try? await Task.sleep(for: .milliseconds(200))
                        logger.info("Cold-started Steam and launched appID=\(appID, privacy: .public)")
                        return .idle
                    }
                }

                try? await Task.sleep(for: .milliseconds(250))
            }

            _ = await activateRunningSteamOnMainActor()
            logger.notice("Launched Steam appID=\(appID, privacy: .public); Steam still initializing after 6s poll")
            return .idle
        }

        _ = await activateRunningSteamOnMainActor()
        logger.info("Launched Steam appID=\(appID, privacy: .public) (warm path)")
        return .idle
    }

    @MainActor
    private func openURLOnMainActor(_ url: URL) -> Bool {
        NSWorkspace.shared.open(url)
    }

    @MainActor
    private func runningSteamStatusOnMainActor() -> (isRunning: Bool, isFinishedLaunching: Bool) {
        guard let runningApp = NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.steamBundleIdentifier
        ).first else {
            return (false, false)
        }
        return (true, runningApp.isFinishedLaunching)
    }

    @MainActor
    private func activateRunningSteamOnMainActor() -> Bool {
        guard let runningApp = NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.steamBundleIdentifier
        ).first else {
            return false
        }
        return runningApp.activate()
    }

    @MainActor
    private func launchSteamColdStartWithGamepadUIOnMainActor() async -> Bool {
        let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: Self.steamBundleIdentifier)
            ?? URL(fileURLWithPath: "/Applications/Steam.app")
        guard FileManager.default.fileExists(atPath: appURL.path) else {
            return false
        }

        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        config.arguments = ["-gamepadui"]

        do {
            _ = try await NSWorkspace.shared.openApplication(at: appURL, configuration: config)
            return true
        } catch {
            logger.warning("Direct -gamepadui launch failed (\(error.localizedDescription, privacy: .public)); falling back to steam://open/bigpicture")
            return false
        }
    }

    private func promoteSteamBigPictureWindowToFullScreenIfTrusted() async {
        // Poll briefly for Steam Big Picture window to finish initializing, then ensure AXFullScreen = true.
        // Degrades cleanly to a no-op if Accessibility permission is not granted.
        for _ in 0..<12 {
            if Task.isCancelled { return }
            let outcome = await tryPromoteSteamWindowOnMainActor()
            if outcome {
                return
            }
            try? await Task.sleep(for: .milliseconds(300))
        }
    }

    @MainActor
    private func tryPromoteSteamWindowOnMainActor() -> Bool {
        guard AXIsProcessTrusted() else {
            return true
        }
        guard let steamApp = NSRunningApplication.runningApplications(
            withBundleIdentifier: Self.steamBundleIdentifier
        ).first else {
            return false
        }

        let appElement = AXUIElementCreateApplication(steamApp.processIdentifier)
        var windowsRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windowsRef) == .success,
              let windows = windowsRef as? [AXUIElement],
              !windows.isEmpty else {
            return false
        }

        let preferredWindow = windows.first { window in
            var titleRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(window, kAXTitleAttribute as CFString, &titleRef) == .success,
                  let title = titleRef as? String else {
                return false
            }
            return title.localizedCaseInsensitiveContains("Big Picture")
        } ?? windows.first

        guard let targetWindow = preferredWindow else {
            return false
        }

        let fullScreenAttr = "AXFullScreen" as CFString
        var fullScreenRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(targetWindow, fullScreenAttr, &fullScreenRef) == .success,
           let isAlreadyFullScreen = fullScreenRef as? Bool {
            if isAlreadyFullScreen {
                return true
            }
            let status = AXUIElementSetAttributeValue(targetWindow, fullScreenAttr, kCFBooleanTrue)
            if status == .success {
                logger.info("Promoted Steam Big Picture window to native macOS full-screen via AXFullScreen")
                return true
            }
        }

        return false
    }
}
