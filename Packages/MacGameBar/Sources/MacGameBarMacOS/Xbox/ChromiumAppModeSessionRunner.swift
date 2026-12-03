import AppKit
import Foundation
import OSLog
import MacGameBarCore

public struct ChromiumBrowserDetector: Sendable {
    public static func detectInstalledBrowsers(
        fileManager: FileManager = .default,
        homeDirectory: String = NSHomeDirectory()
    ) -> [InstalledChromiumBrowser] {
        let searchRoots = applicationSearchRoots(homeDirectory: homeDirectory)
        var discovered: [InstalledChromiumBrowser] = []
        var seenBrands: Set<ChromiumBrowserBrand> = []

        for brand in XboxBackendSelectionPolicy.chromiumPriorityOrder {
            guard !seenBrands.contains(brand) else { continue }
            for root in searchRoots {
                let appURL = root.appendingPathComponent(brand.appBundleName, isDirectory: true)
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: appURL.path, isDirectory: &isDirectory),
                      isDirectory.boolValue else {
                    continue
                }

                let executableURL = Bundle(url: appURL)?.executableURL
                    ?? appURL.appendingPathComponent("Contents/MacOS/\(brand.defaultExecutableName)")

                guard fileManager.isExecutableFile(atPath: executableURL.path) else {
                    continue
                }

                discovered.append(
                    InstalledChromiumBrowser(
                        brand: brand,
                        displayName: brand.displayName,
                        appBundleURL: appURL.standardizedFileURL,
                        executableURL: executableURL.standardizedFileURL
                    )
                )
                seenBrands.insert(brand)
                break
            }
        }

        return discovered
    }

    public static func detectGreenlightAppURL(
        fileManager: FileManager = .default,
        homeDirectory: String = NSHomeDirectory()
    ) -> URL? {
        for root in applicationSearchRoots(homeDirectory: homeDirectory) {
            let appURL = root.appendingPathComponent("Greenlight.app", isDirectory: true)
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: appURL.path, isDirectory: &isDirectory),
               isDirectory.boolValue {
                return appURL.standardizedFileURL
            }
        }
        return nil
    }

    public static func detectRuntimeEnvironment(
        fileManager: FileManager = .default,
        homeDirectory: String = NSHomeDirectory()
    ) -> XboxRuntimeEnvironment {
        XboxRuntimeEnvironment(
            installedChromiumBrowsers: detectInstalledBrowsers(
                fileManager: fileManager,
                homeDirectory: homeDirectory
            ),
            greenlightAppURL: detectGreenlightAppURL(
                fileManager: fileManager,
                homeDirectory: homeDirectory
            )
        )
    }

    private static func applicationSearchRoots(homeDirectory: String) -> [URL] {
        let systemApplications = URL(fileURLWithPath: "/Applications", isDirectory: true)
        let userApplications = URL(fileURLWithPath: homeDirectory, isDirectory: true)
            .standardizedFileURL
            .appendingPathComponent("Applications", isDirectory: true)
        return [systemApplications, userApplications]
    }
}

public final class ChromiumAppModeSessionRunner: XboxSessionRunning, @unchecked Sendable {
    private struct TrackedProcess {
        let process: Process
        let onExit: @Sendable (UUID) -> Void
    }

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "ChromiumAppModeSessionRunner"
    )
    private let homeDirectory: String
    private let profileDirectoryURL: URL
    private let lock = NSLock()
    private var trackedProcesses: [UUID: TrackedProcess] = [:]

    public let backendKind: XboxStreamingBackendKind = .chromiumAppMode

    public var isAvailable: Bool {
        !ChromiumBrowserDetector.detectInstalledBrowsers(homeDirectory: homeDirectory).isEmpty
    }

    public init(
        homeDirectory: String = NSHomeDirectory(),
        profileDirectoryURL: URL? = nil
    ) {
        self.homeDirectory = homeDirectory
        self.profileDirectoryURL = profileDirectoryURL
            ?? URL(fileURLWithPath: homeDirectory, isDirectory: true)
                .standardizedFileURL
                .appendingPathComponent("Library/Application Support/MacGameBar/XboxProfile", isDirectory: true)
    }

    public func launch(
        mode: XboxStreamMode,
        onExit: @escaping @Sendable (UUID) -> Void
    ) async throws -> XboxActiveStreamSession {
        guard XboxAllowedDomainPolicy.isAllowedURL(mode.launchURL) else {
            throw XboxSessionRunnerError.disallowedURL(mode.launchURL.absoluteString)
        }

        let environment = ChromiumBrowserDetector.detectRuntimeEnvironment(homeDirectory: homeDirectory)
        guard let browser = XboxBackendSelectionPolicy.preferredChromiumBrowser(in: environment) else {
            throw XboxSessionRunnerError.backendUnavailable(
                "No Chromium browser (Microsoft Edge, Google Chrome, Brave, or Chromium) found in /Applications or ~/Applications."
            )
        }

        try ensureSecureProfileDirectory()

        let sessionID = UUID()
        let process = Process()
        process.executableURL = browser.executableURL
        process.arguments = [
            "--app=\(mode.launchURL.absoluteString)",
            "--start-fullscreen",
            "--user-data-dir=\(profileDirectoryURL.path)",
            "--no-first-run",
            "--no-default-browser-check",
            "--autoplay-policy=no-user-gesture-required"
        ]

        lock.withLock {
            trackedProcesses[sessionID] = TrackedProcess(process: process, onExit: onExit)
        }

        process.terminationHandler = { [weak self] terminatedProcess in
            guard let self else { return }
            let callback: (@Sendable (UUID) -> Void)? = self.lock.withLock {
                self.trackedProcesses.removeValue(forKey: sessionID)?.onExit
            }
            self.logger.info(
                "Chromium Xbox session terminated (session=\(sessionID.uuidString, privacy: .public) status=\(terminatedProcess.terminationStatus, privacy: .public))"
            )
            callback?(sessionID)
        }

        do {
            try process.run()
        } catch {
            lock.withLock {
                _ = trackedProcesses.removeValue(forKey: sessionID)
            }
            logger.error(
                "Failed to launch \(browser.displayName, privacy: .public) for \(mode.displayName, privacy: .public): \(error.localizedDescription, privacy: .public)"
            )
            throw XboxSessionRunnerError.launchFailed(error.localizedDescription)
        }

        let pid = process.processIdentifier
        logger.info(
            "Launched \(mode.displayName, privacy: .public) in \(browser.displayName, privacy: .public) App Mode (pid=\(pid, privacy: .public))"
        )

        await MainActor.run {
            _ = NSRunningApplication(processIdentifier: pid)?.activate(options: [])
        }

        return XboxActiveStreamSession(
            id: sessionID,
            mode: mode,
            backendKind: .chromiumAppMode,
            backendDisplayName: "\(browser.displayName) (App Mode)",
            processIdentifier: pid,
            startedAt: Date()
        )
    }

    public func focusSession(_ session: XboxActiveStreamSession) async -> Bool {
        let resolvedPID: pid_t? = lock.withLock {
            if let tracked = trackedProcesses[session.id], tracked.process.isRunning {
                return tracked.process.processIdentifier
            }
            return session.processIdentifier
        }

        guard let pid = resolvedPID else {
            return false
        }

        return await MainActor.run {
            NSRunningApplication(processIdentifier: pid)?.activate(options: []) ?? false
        }
    }

    public func terminateSession(_ session: XboxActiveStreamSession) async {
        let tracked: Process? = lock.withLock {
            trackedProcesses[session.id]?.process
        }

        if let tracked, tracked.isRunning {
            tracked.terminate()
            return
        }

        if let pid = session.processIdentifier {
            await MainActor.run {
                _ = NSRunningApplication(processIdentifier: pid)?.terminate()
            }
        }
    }

    private func ensureSecureProfileDirectory() throws {
        let fileManager = FileManager.default
        do {
            try fileManager.createDirectory(
                at: profileDirectoryURL,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            try fileManager.setAttributes(
                [.posixPermissions: 0o700],
                ofItemAtPath: profileDirectoryURL.path
            )
        } catch {
            logger.error(
                "Failed to prepare isolated Xbox profile directory: \(error.localizedDescription, privacy: .public)"
            )
            throw XboxSessionRunnerError.launchFailed(
                "Could not prepare isolated Xbox browser profile: \(error.localizedDescription)"
            )
        }
    }
}
