import Foundation
import Testing
import MacGameBarCore

@Suite("GuideArbitrationPolicy & AppStateMachine Xbox Stream Arbitration Tests")
struct GuideArbitrationTests {
    private let controllerID = ControllerID(rawValue: "gc:xbox-arb-1")

    private func makeRootGraph() -> FocusGraph {
        FocusGraph(
            zones: [
                FocusZone(
                    id: "zone.xbox",
                    title: "Xbox Play",
                    layout: .horizontalStrip,
                    nodes: [
                        FocusNode(id: "tile.xbox.cloud", title: "Xbox Cloud Gaming"),
                        FocusNode(id: "tile.xbox.remote", title: "Xbox Remote Play")
                    ]
                )
            ],
            initialFocusID: "tile.xbox.cloud"
        )
    }

    private func makeTrigger(_ kind: TriggerKind) -> TriggerEvent {
        TriggerEvent(
            kind: kind,
            source: .ioHID,
            controllerID: controllerID,
            controllerName: "Xbox Wireless Controller",
            timestamp: Date(timeIntervalSince1970: 1_700_000_100),
            holdDurationMs: kind == .guideLongPress ? 520 : 120
        )
    }

    private func makeSession(mode: XboxStreamMode) -> XboxActiveStreamSession {
        XboxActiveStreamSession(
            mode: mode,
            backendKind: .wkWebView,
            backendDisplayName: "Built-in WebKit",
            processIdentifier: nil,
            startedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
    }

    @Test("GuideArbitrationPolicy covers all combinations of trigger kind, presentation, and Xbox stream state")
    func exhaustivePolicyMatrix() {
        let triggers: [TriggerKind] = [
            .guideShortPress,
            .guideLongPress,
            .fallbackChord(.lbRbViewMenu)
        ]
        let sessions: [XboxActiveStreamSession?] = [
            nil,
            makeSession(mode: .cloudGaming),
            makeSession(mode: .remotePlay)
        ]

        // Hidden outside any game -> every trigger (Guide short/long or Moonlight combo) summons
        for trigger in triggers {
            let decision = GuideArbitrationPolicy.decide(
                triggerKind: trigger,
                overlayPresentation: .hidden,
                activeXboxStream: nil,
                hasActiveGameSession: false,
                fallbackChordEnabled: true
            )
            #expect(decision == .summonOverlay)
        }

        // Hidden inside active Xbox Cloud / Remote Play stream -> Guide passes through; Moonlight combo summons
        for mode in XboxStreamMode.allCases {
            let session = makeSession(mode: mode)
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .guideShortPress,
                    overlayPresentation: .hidden,
                    activeXboxStream: session,
                    hasActiveGameSession: true,
                    fallbackChordEnabled: true
                ) == .passThroughToXboxStream
            )
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .guideLongPress,
                    overlayPresentation: .hidden,
                    activeXboxStream: session,
                    hasActiveGameSession: true,
                    fallbackChordEnabled: true
                ) == .passThroughToXboxStream
            )
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .guideLongPress,
                    overlayPresentation: .hidden,
                    activeXboxStream: session,
                    hasActiveGameSession: true,
                    fallbackChordEnabled: false
                ) == .summonOverlay
            )
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .fallbackChord(.lbRbViewMenu),
                    overlayPresentation: .hidden,
                    activeXboxStream: session,
                    hasActiveGameSession: true,
                    fallbackChordEnabled: true
                ) == .summonOverlay
            )
        }

        // Hidden inside active Steam/native game (no Xbox stream) -> Guide passes through; Moonlight combo summons
        #expect(
            GuideArbitrationPolicy.decide(
                triggerKind: .guideShortPress,
                overlayPresentation: .hidden,
                activeXboxStream: nil,
                hasActiveGameSession: true,
                fallbackChordEnabled: true
            ) == .passThroughToXboxStream
        )
        #expect(
            GuideArbitrationPolicy.decide(
                triggerKind: .guideLongPress,
                overlayPresentation: .hidden,
                activeXboxStream: nil,
                hasActiveGameSession: true,
                fallbackChordEnabled: true
            ) == .passThroughToXboxStream
        )
        #expect(
            GuideArbitrationPolicy.decide(
                triggerKind: .fallbackChord(.lbRbViewMenu),
                overlayPresentation: .hidden,
                activeXboxStream: nil,
                hasActiveGameSession: true,
                fallbackChordEnabled: true
            ) == .summonOverlay
        )

        // Visible (.ultraCompactStrip, .compactBar, or .fullScreenHub) -> every trigger dismisses
        for presentation in [OverlayPresentation.ultraCompactStrip, .compactBar, .fullScreenHub] {
            for session in sessions {
                for trigger in triggers {
                    let decision = GuideArbitrationPolicy.decide(
                        triggerKind: trigger,
                        overlayPresentation: presentation,
                        activeXboxStream: session,
                        hasActiveGameSession: session != nil,
                        fallbackChordEnabled: true
                    )
                    #expect(decision == .dismissOverlay)
                }
            }
        }
    }

    @Test("AppStateMachine passes through Guide inside active games and streams without side effects")
    func appStateMachinePassesThroughShortGuideInActiveXboxStream() {
        for mode in XboxStreamMode.allCases {
            var machine = AppStateMachine(graph: makeRootGraph())
            let session = makeSession(mode: mode)

            let shortEffects = machine.handleTrigger(
                makeTrigger(.guideShortPress),
                at: 10.000,
                activeXboxStream: session,
                hasActiveGameSession: true,
                fallbackChordEnabled: true
            )
            #expect(shortEffects.isEmpty)
            #expect(machine.presentation == .hidden)
            #expect(machine.drainUntil == nil)
            #expect(machine.nextDeadline == nil)

            let longEffects = machine.handleTrigger(
                makeTrigger(.guideLongPress),
                at: 11.000,
                activeXboxStream: session,
                hasActiveGameSession: true,
                fallbackChordEnabled: true
            )
            #expect(longEffects.isEmpty)
            #expect(machine.presentation == .hidden)
        }

        // Steam game active (no Xbox stream): Guide also passes through so only the combo opens Game Bar
        var steamMachine = AppStateMachine(graph: makeRootGraph())
        let steamGuideEffects = steamMachine.handleTrigger(
            makeTrigger(.guideShortPress),
            at: 12.000,
            activeXboxStream: nil,
            hasActiveGameSession: true,
            fallbackChordEnabled: true
        )
        #expect(steamGuideEffects.isEmpty)
        #expect(steamMachine.presentation == .hidden)
    }

    @Test("AppStateMachine summons on Moonlight combo inside active games and dismisses cleanly when visible")
    func appStateMachineSummonsOnLongPressOrChordAndDismissesOnAnyTriggerOrBack() {
        var machine = AppStateMachine(graph: makeRootGraph())
        let cloudSession = makeSession(mode: .cloudGaming)

        // Moonlight combo (LB + RB + View + Menu) summons compactBar over active Xbox stream
        let chordEffects = machine.handleTrigger(
            makeTrigger(.fallbackChord(.lbRbViewMenu)),
            at: 20.000,
            activeXboxStream: cloudSession,
            hasActiveGameSession: true,
            fallbackChordEnabled: true
        )
        #expect(machine.presentation == .compactBar)
        #expect(chordEffects.contains(.presentOverlay(.compactBar)))
        #expect(chordEffects.contains(.setNavigationForwarding(true)))

        // Short Guide dismisses when visible over active Xbox stream
        let shortDismissEffects = machine.handleTrigger(
            makeTrigger(.guideShortPress),
            at: 21.000,
            activeXboxStream: cloudSession,
            hasActiveGameSession: true,
            fallbackChordEnabled: true
        )
        #expect(machine.presentation == .hidden)
        #expect(shortDismissEffects.contains(.dismissOverlay))
        #expect(shortDismissEffects.contains(.setNavigationForwarding(false)))

        // Moonlight combo summons again over active Steam game
        let steamChordEffects = machine.handleTrigger(
            makeTrigger(.fallbackChord(.lbRbViewMenu)),
            at: 22.000,
            activeXboxStream: nil,
            hasActiveGameSession: true,
            fallbackChordEnabled: true
        )
        #expect(machine.presentation == .compactBar)
        #expect(steamChordEffects.contains(.presentOverlay(.compactBar)))
        #expect(steamChordEffects.contains(.setNavigationForwarding(true)))

        // Drain guard elapses, then B at root dismisses cleanly back to game
        _ = machine.tick(at: 22.120)
        let backDismissEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 22.200
        )
        #expect(machine.presentation == .hidden)
        #expect(backDismissEffects.contains(.dismissOverlay))
        #expect(backDismissEffects.contains(.setNavigationForwarding(false)))

        // Escape hatch: if user explicitly disables fallback chord, long press Guide still opens overlay
        machine.longPressOpensFullScreenHub = true
        let hubEffects = machine.handleTrigger(
            makeTrigger(.guideLongPress),
            at: 25.000,
            activeXboxStream: makeSession(mode: .remotePlay),
            hasActiveGameSession: true,
            fallbackChordEnabled: false
        )
        #expect(machine.presentation == .fullScreenHub)
        #expect(hubEffects.contains(.presentOverlay(.fullScreenHub)))

        let hubDismissEffects = machine.handleTrigger(
            makeTrigger(.fallbackChord(.lbRbViewMenu)),
            at: 26.000,
            activeXboxStream: makeSession(mode: .remotePlay),
            hasActiveGameSession: true,
            fallbackChordEnabled: false
        )
        #expect(machine.presentation == .hidden)
        #expect(hubDismissEffects.contains(.dismissOverlay))
    }

    @Test("Outside Xbox streams short Guide still summons compactBar immediately")
    func outsideXboxStreamShortGuideSummonsImmediately() {
        var machine = AppStateMachine(graph: makeRootGraph())

        let effects = machine.handleTrigger(
            makeTrigger(.guideShortPress),
            at: 5.000,
            activeXboxStream: nil
        )
        #expect(machine.presentation == .compactBar)
        #expect(effects.contains(.presentOverlay(.compactBar)))
        #expect(effects.contains(.setNavigationForwarding(true)))
    }
}
