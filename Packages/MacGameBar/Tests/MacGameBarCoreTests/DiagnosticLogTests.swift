import Foundation
import Testing
import MacGameBarCore

@Suite("Diagnostic Log & Settings Persistence Tests")
struct DiagnosticLogTests {
    @Test("TriggerLogBuffer caps at 50 entries in newest-first order and preserves event metadata")
    func bufferCapsAt50NewestFirstPreservingMetadata() {
        var buffer = TriggerLogBuffer(maxEntries: 50)
        let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

        for index in 0..<65 {
            let source: InputSource = index.isMultiple(of: 2) ? .ioHID : .gcController
            let kind: TriggerKind
            switch index % 3 {
            case 0:
                kind = .guideShortPress
            case 1:
                kind = .guideLongPress
            default:
                kind = .fallbackChord(.viewMenu)
            }

            let event = TriggerEvent(
                kind: kind,
                source: source,
                controllerID: ControllerID(rawValue: "ctrl-\(index % 2)"),
                controllerName: "Xbox Wireless Controller #\(index % 2)",
                timestamp: baseDate.addingTimeInterval(Double(index)),
                holdDurationMs: 100 + index * 10
            )
            buffer.append(event)
        }

        #expect(buffer.maxEntries == 50)
        #expect(buffer.entries.count == 50)

        // Newest event is index 64, oldest retained event is index 15 (0..14 evicted)
        let newest = buffer.entries.first
        let oldest = buffer.entries.last

        #expect(newest?.timestamp == baseDate.addingTimeInterval(64))
        #expect(newest?.holdDurationMs == 100 + 64 * 10)
        #expect(newest?.source == .ioHID)
        #expect(newest?.kind == .guideLongPress)
        #expect(newest?.controllerID == ControllerID(rawValue: "ctrl-0"))

        #expect(oldest?.timestamp == baseDate.addingTimeInterval(15))
        #expect(oldest?.holdDurationMs == 100 + 15 * 10)
        #expect(oldest?.source == .gcController)
        #expect(oldest?.kind == .guideShortPress)
        #expect(oldest?.controllerID == ControllerID(rawValue: "ctrl-1"))

        // Verify strictly descending timestamp order across all 50 retained entries
        for position in 0..<(buffer.entries.count - 1) {
            #expect(buffer.entries[position].timestamp > buffer.entries[position + 1].timestamp)
        }
    }

    @Test("TriggerLogBuffer clear empties all recorded entries")
    func bufferClearEmptiesEntries() {
        var buffer = TriggerLogBuffer(maxEntries: 50)
        let event = TriggerEvent(
            kind: .fallbackChord(.lbRbMenu),
            source: .gcController,
            controllerID: ControllerID(rawValue: "ctrl-a"),
            controllerName: "Xbox Elite Series 2",
            timestamp: Date(timeIntervalSince1970: 1_700_000_100),
            holdDurationMs: 265
        )
        buffer.append(event)
        #expect(buffer.entries.count == 1)

        buffer.clear()
        #expect(buffer.entries.isEmpty)
    }

    @Test("AgentSettings default values are safe and opt-in diagnostic feedback starts OFF")
    func defaultAgentSettingsValues() {
        let settings = AgentSettings.default
        #expect(settings.fallbackChordPreset == .lbRbViewMenu)
        #expect(settings.diagnosticSoundEnabled == false)
        #expect(settings.diagnosticBannerEnabled == false)
    }

    @Test("Unknown or corrupted persisted FallbackChordPreset strings fall back safely to Moonlight combo")
    func invalidPersistedChordPresetFallsBackToMoonlightCombo() {
        #expect(FallbackChordPreset(persistedRawValue: nil) == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "") == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "aPlusB") == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "VIEW_MENU") == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "lbRbViewMenu") == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "viewMenu") == .viewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "lbRbView") == .lbRbView)
        #expect(FallbackChordPreset(persistedRawValue: "lbRbMenu") == .lbRbMenu)
        #expect(FallbackChordPreset(persistedRawValue: "menuL3") == .menuL3)
        #expect(FallbackChordPreset(persistedRawValue: "disabled") == .disabled)
    }
}
