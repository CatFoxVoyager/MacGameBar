import Foundation
import Testing
import MacGameBarCore

@Suite("SessionLifecycleEngine Quit Escalation & Auto-Return Tests")
struct SessionLifecycleEngineTests {
    @Test("Reconciles Steam launches and Xbox active sessions sorted most-recent first and expires stale pending launches")
    func reconcilesSteamAndXboxSessionsSortedMostRecentFirst() {
        var engine = SessionLifecycleEngine(gracefulTimeoutSeconds: 5.0, pendingLaunchExpirySeconds: 60.0)

        let olderDate = Date(timeIntervalSince1970: 1_700_000_100)
        let newerDate = Date(timeIntervalSince1970: 1_700_000_250)

        engine.registerPendingSteamLaunch(
            PendingSteamLaunch(
                appID: 413150,
                title: "Stardew Valley",
                installDirectoryName: "Stardew Valley",
                launchedAt: 10.0,
                startedWallDate: olderDate,
                baselinePIDs: [100]
            )
        )
        engine.registerPendingSteamLaunch(
            PendingSteamLaunch(
                appID: 999999,
                title: "Stale Launch",
                installDirectoryName: "Stale",
                launchedAt: 0.0,
                startedWallDate: Date(timeIntervalSince1970: 1_700_000_000),
                baselinePIDs: [100]
            )
        )

        let stardewCandidate = ProcessCandidate(
            processIdentifier: 2020,
            bundleIdentifier: "com.concernedape.stardewvalley",
            executablePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Stardew Valley/Contents/MacOS/StardewValley",
            isOnScreenWindow: true
        )

        let attributed = engine.reconcileSteamCandidates([stardewCandidate], at: 65.0)
        #expect(attributed.count == 1)
        #expect(attributed.first?.id == ActiveGameSession.steamSessionID(appID: 413150))
        #expect(attributed.first?.attributionTier == .tier1InstallDirOrReaper)
        #expect(attributed.first?.canForceQuit == true)
        #expect(engine.pendingSteamLaunches.isEmpty)

        let xboxID = UUID()
        let xboxSession = XboxActiveStreamSession(
            id: xboxID,
            mode: .cloudGaming,
            backendKind: .chromiumAppMode,
            backendDisplayName: "Microsoft Edge (App Mode)",
            processIdentifier: 3030,
            startedAt: newerDate
        )
        let trackedXbox = engine.upsertXboxSession(xboxSession)
        #expect(trackedXbox.id == ActiveGameSession.xboxSessionID(xboxID))
        #expect(trackedXbox.canForceQuit == true)
        #expect(trackedXbox.attributionTier == .directRunner)

        #expect(engine.activeSessions.map(\.id) == [
            ActiveGameSession.xboxSessionID(xboxID),
            ActiveGameSession.steamSessionID(appID: 413150)
        ])
    }

    @Test("Safe Quit flow enforces Cancel-default graceful modal, 5.0s timeout escalation to Cancel-default Force Quit modal, and Force Quit execution")
    func safeQuitFiveSecondEscalationEndToEnd() {
        var engine = SessionLifecycleEngine(gracefulTimeoutSeconds: 5.0)
        let session = ActiveGameSession(
            id: ActiveGameSession.steamSessionID(appID: 1145360),
            title: "Hades",
            ecosystem: .steam,
            processIdentifier: 4444,
            bundleIdentifier: "com.supergiantgames.hades",
            executablePath: "/Users/gamer/Library/Application Support/Steam/steamapps/common/Hades/Hades.app/Contents/MacOS/Hades",
            steamAppID: 1145360,
            attributionTier: .tier1InstallDirOrReaper,
            startedAt: Date(timeIntervalSince1970: 1_700_000_500),
            canForceQuit: true,
            isProtectedHelper: false
        )
        engine.upsertSession(session)

        // Step 1: Begin quit flow -> destructive Cancel-default graceful confirmation modal
        let beginEffect = engine.beginQuitFlow(forSessionID: session.id)
        guard case .presentModal(let gracefulModal) = beginEffect else {
            Issue.record("Expected graceful confirmation modal, got \(beginEffect)")
            return
        }
        #expect(gracefulModal.id == SessionLifecycleEngine.gracefulQuitModalPrefix + session.id)
        #expect(gracefulModal.cancelLabel == "Cancel")
        #expect(gracefulModal.isDestructive == true)
        #expect(engine.quitPhase == .confirmGraceful(session: session))
        #expect(engine.quitPhase.isBusy == true)

        // Step 2: Confirm graceful quit -> enters .terminating with t + 5.0 deadline
        let gracefulEffect = engine.confirmGracefulQuit(at: 100.0)
        #expect(gracefulEffect == .executeGracefulTerminate(session: session, timeoutDeadline: 105.0))
        #expect(engine.quitPhase == .terminating(session: session, deadline: 105.0))

        // Step 3: Tick at t + 4.9 -> still terminating, no Force Quit modal yet
        let preTimeoutEffect = engine.tickQuitTimeout(at: 104.9, isSessionStillAlive: true)
        #expect(preTimeoutEffect == .none)
        #expect(engine.quitPhase == .terminating(session: session, deadline: 105.0))

        // Step 4: Tick at t + 5.0 while still alive -> escalates to Cancel-default Force Quit modal
        let escalationEffect = engine.tickQuitTimeout(at: 105.0, isSessionStillAlive: true)
        guard case .presentModal(let forceModal) = escalationEffect else {
            Issue.record("Expected Force Quit confirmation modal, got \(escalationEffect)")
            return
        }
        #expect(forceModal.id == SessionLifecycleEngine.forceQuitModalPrefix + session.id)
        #expect(forceModal.cancelLabel == "Cancel")
        #expect(forceModal.confirmLabel == "Force Quit")
        #expect(forceModal.isDestructive == true)
        #expect(engine.quitPhase == .confirmForceQuit(session: session))

        // Step 5: Confirm Force Quit -> emits .executeForceTerminate and resets quitPhase
        let forceEffect = engine.confirmForceQuit()
        #expect(forceEffect == .executeForceTerminate(session: session))
        #expect(engine.quitPhase == .idle)
        #expect(engine.quitPhase.isBusy == false)
    }

    @Test("Early exit during graceful termination clears quitPhase without escalating, and cancelQuitFlow resets cleanly")
    func earlyExitAndCancellationClearQuitPhase() {
        var engine = SessionLifecycleEngine(gracefulTimeoutSeconds: 5.0)
        let session = ActiveGameSession(
            id: ActiveGameSession.steamSessionID(appID: 504230),
            title: "Celeste",
            ecosystem: .steam,
            processIdentifier: 5555,
            bundleIdentifier: "com.exok.celeste",
            steamAppID: 504230,
            canForceQuit: true
        )
        engine.upsertSession(session)

        // Cancel from graceful confirmation modal
        _ = engine.beginQuitFlow(forSessionID: session.id)
        #expect(engine.quitPhase.isBusy)
        engine.cancelQuitFlow()
        #expect(engine.quitPhase == .idle)

        // Re-start quit flow and exit early via tickQuitTimeout(isSessionStillAlive: false)
        _ = engine.beginQuitFlow(forSessionID: session.id)
        _ = engine.confirmGracefulQuit(at: 200.0)
        let earlyTick = engine.tickQuitTimeout(at: 201.5, isSessionStillAlive: false)
        #expect(earlyTick == .completed(sessionID: session.id))
        #expect(engine.quitPhase == .idle)
        #expect(engine.activeSessions.isEmpty)

        // Re-add and verify process termination notification also clears .terminating cleanly
        engine.upsertSession(session)
        _ = engine.beginQuitFlow(forSessionID: session.id)
        _ = engine.confirmGracefulQuit(at: 300.0)
        let outcome = engine.handleProcessTerminated(processIdentifier: 5555, overlayIsVisible: true)
        #expect(outcome.removedSession?.id == session.id)
        #expect(outcome.clearedQuitPhase == true)
        #expect(outcome.shouldAutoReturnToOverlay == false)
        #expect(engine.quitPhase == .idle)
    }

    @Test("Protected steam_osx session and in-process WKWebView session never emit Force Quit")
    func protectedSteamAndWKWebViewNeverEmitForceTerminate() {
        var engine = SessionLifecycleEngine(gracefulTimeoutSeconds: 5.0)

        // Protected steam_osx session is blocked right at beginQuitFlow
        let steamDaemonSession = ActiveGameSession(
            id: "steam.daemon",
            title: "Steam",
            ecosystem: .steam,
            processIdentifier: 101,
            bundleIdentifier: "com.valvesoftware.steam",
            executablePath: "/Applications/Steam.app/Contents/MacOS/steam_osx",
            canForceQuit: true,
            isProtectedHelper: false
        )
        engine.upsertSession(steamDaemonSession)

        let blockedBegin = engine.beginQuitFlow(forSessionID: steamDaemonSession.id)
        guard case .blockedProtectedProcess = blockedBegin else {
            Issue.record("Expected blockedProtectedProcess for steam_osx, got \(blockedBegin)")
            return
        }
        #expect(engine.quitPhase == .idle)

        // In-process WKWebView Xbox session (canForceQuit == false) allows graceful close but never Force Quits
        let webKitID = UUID()
        let webKitSession = engine.upsertXboxSession(
            XboxActiveStreamSession(
                id: webKitID,
                mode: .remotePlay,
                backendKind: .wkWebView,
                backendDisplayName: "Built-in WebKit",
                processIdentifier: nil,
                startedAt: Date(timeIntervalSince1970: 1_700_000_600)
            )
        )
        #expect(webKitSession.canForceQuit == false)

        let webKitBegin = engine.beginQuitFlow(forSessionID: webKitSession.id)
        guard case .presentModal = webKitBegin else {
            Issue.record("Expected graceful confirmation modal for WKWebView session")
            return
        }
        let webKitGraceful = engine.confirmGracefulQuit(at: 500.0)
        #expect(webKitGraceful == .executeGracefulTerminate(session: webKitSession, timeoutDeadline: 505.0))

        // Even if still alive at deadline, WKWebView must NEVER escalate to .confirmForceQuit or .executeForceTerminate
        let webKitTimeout = engine.tickQuitTimeout(at: 505.0, isSessionStillAlive: true)
        guard case .blockedProtectedProcess = webKitTimeout else {
            Issue.record("Expected blockedProtectedProcess when WKWebView cannot force quit, got \(webKitTimeout)")
            return
        }
        #expect(engine.quitPhase == .idle)
        #expect(engine.confirmForceQuit() == .none)
    }

    @Test("Auto-return triggers only when a tracked Steam or Xbox session exits while overlay is hidden")
    func autoReturnOnTrackedSessionExit() {
        var engine = SessionLifecycleEngine()

        let steamSession = ActiveGameSession(
            id: ActiveGameSession.steamSessionID(appID: 413150),
            title: "Stardew Valley",
            ecosystem: .steam,
            processIdentifier: 7001,
            bundleIdentifier: "com.concernedape.stardewvalley",
            steamAppID: 413150
        )
        engine.upsertSession(steamSession)

        let xboxID1 = UUID()
        let xboxID2 = UUID()
        _ = engine.upsertXboxSession(
            XboxActiveStreamSession(
                id: xboxID1,
                mode: .cloudGaming,
                backendKind: .wkWebView,
                backendDisplayName: "Built-in WebKit",
                processIdentifier: nil
            )
        )
        _ = engine.upsertXboxSession(
            XboxActiveStreamSession(
                id: xboxID2,
                mode: .remotePlay,
                backendKind: .chromiumAppMode,
                backendDisplayName: "Microsoft Edge (App Mode)",
                processIdentifier: 7002
            )
        )

        // Untracked PID -> no removal, no auto-return
        let untracked = engine.handleProcessTerminated(processIdentifier: 9999, overlayIsVisible: false)
        #expect(untracked.removedSession == nil)
        #expect(untracked.shouldAutoReturnToOverlay == false)

        // Unknown Xbox UUID -> no removal, no auto-return
        let unknownXbox = engine.handleXboxSessionExited(xboxSessionID: UUID(), overlayIsVisible: false)
        #expect(unknownXbox.removedSession == nil)
        #expect(unknownXbox.shouldAutoReturnToOverlay == false)

        // Tracked Steam game exits while hidden -> auto-return TRUE
        let steamHiddenExit = engine.handleProcessTerminated(processIdentifier: 7001, overlayIsVisible: false)
        #expect(steamHiddenExit.removedSession?.id == steamSession.id)
        #expect(steamHiddenExit.shouldAutoReturnToOverlay == true)

        // Tracked Xbox WebKit session exits while hidden -> auto-return TRUE
        let xboxHiddenExit = engine.handleXboxSessionExited(xboxSessionID: xboxID1, overlayIsVisible: false)
        #expect(xboxHiddenExit.removedSession?.xboxSessionID == xboxID1)
        #expect(xboxHiddenExit.shouldAutoReturnToOverlay == true)

        // Tracked Xbox Chromium session exits while overlay is already visible -> auto-return FALSE
        let xboxVisibleExit = engine.handleXboxSessionExited(xboxSessionID: xboxID2, overlayIsVisible: true)
        #expect(xboxVisibleExit.removedSession?.xboxSessionID == xboxID2)
        #expect(xboxVisibleExit.shouldAutoReturnToOverlay == false)
        #expect(engine.activeSessions.isEmpty)
    }
}
