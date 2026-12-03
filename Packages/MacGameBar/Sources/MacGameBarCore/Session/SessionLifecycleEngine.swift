import Foundation

public enum ProtectedProcessPolicy: Sendable {
    public static let protectedBundleIdentifiers: Set<String> = [
        "com.valvesoftware.steam",
        "com.valvesoftware.steam.helper",
        "com.valvesoftware.steam.helper.eh",
        "com.macgamebar.macgamebar"
    ]

    public static let protectedExecutableNames: Set<String> = [
        "steam_osx",
        "steamwebhelper",
        "steam",
        "ipcserver",
        "macgamebar"
    ]

    public static let systemShellBundleIdentifiers: Set<String> = [
        "com.apple.finder",
        "com.apple.dock",
        "com.apple.systemuiserver",
        "com.apple.loginwindow",
        "com.apple.controlcenter",
        "com.apple.notificationcenterui"
    ]

    public static func isProtected(
        bundleIdentifier: String?,
        executablePath: String?,
        localizedName: String?
    ) -> Bool {
        if let normalizedBundleID = normalizedToken(bundleIdentifier) {
            if protectedBundleIdentifiers.contains(normalizedBundleID)
                || normalizedBundleID.hasPrefix("com.valvesoftware.steam.") {
                return true
            }
        }

        if let executableName = lastPathComponentLowercased(executablePath),
           protectedExecutableNames.contains(executableName) {
            return true
        }

        if let normalizedName = normalizedToken(localizedName),
           protectedExecutableNames.contains(normalizedName) {
            return true
        }

        return false
    }

    public static func isProtected(candidate: ProcessCandidate) -> Bool {
        if isProtected(
            bundleIdentifier: candidate.bundleIdentifier,
            executablePath: candidate.executablePath,
            localizedName: candidate.localizedName
        ) {
            return true
        }

        if let bundleName = lastPathComponentLowercased(candidate.bundlePath),
           bundleName == "steam.app" || bundleName == "macgamebar.app" {
            return true
        }

        return false
    }

    public static func isSystemShell(bundleIdentifier: String?) -> Bool {
        guard let normalizedBundleID = normalizedToken(bundleIdentifier) else {
            return false
        }
        return systemShellBundleIdentifiers.contains(normalizedBundleID)
    }

    public static func canSafelyTerminate(_ session: ActiveGameSession) -> Bool {
        if session.isProtectedHelper {
            return false
        }
        return !isProtected(
            bundleIdentifier: session.bundleIdentifier,
            executablePath: session.executablePath,
            localizedName: nil
        )
    }

    // MARK: - Private Helpers

    private static func normalizedToken(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func lastPathComponentLowercased(_ path: String?) -> String? {
        guard let path else { return nil }
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.replacingOccurrences(of: "\\", with: "/")
        let component = normalized.split(separator: "/").last.map(String.init)?.lowercased()
        return component?.isEmpty == false ? component : nil
    }
}

public enum SteamProcessAttributionPolicy: Sendable {
    public static let defaultActivationWindowSeconds: TimeInterval = 45.0

    private static let wrapperMarkers: [String] = [
        "wine64-preloader",
        "wine-preloader",
        "wineserver",
        "wine64",
        "crossover",
        "whisky",
        "d3dmetal",
        "gptk",
        "oahd",
        "rosetta"
    ]

    public static func attribute(
        pendingLaunch: PendingSteamLaunch,
        candidates: [ProcessCandidate],
        activatedCandidate: ProcessCandidate?,
        now: TimeInterval,
        activationWindowSeconds: TimeInterval = defaultActivationWindowSeconds
    ) -> (candidate: ProcessCandidate, tier: SessionAttributionTier)? {
        let eligibleCandidates = candidates.filter { !ProtectedProcessPolicy.isProtected(candidate: $0) }

        // Tier 1a: Install directory path match (excluding Valve reaper wrapper)
        if let installDirMatch = matchTier1InstallDirectory(
            pendingLaunch: pendingLaunch,
            candidates: eligibleCandidates,
            activatedCandidate: activatedCandidate
        ) {
            return (installDirMatch, .tier1InstallDirOrReaper)
        }

        // Tier 1b: Valve reaper SteamLaunch AppId=<id> + child PID resolution
        if let reaperMatch = matchTier1Reaper(
            pendingLaunch: pendingLaunch,
            candidates: eligibleCandidates
        ) {
            return (reaperMatch, .tier1InstallDirOrReaper)
        }

        // Tier 2: Foreground activation delta within bounded launch window
        let elapsed = now - pendingLaunch.launchedAt
        if elapsed >= -1e-6,
           elapsed <= activationWindowSeconds + 1e-6,
           let activated = activatedCandidate,
           !ProtectedProcessPolicy.isProtected(candidate: activated),
           !ProtectedProcessPolicy.isSystemShell(bundleIdentifier: activated.bundleIdentifier),
           !pendingLaunch.baselinePIDs.contains(activated.processIdentifier) {
            return (activated, .tier2ActivationDelta)
        }

        // Tier 3: On-screen wrapper window fallback (Rosetta 2 / Wine / CrossOver / Whisky / title match)
        if let wrapperMatch = matchTier3WrapperWindow(
            pendingLaunch: pendingLaunch,
            candidates: eligibleCandidates,
            activatedCandidate: activatedCandidate
        ) {
            return (wrapperMatch, .tier3WindowWrapper)
        }

        return nil
    }

    // MARK: - Private Tier Matchers

    private static func matchTier1InstallDirectory(
        pendingLaunch: PendingSteamLaunch,
        candidates: [ProcessCandidate],
        activatedCandidate: ProcessCandidate?
    ) -> ProcessCandidate? {
        guard let rawInstallDir = pendingLaunch.installDirectoryName?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !rawInstallDir.isEmpty else {
            return nil
        }

        let installDirLower = rawInstallDir.lowercased()
        let genericSegment = "/steamapps/common/\(installDirLower)"

        let rootedPrefix: String?
        if let rawRoot = pendingLaunch.libraryRootPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawRoot.isEmpty {
            let trimmedRoot = normalizePath(rawRoot).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            rootedPrefix = "/\(trimmedRoot)/steamapps/common/\(installDirLower)"
        } else {
            rootedPrefix = nil
        }

        let matches = candidates.filter { candidate in
            guard !isReaperCandidate(candidate) else { return false }
            let paths = [candidate.executablePath, candidate.bundlePath].compactMap { $0 }.map(normalizePath)
            return paths.contains { path in
                if let rootedPrefix,
                   path == rootedPrefix || path.hasPrefix(rootedPrefix + "/") {
                    return true
                }
                return path.contains(genericSegment + "/") || path.hasSuffix(genericSegment)
            }
        }

        return selectBestCandidate(
            matches,
            baselinePIDs: pendingLaunch.baselinePIDs,
            activatedPID: activatedCandidate?.processIdentifier
        )
    }

    private static func matchTier1Reaper(
        pendingLaunch: PendingSteamLaunch,
        candidates: [ProcessCandidate]
    ) -> ProcessCandidate? {
        let reapers = candidates.filter { reaperMatchesAppID($0, appID: pendingLaunch.appID) }
        guard !reapers.isEmpty else {
            return nil
        }

        let sortedReapers = reapers.sorted { $0.processIdentifier < $1.processIdentifier }
        for reaper in sortedReapers {
            let children = candidates.filter { candidate in
                candidate.parentProcessIdentifier == reaper.processIdentifier && !isReaperCandidate(candidate)
            }
            if let bestChild = selectBestCandidate(
                children,
                baselinePIDs: pendingLaunch.baselinePIDs,
                activatedPID: nil
            ) {
                return bestChild
            }
        }

        return selectBestCandidate(
            sortedReapers,
            baselinePIDs: pendingLaunch.baselinePIDs,
            activatedPID: nil
        )
    }

    private static func matchTier3WrapperWindow(
        pendingLaunch: PendingSteamLaunch,
        candidates: [ProcessCandidate],
        activatedCandidate: ProcessCandidate?
    ) -> ProcessCandidate? {
        let normalizedTitle = normalizedAlphanumeric(pendingLaunch.title)
        let onScreenCandidates = candidates.filter { candidate in
            candidate.isOnScreenWindow
                && !pendingLaunch.baselinePIDs.contains(candidate.processIdentifier)
                && !ProtectedProcessPolicy.isSystemShell(bundleIdentifier: candidate.bundleIdentifier)
        }

        var scored: [(candidate: ProcessCandidate, score: Int)] = []
        for candidate in onScreenCandidates {
            let matchesWrapper = isWrapperCandidate(candidate)
            let matchesTitle = !normalizedTitle.isEmpty && matchesLaunchTitle(candidate, normalizedLaunchTitle: normalizedTitle)

            let score: Int
            if matchesWrapper && matchesTitle {
                score = 3
            } else if matchesTitle {
                score = 2
            } else if matchesWrapper {
                score = 1
            } else {
                score = 0
            }

            if score > 0 {
                scored.append((candidate, score))
            }
        }

        guard !scored.isEmpty else {
            return nil
        }

        let activatedPID = activatedCandidate?.processIdentifier
        scored.sort { lhs, rhs in
            if lhs.score != rhs.score {
                return lhs.score > rhs.score
            }
            let lhsActivated = lhs.candidate.processIdentifier == activatedPID
            let rhsActivated = rhs.candidate.processIdentifier == activatedPID
            if lhsActivated != rhsActivated {
                return lhsActivated
            }
            return lhs.candidate.processIdentifier < rhs.candidate.processIdentifier
        }

        return scored.first?.candidate
    }

    private static func selectBestCandidate(
        _ candidates: [ProcessCandidate],
        baselinePIDs: Set<Int32>,
        activatedPID: Int32?
    ) -> ProcessCandidate? {
        guard !candidates.isEmpty else {
            return nil
        }
        return candidates.min { lhs, rhs in
            let lhsNew = !baselinePIDs.contains(lhs.processIdentifier)
            let rhsNew = !baselinePIDs.contains(rhs.processIdentifier)
            if lhsNew != rhsNew {
                return lhsNew
            }

            let lhsActivated = lhs.processIdentifier == activatedPID
            let rhsActivated = rhs.processIdentifier == activatedPID
            if lhsActivated != rhsActivated {
                return lhsActivated
            }

            if lhs.isOnScreenWindow != rhs.isOnScreenWindow {
                return lhs.isOnScreenWindow
            }

            return lhs.processIdentifier < rhs.processIdentifier
        }
    }

    private static func isReaperCandidate(_ candidate: ProcessCandidate) -> Bool {
        if let executable = candidate.executablePath,
           lastComponentLowercased(executable) == "reaper" {
            return true
        }
        if let firstArg = candidate.commandLineArguments.first,
           lastComponentLowercased(firstArg) == "reaper" {
            return true
        }
        return false
    }

    private static func reaperMatchesAppID(_ candidate: ProcessCandidate, appID: Int) -> Bool {
        guard appID > 0 else { return false }
        let tokens = candidate.commandLineArguments
            .flatMap { $0.split(whereSeparator: \.isWhitespace).map { String($0).lowercased() } }
        guard !tokens.isEmpty else { return false }

        let targetAppIDToken = "appid=\(appID)"
        return tokens.contains("steamlaunch") && tokens.contains(targetAppIDToken)
    }

    private static func isWrapperCandidate(_ candidate: ProcessCandidate) -> Bool {
        let fields = [
            candidate.executablePath,
            candidate.bundlePath,
            candidate.bundleIdentifier,
            candidate.localizedName,
            candidate.windowOwnerName
        ]
        .compactMap { $0?.lowercased() }

        for field in fields {
            for marker in wrapperMarkers where field.contains(marker) {
                return true
            }
        }
        return false
    }

    private static func matchesLaunchTitle(
        _ candidate: ProcessCandidate,
        normalizedLaunchTitle: String
    ) -> Bool {
        guard normalizedLaunchTitle.count >= 3 else {
            return false
        }
        let candidateTitles = [candidate.windowTitle, candidate.localizedName]
            .compactMap { $0 }
            .map(normalizedAlphanumeric)
            .filter { $0.count >= 3 }

        return candidateTitles.contains { candidateTitle in
            candidateTitle == normalizedLaunchTitle
                || candidateTitle.contains(normalizedLaunchTitle)
                || normalizedLaunchTitle.contains(candidateTitle)
        }
    }

    private static func normalizePath(_ path: String) -> String {
        path.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\\", with: "/")
            .lowercased()
    }

    private static func lastComponentLowercased(_ path: String) -> String {
        normalizePath(path).split(separator: "/").last.map(String.init) ?? ""
    }

    private static func normalizedAlphanumeric(_ value: String) -> String {
        String(value.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }
}

public struct SessionLifecycleEngine: Sendable {
    public static let gracefulQuitModalPrefix = "session.quit.graceful."
    public static let forceQuitModalPrefix = "session.quit.force."

    public private(set) var activeSessions: [ActiveGameSession]
    public private(set) var pendingSteamLaunches: [Int: PendingSteamLaunch]
    public private(set) var quitPhase: SessionQuitPhase
    public let gracefulTimeoutSeconds: TimeInterval
    public let pendingLaunchExpirySeconds: TimeInterval
    public let timingEpsilon: TimeInterval

    public init(
        gracefulTimeoutSeconds: TimeInterval = 5.0,
        pendingLaunchExpirySeconds: TimeInterval = 60.0,
        timingEpsilon: TimeInterval = 1e-6
    ) {
        self.activeSessions = []
        self.pendingSteamLaunches = [:]
        self.quitPhase = .idle
        self.gracefulTimeoutSeconds = gracefulTimeoutSeconds
        self.pendingLaunchExpirySeconds = pendingLaunchExpirySeconds
        self.timingEpsilon = timingEpsilon
    }

    public mutating func registerPendingSteamLaunch(_ launch: PendingSteamLaunch) {
        pendingSteamLaunches[launch.appID] = launch
    }

    @discardableResult
    public mutating func reconcileSteamCandidates(
        _ candidates: [ProcessCandidate],
        activatedCandidate: ProcessCandidate? = nil,
        at now: TimeInterval
    ) -> [ActiveGameSession] {
        // Expire stale pending Steam launches
        let expiredAppIDs = pendingSteamLaunches.values
            .filter { now - $0.launchedAt > pendingLaunchExpirySeconds + timingEpsilon }
            .map(\.appID)
        for appID in expiredAppIDs {
            pendingSteamLaunches.removeValue(forKey: appID)
        }

        let orderedPending = pendingSteamLaunches.values.sorted { lhs, rhs in
            if lhs.launchedAt != rhs.launchedAt {
                return lhs.launchedAt < rhs.launchedAt
            }
            return lhs.appID < rhs.appID
        }

        var claimedPIDs = Set(activeSessions.compactMap(\.processIdentifier))
        var newlyAttributed: [ActiveGameSession] = []

        for pending in orderedPending {
            let unclaimedCandidates = candidates.filter { !claimedPIDs.contains($0.processIdentifier) }
            let unclaimedActivated: ProcessCandidate?
            if let activated = activatedCandidate, !claimedPIDs.contains(activated.processIdentifier) {
                unclaimedActivated = activated
            } else {
                unclaimedActivated = nil
            }

            guard let match = SteamProcessAttributionPolicy.attribute(
                pendingLaunch: pending,
                candidates: unclaimedCandidates,
                activatedCandidate: unclaimedActivated,
                now: now
            ) else {
                continue
            }

            let isProtected = ProtectedProcessPolicy.isProtected(candidate: match.candidate)
            let session = ActiveGameSession(
                id: ActiveGameSession.steamSessionID(appID: pending.appID),
                title: pending.title,
                ecosystem: .steam,
                processIdentifier: match.candidate.processIdentifier,
                bundleIdentifier: match.candidate.bundleIdentifier,
                executablePath: match.candidate.executablePath,
                steamAppID: pending.appID,
                xboxSessionID: nil,
                backendDisplayName: "Steam",
                attributionTier: match.tier,
                startedAt: pending.startedWallDate,
                canForceQuit: !isProtected,
                isProtectedHelper: isProtected
            )

            upsertSession(session)
            pendingSteamLaunches.removeValue(forKey: pending.appID)
            claimedPIDs.insert(match.candidate.processIdentifier)
            newlyAttributed.append(session)
        }

        return newlyAttributed
    }

    @discardableResult
    public mutating func upsertXboxSession(_ xboxSession: XboxActiveStreamSession) -> ActiveGameSession {
        let canForceQuit = xboxSession.backendKind != .wkWebView && xboxSession.processIdentifier != nil
        let session = ActiveGameSession(
            id: ActiveGameSession.xboxSessionID(xboxSession.id),
            title: xboxSession.mode.displayName,
            ecosystem: xboxSession.mode.ecosystem,
            processIdentifier: xboxSession.processIdentifier,
            bundleIdentifier: nil,
            executablePath: nil,
            steamAppID: nil,
            xboxSessionID: xboxSession.id,
            backendDisplayName: xboxSession.backendDisplayName,
            attributionTier: .directRunner,
            startedAt: xboxSession.startedAt,
            canForceQuit: canForceQuit,
            isProtectedHelper: false
        )
        upsertSession(session)
        return session
    }

    public mutating func upsertSession(_ session: ActiveGameSession) {
        if let existingIndex = activeSessions.firstIndex(where: { $0.id == session.id }) {
            activeSessions[existingIndex] = session
        } else {
            activeSessions.append(session)
        }
        sortActiveSessions()
    }

    @discardableResult
    public mutating func handleProcessTerminated(
        processIdentifier: Int32,
        overlayIsVisible: Bool
    ) -> SessionTerminationOutcome {
        guard let index = activeSessions.firstIndex(where: { $0.processIdentifier == processIdentifier }) else {
            return SessionTerminationOutcome()
        }

        let removed = activeSessions.remove(at: index)
        let clearedQuitPhase = clearQuitPhaseIfMatching(sessionID: removed.id)
        return SessionTerminationOutcome(
            removedSession: removed,
            clearedQuitPhase: clearedQuitPhase,
            shouldAutoReturnToOverlay: !overlayIsVisible
        )
    }

    @discardableResult
    public mutating func handleXboxSessionExited(
        xboxSessionID: UUID,
        overlayIsVisible: Bool
    ) -> SessionTerminationOutcome {
        let canonicalID = ActiveGameSession.xboxSessionID(xboxSessionID)
        guard let index = activeSessions.firstIndex(where: {
            $0.xboxSessionID == xboxSessionID || $0.id == canonicalID
        }) else {
            return SessionTerminationOutcome()
        }

        let removed = activeSessions.remove(at: index)
        let clearedQuitPhase = clearQuitPhaseIfMatching(sessionID: removed.id)
        return SessionTerminationOutcome(
            removedSession: removed,
            clearedQuitPhase: clearedQuitPhase,
            shouldAutoReturnToOverlay: !overlayIsVisible
        )
    }

    @discardableResult
    public mutating func beginQuitFlow(forSessionID sessionID: String) -> SessionQuitEffect {
        guard let session = activeSessions.first(where: { $0.id == sessionID }) else {
            return .none
        }

        guard ProtectedProcessPolicy.canSafelyTerminate(session) else {
            return .blockedProtectedProcess(
                reason: "Cannot terminate protected process '\(session.title)' to preserve Steam Cloud sync and MacGameBar stability."
            )
        }

        quitPhase = .confirmGraceful(session: session)
        let modal = ConfirmationModalState(
            id: Self.gracefulQuitModalPrefix + session.id,
            title: "Quit \(session.title)?",
            message: "MacGameBar will ask \(session.title) to save and exit cleanly.",
            confirmLabel: session.ecosystem == .steam ? "Quit Game" : "End Stream",
            cancelLabel: "Cancel",
            isDestructive: true,
            sourceNodeID: FocusNodeID(rawValue: "session.\(session.id)")
        )
        return .presentModal(modal)
    }

    @discardableResult
    public mutating func confirmGracefulQuit(at now: TimeInterval) -> SessionQuitEffect {
        guard case .confirmGraceful(let session) = quitPhase else {
            return .none
        }

        guard ProtectedProcessPolicy.canSafelyTerminate(session) else {
            quitPhase = .idle
            return .blockedProtectedProcess(
                reason: "Cannot terminate protected process '\(session.title)' to preserve Steam Cloud sync and MacGameBar stability."
            )
        }

        let deadline = now + gracefulTimeoutSeconds
        quitPhase = .terminating(session: session, deadline: deadline)
        return .executeGracefulTerminate(session: session, timeoutDeadline: deadline)
    }

    @discardableResult
    public mutating func tickQuitTimeout(
        at now: TimeInterval,
        isSessionStillAlive: Bool
    ) -> SessionQuitEffect {
        guard case .terminating(let session, let deadline) = quitPhase else {
            return .none
        }

        if !isSessionStillAlive {
            activeSessions.removeAll { $0.id == session.id }
            quitPhase = .idle
            return .completed(sessionID: session.id)
        }

        if now < deadline - timingEpsilon {
            return .none
        }

        guard ProtectedProcessPolicy.canSafelyTerminate(session) else {
            quitPhase = .idle
            return .blockedProtectedProcess(
                reason: "Force Quit blocked for protected process '\(session.title)' to preserve Steam Cloud sync and MacGameBar stability."
            )
        }

        guard session.canForceQuit else {
            quitPhase = .idle
            return .blockedProtectedProcess(
                reason: "Force Quit is unavailable for in-process session '\(session.title)'."
            )
        }

        quitPhase = .confirmForceQuit(session: session)
        let secondsLabel = Int(gracefulTimeoutSeconds.rounded())
        let modal = ConfirmationModalState(
            id: Self.forceQuitModalPrefix + session.id,
            title: "Force Quit \(session.title)?",
            message: "\(session.title) did not exit after \(secondsLabel) seconds. Force quitting may discard unsaved progress. Steam Cloud sync remains protected.",
            confirmLabel: "Force Quit",
            cancelLabel: "Cancel",
            isDestructive: true,
            sourceNodeID: FocusNodeID(rawValue: "session.\(session.id)")
        )
        return .presentModal(modal)
    }

    @discardableResult
    public mutating func confirmForceQuit() -> SessionQuitEffect {
        guard case .confirmForceQuit(let session) = quitPhase else {
            return .none
        }

        guard session.canForceQuit, ProtectedProcessPolicy.canSafelyTerminate(session) else {
            quitPhase = .idle
            return .blockedProtectedProcess(
                reason: "Force Quit blocked for '\(session.title)'."
            )
        }

        quitPhase = .idle
        return .executeForceTerminate(session: session)
    }

    public mutating func cancelQuitFlow() {
        quitPhase = .idle
    }

    // MARK: - Private Helpers

    private mutating func sortActiveSessions() {
        activeSessions.sort { lhs, rhs in
            if lhs.startedAt != rhs.startedAt {
                return lhs.startedAt > rhs.startedAt
            }
            return lhs.id < rhs.id
        }
    }

    private mutating func clearQuitPhaseIfMatching(sessionID: String) -> Bool {
        if quitPhase.activeSession?.id == sessionID {
            quitPhase = .idle
            return true
        }
        return false
    }
}
