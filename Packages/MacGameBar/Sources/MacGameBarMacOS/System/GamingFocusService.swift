import AppKit
import Foundation
import OSLog
import MacGameBarCore

public final class GamingFocusService: GamingFocusManaging, Sendable {
    private static let shortcutsExecutablePath = "/usr/bin/shortcuts"
    private static let focusSettingsURL = URL(
        string: "x-apple.systempreferences:com.apple.Focus-Settings.extension"
    )
    private static let shortcutsAppURL = URL(fileURLWithPath: "/System/Applications/Shortcuts.app")

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "GamingFocusService"
    )

    public init() {}

    public func detectShortcutStatus() async -> GamingFocusShortcutStatus {
        guard FileManager.default.isExecutableFile(atPath: Self.shortcutsExecutablePath) else {
            return .missing([
                GamingFocusShortcutStatus.onShortcutName,
                GamingFocusShortcutStatus.offShortcutName
            ])
        }

        let result = await runShortcutsCLI(arguments: ["list"])
        guard result.exitCode == 0 else {
            logger.debug("shortcuts list exited with code \(result.exitCode, privacy: .public)")
            return .missing([
                GamingFocusShortcutStatus.onShortcutName,
                GamingFocusShortcutStatus.offShortcutName
            ])
        }

        let names = result.stdout
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return GamingFocusShortcutStatus.evaluate(installedShortcutNames: names)
    }

    public func setGamingFocusActive(_ active: Bool) async -> GamingFocusState {
        let status = await detectShortcutStatus()
        guard status.isReady else {
            logger.notice("Skipping Gaming Focus toggle (active=\(active, privacy: .public)): required Shortcuts not installed")
            return .shortcutsMissing
        }

        let shortcutName = active
            ? GamingFocusShortcutStatus.onShortcutName
            : GamingFocusShortcutStatus.offShortcutName

        let result = await runShortcutsCLI(arguments: ["run", shortcutName])
        if result.exitCode == 0 {
            logger.info("Triggered Apple Shortcut '\(shortcutName, privacy: .public)' successfully")
            return active ? .active : .inactive
        }

        let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
        logger.warning("Apple Shortcut '\(shortcutName, privacy: .public)' failed (exit=\(result.exitCode, privacy: .public)): \(message, privacy: .public)")
        return .failed(message.isEmpty ? "Shortcut exited with code \(result.exitCode)" : message)
    }

    @MainActor
    public func openFocusSystemSettings() {
        if let url = Self.focusSettingsURL, NSWorkspace.shared.open(url) {
            logger.info("Opened macOS Focus System Settings")
            return
        }
        logger.error("Failed to open macOS Focus System Settings")
    }

    @MainActor
    public func openShortcutsApp() {
        if FileManager.default.fileExists(atPath: Self.shortcutsAppURL.path) {
            NSWorkspace.shared.openApplication(
                at: Self.shortcutsAppURL,
                configuration: NSWorkspace.OpenConfiguration()
            )
            logger.info("Opened Apple Shortcuts app")
            return
        }
        logger.error("Shortcuts.app not found at \(Self.shortcutsAppURL.path, privacy: .public)")
    }

    private func runShortcutsCLI(arguments: [String]) async -> (exitCode: Int32, stdout: String, stderr: String) {
        await Task.detached(priority: .utility) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: Self.shortcutsExecutablePath)
            process.arguments = arguments

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            do {
                try process.run()
                process.waitUntilExit()
                let outData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                let outText = String(data: outData, encoding: .utf8) ?? ""
                let errText = String(data: errData, encoding: .utf8) ?? ""
                return (process.terminationStatus, outText, errText)
            } catch {
                return (-1, "", error.localizedDescription)
            }
        }.value
    }
}
