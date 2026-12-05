import Foundation
import Testing
@testable import MacGameBarCore

@Suite("TV Mode & System Audio Core Tests")
struct TVModeAndAudioTests {
    @Test("AgentSettings defaults tvModeEnabled to false and preserves explicit TV Mode values")
    func agentSettingsTVModeDefaultAndInit() {
        #expect(AgentSettings.default.tvModeEnabled == false)
        let tvSettings = AgentSettings(tvModeEnabled: true)
        #expect(tvSettings.tvModeEnabled == true)
    }

    @Test("HubFilterTab includes Settings tab with proper metadata and returns empty catalog items")
    func hubFilterTabSettingsSupport() {
        #expect(HubFilterTab.allCases.last == .settings)
        #expect(HubFilterTab.settings.displayName == "Settings")
        #expect(HubFilterTab.settings.symbolName == "gearshape.fill")
        #expect(HubFilterTab.activeSessions.stepped(by: 1) == .settings)
        #expect(HubFilterTab.settings.stepped(by: 1) == .continuePlaying)
        #expect(HubFilterTab.continuePlaying.stepped(by: -1) == .settings)

        let items = UnifiedLibraryService.hubCatalogItems(
            for: .settings,
            steamGames: [],
            lastXboxLaunchTimestamps: [:]
        )
        #expect(items.isEmpty)
    }

    @Test("SystemAudioState clamps volume strictly to 0...100 and resolves active output device")
    func systemAudioVolumeClampingAndActiveDevice() {
        #expect(SystemAudioState.clampedVolume(-25) == 0)
        #expect(SystemAudioState.clampedVolume(0) == 0)
        #expect(SystemAudioState.clampedVolume(75) == 75)
        #expect(SystemAudioState.clampedVolume(150) == 100)

        let hdmi = AudioOutputDevice(id: 10, name: "LG OLED TV (HDMI)", isDefault: false)
        let airpods = AudioOutputDevice(id: 22, name: "AirPods Pro", isDefault: true)
        let speakers = AudioOutputDevice(id: 35, name: "Mac mini Speakers", isDefault: false)

        let clampedLow = SystemAudioState(
            volumePercent: -10,
            isMuted: true,
            isVolumeAvailable: true,
            outputDevices: [hdmi, airpods, speakers]
        )
        #expect(clampedLow.volumePercent == 0)
        #expect(clampedLow.activeOutputDevice == airpods)
        #expect(clampedLow.activeOutputDeviceName == "AirPods Pro")
        #expect(clampedLow.canSwitchOutputDevice == true)

        let clampedHigh = SystemAudioState(
            volumePercent: 180,
            isMuted: false,
            isVolumeAvailable: false,
            outputDevices: [hdmi]
        )
        #expect(clampedHigh.volumePercent == 100)
        #expect(clampedHigh.isVolumeAvailable == false)
        #expect(clampedHigh.activeOutputDeviceName == "LG OLED TV (HDMI)")
        #expect(clampedHigh.canSwitchOutputDevice == false)
    }

    @Test("SystemAudioState.nextOutputDeviceID handles 0, 1, and multiple output devices safely with wrap-around")
    func systemAudioOutputCyclingEdgeCases() {
        #expect(SystemAudioState.unavailable.nextOutputDeviceID() == nil)

        let single = SystemAudioState(
            volumePercent: 50,
            isMuted: false,
            isVolumeAvailable: true,
            outputDevices: [AudioOutputDevice(id: 42, name: "HDMI TV", isDefault: true)]
        )
        #expect(single.nextOutputDeviceID() == 42)

        let multi = SystemAudioState(
            volumePercent: 60,
            isMuted: false,
            isVolumeAvailable: true,
            outputDevices: [
                AudioOutputDevice(id: 10, name: "HDMI TV", isDefault: false),
                AudioOutputDevice(id: 20, name: "AirPods", isDefault: false),
                AudioOutputDevice(id: 30, name: "Speakers", isDefault: true)
            ]
        )
        // Last item wraps back to first
        #expect(multi.nextOutputDeviceID() == 10)
    }

    @Test("GamingFocusShortcutStatus detects missing and installed Apple Shortcuts cleanly")
    func gamingFocusShortcutDetectionAndDefaults() {
        #expect(AgentSettings.default.autoDoNotDisturbInGames == false)
        #expect(AgentSettings(autoDoNotDisturbInGames: true).autoDoNotDisturbInGames == true)

        #expect(
            GamingFocusShortcutStatus.evaluate(installedShortcutNames: [])
                == .missing([
                    GamingFocusShortcutStatus.onShortcutName,
                    GamingFocusShortcutStatus.offShortcutName
                ])
        )
        #expect(
            GamingFocusShortcutStatus.evaluate(installedShortcutNames: ["MacGameBar Focus ON"])
                == .missing([GamingFocusShortcutStatus.offShortcutName])
        )
        #expect(
            GamingFocusShortcutStatus.evaluate(
                installedShortcutNames: ["  macgamebar focus on  ", "MACGAMEBAR FOCUS OFF"]
            ) == .ready
        )
    }
}
