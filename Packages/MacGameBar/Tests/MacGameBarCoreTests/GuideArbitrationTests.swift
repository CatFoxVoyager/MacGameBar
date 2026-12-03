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
            .fallbackChord(.viewMenu)
        ]
        let sessions: [XboxActiveStreamSession?] = [
            nil,
            makeSession(mode: .cloudGaming),
            makeSession(mode: .remotePlay)
        ]

        // Hidden outside Xbox stream -> every trigger summons
        for trigger in triggers {
            let decision = GuideArbitrationPolicy.decide(
                triggerKind: trigger,
                overlayPresentation: .hidden,
                activeXboxStream: nil
            )
            #expect(decision == .summonOverlay)
        }

        // Hidden inside active Xbox Cloud or Remote Play stream -> short Guide passes through; long Guide & chord summon
        for mode in XboxStreamMode.allCases {
            let session = makeSession(mode: mode)
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .guideShortPress,
                    overlayPresentation: .hidden,
                    activeXboxStream: session
                ) == .passThroughToXboxStream
            )
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .guideLongPress,
                    overlayPresentation: .hidden,
                    activeXboxStream: session
                ) == .summonOverlay
            )
            #expect(
                GuideArbitrationPolicy.decide(
                    triggerKind: .fallbackChord(.viewMenu),
                    overlayPresentation: .hidden,
                    activeXboxStream: session
                ) == .summonOverlay
            )
        }

        // Visible (.compactBar or .fullScreenHub) -> every trigger dismisses regardless of Xbox stream
        for presentation in [OverlayPresentation.compactBar, OverlayPresentation.fullScreenHub] {
            for session in sessions {
                for trigger in triggers {
                    let decision = GuideArbitrationPolicy.decide(
                        triggerKind: trigger,
                        overlayPresentation: presentation,
                        activeXboxStream: session
                    )
                    #expect(decision == .dismissOverlay)
                }
            }
        }
    }

    @Test("AppStateMachine passes through short Guide inside hidden Xbox Cloud and Remote Play streams without side effects")
    func appStateMachinePassesThroughShortGuideInActiveXboxStream() {
        for mode in XboxStreamMode.allCases {
            var machine = AppStateMachine(graph: makeRootGraph())
            let session = makeSession(mode: mode)

            let effects = machine.handleTrigger(
                makeTrigger(.guideShortPress),
                at: 10.000,
                activeXboxStream: session
            )

            #expect(effects.isEmpty)
            #expect(machine.presentation == .hidden)
            #expect(machine.drainUntil == nil)
            #expect(machine.nextDeadline == nil)
        }
    }

    @Test("AppStateMachine summons on long Guide and fallback chord inside hidden Xbox stream and dismisses cleanly when visible")
    func appStateMachineSummonsOnLongPressOrChordAndDismissesOnAnyTriggerOrBack() {
        var machine = AppStateMachine(graph: makeRootGraph())
        let cloudSession = makeSession(mode: .cloudGaming)

        // Long Guide summons compactBar over active Xbox stream
        let longPressEffects = machine.handleTrigger(
            makeTrigger(.guideLongPress),
            at: 20.000,
            activeXboxStream: cloudSession
        )
        #expect(machine.presentation == .compactBar)
        #expect(longPressEffects.contains(.presentOverlay(.compactBar)))
        #expect(longPressEffects.contains(.setNavigationForwarding(true)))

        // Short Guide dismisses when visible over active Xbox stream
        let shortDismissEffects = machine.handleTrigger(
            makeTrigger(.guideShortPress),
            at: 21.000,
            activeXboxStream: cloudSession
        )
        #expect(machine.presentation == .hidden)
        #expect(shortDismissEffects.contains(.dismissOverlay))
        #expect(shortDismissEffects.contains(.setNavigationForwarding(false)))

        // Fallback chord (View + Menu) summons compactBar over active Xbox stream
        let chordEffects = machine.handleTrigger(
            makeTrigger(.fallbackChord(.viewMenu)),
            at: 22.000,
            activeXboxStream: cloudSession
        )
        #expect(machine.presentation == .compactBar)
        #expect(chordEffects.contains(.presentOverlay(.compactBar)))
        #expect(chordEffects.contains(.setNavigationForwarding(true)))

        // Drain guard elapses, then B at root dismisses cleanly back to Xbox stream
        _ = machine.tick(at: 22.120)
        let backDismissEffects = machine.handleNavigation(
            .buttonChanged(controllerID: controllerID, button: .b, isPressed: true),
            at: 22.200
        )
        #expect(machine.presentation == .hidden)
        #expect(backDismissEffects.contains(.dismissOverlay))
        #expect(backDismissEffects.contains(.setNavigationForwarding(false)))

        // Long press opens fullScreenHub when configured, and long press / chord dismiss from fullScreenHub
        machine.longPressOpensFullScreenHub = true
        let hubEffects = machine.handleTrigger(
            makeTrigger(.guideLongPress),
            at: 25.000,
            activeXboxStream: makeSession(mode: .remotePlay)
        )
        #expect(machine.presentation == .fullScreenHub)
        #expect(hubEffects.contains(.presentOverlay(.fullScreenHub)))

        let hubDismissEffects = machine.handleTrigger(
            makeTrigger(.fallbackChord(.viewMenu)),
            at: 26.000,
            activeXboxStream: makeSession(mode: .remotePlay)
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
