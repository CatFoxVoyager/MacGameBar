import AppKit
import CoreGraphics
import Darwin
import Foundation
import OSLog
import MacGameBarCore

public final class SessionManagerService: SessionManaging, @unchecked Sendable {
    private static let reconciliationIntervalMilliseconds: UInt64 = 500
    private static let maxProcArgsBufferBytes = 65_536
    private static let maxPIDPathBufferSize = 4 * Int(MAXPATHLEN)
    private static let maxProcArgsCount = 64
    private static let maxSteamChildDepth = 2
    private static let maxSteamChildCount = 64
    private static let protectedSystemExecutableNames: Set<String> = [
        "windowserver",
        "loginwindow",
        "finder",
        "dock",
        "launchd",
        "systemuiserver",
        "controlcenter",
        "notificationcenterui"
    ]

    private struct CandidateBuilder {
        let processIdentifier: Int32
        var parentProcessIdentifier: Int32?
        var bundleIdentifier: String?
        var localizedName: String?
        var bundlePath: String?
        var executablePath: String?
        var commandLineArguments: [String] = []
        var isOnScreenWindow: Bool = false
        var windowTitle: String?
        var windowOwnerName: String?

        func build() -> ProcessCandidate {
            ProcessCandidate(
                processIdentifier: processIdentifier,
                parentProcessIdentifier: parentProcessIdentifier,
                bundleIdentifier: bundleIdentifier,
                localizedName: localizedName,
                bundlePath: bundlePath,
                executablePath: executablePath,
                commandLineArguments: commandLineArguments,
                isOnScreenWindow: isOnScreenWindow,
                windowTitle: windowTitle,
                windowOwnerName: windowOwnerName
            )
        }
    }

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "SessionManagerService"
    )
    private let xboxFocusHandler: (@Sendable (XboxActiveStreamSession) async -> Bool)?
    private let xboxTerminateHandler: (@Sendable (XboxActiveStreamSession) async -> Void)?
    private let clock: any MonotonicClock
    private let stateLock = NSLock()

    private var engine: SessionLifecycleEngine
    private var xboxSessions: [UUID: XboxActiveStreamSession] = [:]
    private var overlayIsVisible: Bool = false
    private var isStarted: Bool = false
    private var observerTokens: [NSObjectProtocol] = []
    private var reconciliationTask: Task<Void, Never>?
    private var sessionContinuations: [UUID: AsyncStream<[ActiveGameSession]>.Continuation] = [:]
    private var autoReturnContinuations: [UUID: AsyncStream<ActiveGameSession>.Continuation] = [:]

    public init(
        xboxFocusHandler: (@Sendable (XboxActiveStreamSession) async -> Bool)? = nil,
        xboxTerminateHandler: (@Sendable (XboxActiveStreamSession) async -> Void)? = nil,
        clock: any MonotonicClock = SystemMonotonicClock(),
        gracefulTimeoutSeconds: TimeInterval = 5.0,
        pendingLaunchExpirySeconds: TimeInterval = 60.0
    ) {
        self.xboxFocusHandler = xboxFocusHandler
        self.xboxTerminateHandler = xboxTerminateHandler
        self.clock = clock
        self.engine = SessionLifecycleEngine(
            gracefulTimeoutSeconds: gracefulTimeoutSeconds,
            pendingLaunchExpirySeconds: pendingLaunchExpirySeconds
        )
    }

    deinit {
        let cleanup = detachAllStateForDeinit()
        cleanup.reconciliationTask?.cancel()
        for token in cleanup.observerTokens {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
        for continuation in cleanup.sessionContinuations {
            continuation.finish()
        }
        for continuation in cleanup.autoReturnContinuations {
            continuation.finish()
        }
    }

    public var sessionsStream: AsyncStream<[ActiveGameSession]> {
        let id = UUID()
        return AsyncStream { [weak self] continuation in
            guard let self else {
                continuation.finish()
                return
            }

            let snapshot: [ActiveGameSession] = self.stateLock.withLock {
                self.sessionContinuations[id] = continuation
                return self.engine.activeSessions
            }

            continuation.yield(snapshot)

            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.stateLock.withLock {
                    _ = self.sessionContinuations.removeValue(forKey: id)
                }
            }
        }
    }

    public var autoReturnStream: AsyncStream<ActiveGameSession> {
        let id = UUID()
        return AsyncStream { [weak self] continuation in
            guard let self else {
                continuation.finish()
                return
            }

            self.stateLock.withLock {
                self.autoReturnContinuations[id] = continuation
            }

            continuation.onTermination = { [weak self] _ in
                guard let self else { return }
                self.stateLock.withLock {
                    _ = self.autoReturnContinuations.removeValue(forKey: id)
                }
            }
        }
    }

    public func start() {
        let shouldRegister: Bool = stateLock.withLock {
            guard !isStarted else { return false }
            isStarted = true
            return true
        }
        guard shouldRegister else { return }

        let center = NSWorkspace.shared.notificationCenter
        let launchToken = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                self?.handleApplicationLaunched(app)
            }
        }

        let activateToken = center.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                self?.handleApplicationActivated(app)
            }
        }

        let terminateToken = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated {
                self?.handleApplicationTerminated(app)
            }
        }

        let tokens = [launchToken, activateToken, terminateToken]
        let stillStarted: Bool = stateLock.withLock {
            guard isStarted else { return false }
            observerTokens = tokens
            return true
        }

        if !stillStarted {
            for token in tokens {
                center.removeObserver(token)
            }
            return
        }

        logger.info("SessionManagerService started passive NSWorkspace session observers")
    }

    public func stop() {
        let cleanup: (tokens: [NSObjectProtocol], task: Task<Void, Never>?) = stateLock.withLock {
            isStarted = false
            let tokens = observerTokens
            observerTokens.removeAll()
            let task = reconciliationTask
            reconciliationTask = nil
            return (tokens, task)
        }

        cleanup.task?.cancel()
        let center = NSWorkspace.shared.notificationCenter
        for token in cleanup.tokens {
            center.removeObserver(token)
        }
        logger.info("SessionManagerService stopped")
    }

    public func currentSessions() -> [ActiveGameSession] {
        stateLock.withLock {
            engine.activeSessions
        }
    }

    public func registerPendingSteamLaunch(
        appID: Int,
        title: String,
        installDirectoryName: String?,
        libraryRootPath: String?
    ) {
        guard appID > 0 else { return }

        let baselinePIDs = captureBaselinePIDs()
        let launch = PendingSteamLaunch(
            appID: appID,
            title: title,
            installDirectoryName: installDirectoryName,
            libraryRootPath: libraryRootPath,
            launchedAt: clock.now,
            startedWallDate: clock.wallDate,
            baselinePIDs: baselinePIDs
        )

        let shouldStartLoop: Bool = stateLock.withLock {
            engine.registerPendingSteamLaunch(launch)
            return reconciliationTask == nil
        }

        logger.info(
            "Registered pending Steam launch for '\(title, privacy: .public)' (appID=\(appID, privacy: .public), baselinePIDs=\(baselinePIDs.count, privacy: .public))"
        )

        if shouldStartLoop {
            startPendingReconciliationLoop()
        }
    }

    public func registerActiveXboxSession(_ session: XboxActiveStreamSession) {
        let updatedSessions: [ActiveGameSession] = stateLock.withLock {
            xboxSessions[session.id] = session
            _ = engine.upsertXboxSession(session)
            return engine.activeSessions
        }

        broadcastSessions(updatedSessions)
        logger.info(
            "Registered active Xbox session '\(session.mode.displayName, privacy: .public)' (backend=\(session.backendDisplayName, privacy: .public))"
        )
    }

    public func unregisterXboxSession(id: UUID) {
        let result: (outcome: SessionTerminationOutcome, sessions: [ActiveGameSession]) = stateLock.withLock {
            _ = xboxSessions.removeValue(forKey: id)
            let outcome = engine.handleXboxSessionExited(
                xboxSessionID: id,
                overlayIsVisible: overlayIsVisible
            )
            return (outcome, engine.activeSessions)
        }

        if let removed = result.outcome.removedSession {
            broadcastSessions(result.sessions)
            logger.info(
                "Unregistered Xbox session '\(removed.title, privacy: .public)' (autoReturn=\(result.outcome.shouldAutoReturnToOverlay, privacy: .public))"
            )
            if result.outcome.shouldAutoReturnToOverlay {
                emitAutoReturn(removed)
            }
        }
    }

    public func setOverlayVisibility(_ isVisible: Bool) {
        stateLock.withLock {
            overlayIsVisible = isVisible
        }
    }

    public func focusSession(_ session: ActiveGameSession) async -> Bool {
        if let xboxID = session.xboxSessionID {
            let xboxSession: XboxActiveStreamSession? = stateLock.withLock {
                xboxSessions[xboxID]
            }
            guard let xboxSession, let xboxFocusHandler else {
                logger.warning("Could not focus Xbox session '\(session.title, privacy: .public)': runner unavailable")
                return false
            }
            return await xboxFocusHandler(xboxSession)
        }

        guard let pid = session.processIdentifier, pid > 0 else {
            return false
        }

        return await MainActor.run {
            guard let runningApp = NSRunningApplication(processIdentifier: pid),
                  !runningApp.isTerminated else {
                return false
            }
            return runningApp.activate()
        }
    }

    public func requestGracefulTerminate(_ session: ActiveGameSession) async -> Bool {
        guard ProtectedProcessPolicy.canSafelyTerminate(session) else {
            logger.warning("Blocked graceful terminate for protected session '\(session.title, privacy: .public)'")
            return false
        }

        if let xboxID = session.xboxSessionID {
            let xboxSession: XboxActiveStreamSession? = stateLock.withLock {
                xboxSessions[xboxID]
            }
            guard let xboxSession, let xboxTerminateHandler else {
                return false
            }
            await xboxTerminateHandler(xboxSession)
            logger.info("Requested graceful termination for Xbox session '\(session.title, privacy: .public)'")
            return true
        }

        guard let pid = session.processIdentifier, pid > 0 else {
            return false
        }

        let logger = self.logger
        return await MainActor.run {
            if Self.liveProcessIsProtected(pid) {
                logger.warning(
                    "TOCTOU guard blocked graceful terminate for live protected PID \(pid, privacy: .public) ('\(session.title, privacy: .public)')"
                )
                return false
            }

            if let runningApp = NSRunningApplication(processIdentifier: pid) {
                if runningApp.isTerminated {
                    return true
                }
                let sent = runningApp.terminate()
                logger.info(
                    "Requested NSRunningApplication.terminate() for '\(session.title, privacy: .public)' (pid=\(pid, privacy: .public), accepted=\(sent, privacy: .public))"
                )
                return sent
            }

            // Wrapper process (e.g. Wine/CrossOver) not represented by NSRunningApplication
            guard Self.isPOSIXProcessAlive(pid), !Self.liveProcessIsProtected(pid) else {
                return false
            }
            let result = Darwin.kill(pid, SIGTERM)
            logger.info(
                "Sent SIGTERM to verified non-protected wrapper PID \(pid, privacy: .public) for '\(session.title, privacy: .public)' (result=\(result, privacy: .public))"
            )
            return result == 0
        }
    }

    public func requestForceTerminate(_ session: ActiveGameSession) async -> Bool {
        guard session.canForceQuit, ProtectedProcessPolicy.canSafelyTerminate(session) else {
            logger.warning("Blocked force terminate for protected or in-process session '\(session.title, privacy: .public)'")
            return false
        }

        guard let pid = session.processIdentifier, pid > 0 else {
            return false
        }

        let logger = self.logger
        return await MainActor.run {
            if Self.liveProcessIsProtected(pid) {
                logger.warning(
                    "TOCTOU guard blocked force terminate for live protected PID \(pid, privacy: .public) ('\(session.title, privacy: .public)')"
                )
                return false
            }

            if let runningApp = NSRunningApplication(processIdentifier: pid) {
                if runningApp.isTerminated {
                    return true
                }
                let sent = runningApp.forceTerminate()
                logger.notice(
                    "Requested NSRunningApplication.forceTerminate() for '\(session.title, privacy: .public)' (pid=\(pid, privacy: .public), accepted=\(sent, privacy: .public))"
                )
                return sent
            }

            guard Self.isPOSIXProcessAlive(pid), !Self.liveProcessIsProtected(pid) else {
                return false
            }
            let result = Darwin.kill(pid, SIGKILL)
            logger.notice(
                "Sent SIGKILL to verified non-protected wrapper PID \(pid, privacy: .public) for '\(session.title, privacy: .public)' (result=\(result, privacy: .public))"
            )
            return result == 0
        }
    }

    public func isSessionAlive(_ session: ActiveGameSession) -> Bool {
        if let xboxID = session.xboxSessionID {
            let isTracked: Bool = stateLock.withLock {
                xboxSessions[xboxID] != nil
            }
            guard isTracked else { return false }

            if let pid = session.processIdentifier,
               pid > 0,
               pid != ProcessInfo.processInfo.processIdentifier {
                return Self.isExternalPIDAlive(pid)
            }
            return true
        }

        guard let pid = session.processIdentifier, pid > 0 else {
            return false
        }
        return Self.isExternalPIDAlive(pid)
    }

    // MARK: - NSWorkspace Notification Handlers

    @MainActor
    private func handleApplicationLaunched(_ app: NSRunningApplication?) {
        _ = app
        guard hasPendingSteamLaunches() else { return }
        reconcilePendingLaunchesOnMainActor(activatedApp: nil)
    }

    @MainActor
    private func handleApplicationActivated(_ app: NSRunningApplication?) {
        guard hasPendingSteamLaunches() else { return }
        reconcilePendingLaunchesOnMainActor(activatedApp: app)
    }

    @MainActor
    private func handleApplicationTerminated(_ app: NSRunningApplication?) {
        guard let pid = app?.processIdentifier, pid > 0 else { return }

        let result: (outcome: SessionTerminationOutcome, sessions: [ActiveGameSession]) = stateLock.withLock {
            let outcome = engine.handleProcessTerminated(
                processIdentifier: pid,
                overlayIsVisible: overlayIsVisible
            )
            if let xboxID = outcome.removedSession?.xboxSessionID {
                _ = xboxSessions.removeValue(forKey: xboxID)
            }
            return (outcome, engine.activeSessions)
        }

        if let removed = result.outcome.removedSession {
            broadcastSessions(result.sessions)
            logger.info(
                "Tracked session '\(removed.title, privacy: .public)' exited (pid=\(pid, privacy: .public), autoReturn=\(result.outcome.shouldAutoReturnToOverlay, privacy: .public))"
            )
            if result.outcome.shouldAutoReturnToOverlay {
                emitAutoReturn(removed)
            }
        }
    }

    // MARK: - Pending Steam Launch Reconciliation

    private func startPendingReconciliationLoop() {
        let task = Task(priority: .utility) { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(Self.reconciliationIntervalMilliseconds))
                guard let self, !Task.isCancelled else { break }
                guard self.hasPendingSteamLaunches() else { break }

                await MainActor.run {
                    self.reconcilePendingLaunchesOnMainActor(activatedApp: nil)
                }

                if !self.hasPendingSteamLaunches() {
                    break
                }
            }

            guard let self else { return }
            self.stateLock.withLock {
                if self.engine.pendingSteamLaunches.isEmpty {
                    self.reconciliationTask = nil
                }
            }
        }

        stateLock.withLock {
            reconciliationTask?.cancel()
            reconciliationTask = task
        }
    }

    @MainActor
    private func reconcilePendingLaunchesOnMainActor(activatedApp: NSRunningApplication?) {
        guard hasPendingSteamLaunches() else { return }

        let snapshot = collectProcessCandidates(activatedApp: activatedApp)
        let now = clock.now

        let result: (
            newlyAttributed: [ActiveGameSession],
            sessions: [ActiveGameSession],
            pendingEmpty: Bool,
            taskToCancel: Task<Void, Never>?
        ) = stateLock.withLock {
            let attributed = engine.reconcileSteamCandidates(
                snapshot.candidates,
                activatedCandidate: snapshot.activatedCandidate,
                at: now
            )
            let pendingEmpty = engine.pendingSteamLaunches.isEmpty
            let taskToCancel: Task<Void, Never>?
            if pendingEmpty {
                taskToCancel = reconciliationTask
                reconciliationTask = nil
            } else {
                taskToCancel = nil
            }
            return (attributed, engine.activeSessions, pendingEmpty, taskToCancel)
        }

        if result.pendingEmpty {
            result.taskToCancel?.cancel()
        }

        if !result.newlyAttributed.isEmpty {
            broadcastSessions(result.sessions)
            for session in result.newlyAttributed {
                logger.info(
                    "Attributed Steam session '\(session.title, privacy: .public)' (pid=\(session.processIdentifier ?? 0, privacy: .public), tier=\(session.attributionTier.displayLabel, privacy: .public))"
                )
            }
        }
    }

    private func hasPendingSteamLaunches() -> Bool {
        stateLock.withLock {
            !engine.pendingSteamLaunches.isEmpty
        }
    }

    // MARK: - Process & Window Inspection

    private func captureBaselinePIDs() -> Set<Int32> {
        var pids: Set<Int32> = []
        for app in NSWorkspace.shared.runningApplications where !app.isTerminated && app.processIdentifier > 0 {
            pids.insert(app.processIdentifier)
        }
        for window in Self.onScreenWindowEntries() {
            pids.insert(window.ownerPID)
        }
        return pids
    }

    @MainActor
    private func collectProcessCandidates(
        activatedApp: NSRunningApplication?
    ) -> (candidates: [ProcessCandidate], activatedCandidate: ProcessCandidate?) {
        var builders: [Int32: CandidateBuilder] = [:]
        var steamRootPIDs: [Int32] = []

        for app in NSWorkspace.shared.runningApplications where !app.isTerminated && app.processIdentifier > 0 {
            let pid = app.processIdentifier
            let execPath = app.executableURL?.path ?? Self.executablePath(for: pid)
            let builder = CandidateBuilder(
                processIdentifier: pid,
                parentProcessIdentifier: nil,
                bundleIdentifier: app.bundleIdentifier,
                localizedName: app.localizedName,
                bundlePath: app.bundleURL?.path,
                executablePath: execPath
            )
            builders[pid] = builder

            if Self.isSteamClientProcess(bundleIdentifier: app.bundleIdentifier, executablePath: execPath) {
                steamRootPIDs.append(pid)
            }
        }

        // Enrich with on-screen windows (including Rosetta 2 / Wine / CrossOver wrapper PIDs)
        for window in Self.onScreenWindowEntries() {
            let pid = window.ownerPID
            if var existing = builders[pid] {
                existing.isOnScreenWindow = true
                if existing.windowTitle == nil, let title = window.windowTitle {
                    existing.windowTitle = title
                }
                if existing.windowOwnerName == nil, let ownerName = window.ownerName {
                    existing.windowOwnerName = ownerName
                }
                builders[pid] = existing
            } else {
                let execPath = Self.executablePath(for: pid)
                let ppid = Self.parentProcessIdentifier(for: pid)
                builders[pid] = CandidateBuilder(
                    processIdentifier: pid,
                    parentProcessIdentifier: ppid,
                    bundleIdentifier: nil,
                    localizedName: window.ownerName,
                    bundlePath: nil,
                    executablePath: execPath,
                    commandLineArguments: [],
                    isOnScreenWindow: true,
                    windowTitle: window.windowTitle,
                    windowOwnerName: window.ownerName
                )
            }
        }

        // Inspect Steam child processes (e.g. Valve reaper SteamLaunch AppId=<id> -> game child PID)
        var visitedPIDs = Set(steamRootPIDs)
        var queue: [(pid: Int32, depth: Int)] = steamRootPIDs.map { ($0, 0) }
        var discoveredCount = 0

        while !queue.isEmpty && discoveredCount < Self.maxSteamChildCount {
            let current = queue.removeFirst()
            guard current.depth < Self.maxSteamChildDepth else { continue }

            let childPIDs = Self.childProcessIdentifiers(of: current.pid)
            for childPID in childPIDs where childPID > 0 {
                guard discoveredCount < Self.maxSteamChildCount else { break }
                if !visitedPIDs.insert(childPID).inserted {
                    continue
                }
                discoveredCount += 1

                let execPath = Self.executablePath(for: childPID)
                let shouldReadArgs = current.depth == 0 || Self.isReaperExecutable(execPath)
                let args = shouldReadArgs ? Self.commandLineArguments(for: childPID) : []

                if var existing = builders[childPID] {
                    existing.parentProcessIdentifier = current.pid
                    if existing.executablePath == nil {
                        existing.executablePath = execPath
                    }
                    if existing.commandLineArguments.isEmpty && !args.isEmpty {
                        existing.commandLineArguments = args
                    }
                    builders[childPID] = existing
                } else {
                    builders[childPID] = CandidateBuilder(
                        processIdentifier: childPID,
                        parentProcessIdentifier: current.pid,
                        bundleIdentifier: nil,
                        localizedName: nil,
                        bundlePath: nil,
                        executablePath: execPath,
                        commandLineArguments: args
                    )
                }

                if current.depth + 1 < Self.maxSteamChildDepth {
                    queue.append((childPID, current.depth + 1))
                }
            }
        }

        let candidates = builders.values
            .map { $0.build() }
            .sorted { $0.processIdentifier < $1.processIdentifier }

        let activatedCandidate: ProcessCandidate?
        if let activatedApp, activatedApp.processIdentifier > 0 {
            let pid = activatedApp.processIdentifier
            if let existing = builders[pid] {
                activatedCandidate = existing.build()
            } else {
                activatedCandidate = ProcessCandidate(
                    processIdentifier: pid,
                    parentProcessIdentifier: Self.parentProcessIdentifier(for: pid),
                    bundleIdentifier: activatedApp.bundleIdentifier,
                    localizedName: activatedApp.localizedName,
                    bundlePath: activatedApp.bundleURL?.path,
                    executablePath: activatedApp.executableURL?.path ?? Self.executablePath(for: pid)
                )
            }
        } else {
            activatedCandidate = nil
        }

        return (candidates, activatedCandidate)
    }

    // MARK: - Live Protection & Darwin Process Helpers

    @MainActor
    private static func liveProcessIsProtected(_ pid: Int32) -> Bool {
        if pid <= 1 || pid == ProcessInfo.processInfo.processIdentifier {
            return true
        }

        let runningApp = NSRunningApplication(processIdentifier: pid)
        let liveBundleID = runningApp?.bundleIdentifier
        let liveBundlePath = runningApp?.bundleURL?.path
        let liveLocalizedName = runningApp?.localizedName
        let liveExecutablePath = runningApp?.executableURL?.path ?? executablePath(for: pid)

        let candidate = ProcessCandidate(
            processIdentifier: pid,
            bundleIdentifier: liveBundleID,
            localizedName: liveLocalizedName,
            bundlePath: liveBundlePath,
            executablePath: liveExecutablePath
        )

        if ProtectedProcessPolicy.isProtected(candidate: candidate) {
            return true
        }

        if ProtectedProcessPolicy.isSystemShell(bundleIdentifier: liveBundleID) {
            return true
        }

        if let executableName = lastPathComponentLowercased(liveExecutablePath),
           protectedSystemExecutableNames.contains(executableName) {
            return true
        }

        if let normalizedName = liveLocalizedName?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           protectedSystemExecutableNames.contains(normalizedName) {
            return true
        }

        return false
    }

    private static func isExternalPIDAlive(_ pid: Int32) -> Bool {
        guard pid > 0 else { return false }
        if let runningApp = NSRunningApplication(processIdentifier: pid) {
            return !runningApp.isTerminated
        }
        return isPOSIXProcessAlive(pid)
    }

    private static func isPOSIXProcessAlive(_ pid: Int32) -> Bool {
        guard pid > 0 else { return false }
        if Darwin.kill(pid, 0) == 0 {
            return true
        }
        return Darwin.errno == EPERM
    }

    private struct OnScreenWindowEntry {
        let ownerPID: Int32
        let windowTitle: String?
        let ownerName: String?
    }

    private static func onScreenWindowEntries() -> [OnScreenWindowEntry] {
        guard let rawInfo = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        var entries: [OnScreenWindowEntry] = []
        entries.reserveCapacity(rawInfo.count)

        for info in rawInfo {
            guard let pidNumber = info[kCGWindowOwnerPID as String] as? NSNumber else {
                continue
            }
            let pid = pidNumber.int32Value
            guard pid > 0 else { continue }

            let rawTitle = (info[kCGWindowName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let title = rawTitle?.isEmpty == false ? rawTitle : nil

            let rawOwner = (info[kCGWindowOwnerName as String] as? String)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let owner = rawOwner?.isEmpty == false ? rawOwner : nil

            entries.append(OnScreenWindowEntry(ownerPID: pid, windowTitle: title, ownerName: owner))
        }

        return entries
    }

    private static func executablePath(for pid: Int32) -> String? {
        guard pid > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: maxPIDPathBufferSize)
        let length = buffer.withUnsafeMutableBufferPointer { pointer -> Int32 in
            guard let baseAddress = pointer.baseAddress else { return 0 }
            return Darwin.proc_pidpath(pid, baseAddress, UInt32(pointer.count))
        }
        guard length > 0 else { return nil }
        let byteCount = min(Int(length), buffer.count - 1)
        let bytes = buffer.prefix(byteCount).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private static func parentProcessIdentifier(for pid: Int32) -> Int32? {
        guard pid > 0 else { return nil }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.stride)
        let result = Darwin.proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size)
        guard result == size else { return nil }
        let ppid = Int32(info.pbi_ppid)
        return ppid > 0 ? ppid : nil
    }

    private static func childProcessIdentifiers(of pid: Int32) -> [Int32] {
        guard pid > 0 else { return [] }
        var buffer = [pid_t](repeating: 0, count: 128)
        let bufferByteSize = Int32(buffer.count * MemoryLayout<pid_t>.stride)
        let rawCount = buffer.withUnsafeMutableBufferPointer { pointer -> Int32 in
            guard let baseAddress = pointer.baseAddress else { return 0 }
            return Darwin.proc_listchildpids(pid, baseAddress, bufferByteSize)
        }
        guard rawCount > 0 else { return [] }
        let upperBound = min(Int(rawCount), buffer.count)
        return buffer.prefix(upperBound).filter { $0 > 0 }
    }

    private static func commandLineArguments(for pid: Int32) -> [String] {
        guard pid > 0 else { return [] }

        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size: Int = 0
        guard Darwin.sysctl(&mib, UInt32(mib.count), nil, &size, nil, 0) == 0,
              size > MemoryLayout<Int32>.size else {
            return []
        }

        let boundedSize = min(size, maxProcArgsBufferBytes)
        var buffer = [UInt8](repeating: 0, count: boundedSize)
        var actualSize = boundedSize
        guard Darwin.sysctl(&mib, UInt32(mib.count), &buffer, &actualSize, nil, 0) == 0,
              actualSize >= MemoryLayout<Int32>.size,
              actualSize <= buffer.count else {
            return []
        }

        let rawArgc: Int32 = buffer.withUnsafeBytes { rawBuffer in
            rawBuffer.loadUnaligned(as: Int32.self)
        }
        let argc = max(0, min(Int(rawArgc), maxProcArgsCount))
        guard argc > 0 else { return [] }

        var index = MemoryLayout<Int32>.size
        // Skip executable path
        while index < actualSize && buffer[index] != 0 {
            index += 1
        }
        // Skip NUL padding between executable path and argv[0]
        while index < actualSize && buffer[index] == 0 {
            index += 1
        }

        var arguments: [String] = []
        arguments.reserveCapacity(argc)

        for _ in 0..<argc {
            guard index < actualSize else { break }
            let start = index
            while index < actualSize && buffer[index] != 0 {
                index += 1
            }
            if index > start {
                let argument = String(decoding: buffer[start..<index], as: UTF8.self)
                arguments.append(argument)
            }
            if index < actualSize {
                index += 1
            }
        }

        return arguments
    }

    private static func isSteamClientProcess(bundleIdentifier: String?, executablePath: String?) -> Bool {
        if let bundleID = bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           bundleID == "com.valvesoftware.steam" {
            return true
        }
        if let executableName = lastPathComponentLowercased(executablePath),
           executableName == "steam_osx" || executableName == "steam" {
            return true
        }
        return false
    }

    private static func isReaperExecutable(_ executablePath: String?) -> Bool {
        lastPathComponentLowercased(executablePath) == "reaper"
    }

    private static func lastPathComponentLowercased(_ path: String?) -> String? {
        guard let path else { return nil }
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return trimmed.split(separator: "/").last.map { String($0).lowercased() }
    }

    // MARK: - Broadcasting & Cleanup

    private func broadcastSessions(_ sessions: [ActiveGameSession]) {
        let continuations: [AsyncStream<[ActiveGameSession]>.Continuation] = stateLock.withLock {
            Array(sessionContinuations.values)
        }
        for continuation in continuations {
            continuation.yield(sessions)
        }
    }

    private func emitAutoReturn(_ exitedSession: ActiveGameSession) {
        let continuations: [AsyncStream<ActiveGameSession>.Continuation] = stateLock.withLock {
            Array(autoReturnContinuations.values)
        }
        for continuation in continuations {
            continuation.yield(exitedSession)
        }
    }

    private func detachAllStateForDeinit() -> (
        observerTokens: [NSObjectProtocol],
        reconciliationTask: Task<Void, Never>?,
        sessionContinuations: [AsyncStream<[ActiveGameSession]>.Continuation],
        autoReturnContinuations: [AsyncStream<ActiveGameSession>.Continuation]
    ) {
        stateLock.withLock {
            isStarted = false
            let tokens = observerTokens
            observerTokens.removeAll()
            let task = reconciliationTask
            reconciliationTask = nil
            let sessions = Array(sessionContinuations.values)
            sessionContinuations.removeAll()
            let returns = Array(autoReturnContinuations.values)
            autoReturnContinuations.removeAll()
            return (tokens, task, sessions, returns)
        }
    }
}
