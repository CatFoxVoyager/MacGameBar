import Foundation
import Testing
import MacGameBarCore

@Suite("Agent State & Core Domain Smoke Tests")
struct AgentStateTests {
    @Test("MenuBarIconState maps disconnected, connected, and pulsing to adaptive SF Symbols")
    func menuBarIconStateSymbols() {
        #expect(MenuBarIconState.disconnected.symbolName == "gamecontroller")
        #expect(MenuBarIconState.connected.symbolName == "gamecontroller.fill")
        #expect(MenuBarIconState.pulsing.symbolName == "gamecontroller.fill")
    }

    @Test("FallbackChordPreset exposes curated 6-preset list with Moonlight combo default fallback")
    func fallbackChordPresetsAndFallback() {
        #expect(FallbackChordPreset.allCases.count == 6)
        #expect(FallbackChordPreset.defaultPreset == .lbRbViewMenu)
        #expect(FallbackChordPreset.lbRbViewMenu.requiredButtons == [.leftShoulder, .rightShoulder, .view, .menu])
        #expect(FallbackChordPreset.viewMenu.requiredButtons == [.view, .menu])
        #expect(FallbackChordPreset.lbRbView.requiredButtons == [.leftShoulder, .rightShoulder, .view])
        #expect(FallbackChordPreset.lbRbMenu.requiredButtons == [.leftShoulder, .rightShoulder, .menu])
        #expect(FallbackChordPreset.menuL3.requiredButtons == [.menu, .leftThumbstickButton])
        #expect(FallbackChordPreset.disabled.requiredButtons.isEmpty)

        #expect(FallbackChordPreset(persistedRawValue: nil) == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "") == .lbRbViewMenu)
        #expect(FallbackChordPreset(persistedRawValue: "invalid_chord_preset") == .lbRbViewMenu)

        for preset in FallbackChordPreset.allCases {
            #expect(FallbackChordPreset(persistedRawValue: preset.rawValue) == preset)
            #expect(!preset.displayName.isEmpty)
        }
    }

    @Test("ApplicationInstallLocation detects /Applications and ~/Applications bundles")
    func installLocationDetection() {
        let home = "/Users/couchgamer"
        #expect(
            ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Applications/MacGameBar.app",
                homeDirectory: home
            )
        )
        #expect(
            ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Users/couchgamer/Applications/MacGameBar.app",
                homeDirectory: home
            )
        )
        #expect(
            !ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/Users/couchgamer/Developer/MacGameBar/dist/MacGameBar.app",
                homeDirectory: home
            )
        )
        #expect(
            !ApplicationInstallLocation.isInstalledInApplications(
                bundlePath: "/ApplicationsBackup/MacGameBar.app",
                homeDirectory: home
            )
        )
    }

    @Test("ControllerTransport parses HID transport hints and ControllerSnapshot clamps battery percentage")
    func transportParsingAndBatteryPercentage() {
        #expect(ControllerTransport(hidTransportString: "BluetoothLowEnergy") == .bluetoothLE)
        #expect(ControllerTransport.bluetoothLE.displayLabel == "BLE")
        #expect(ControllerTransport(hidTransportString: "Bluetooth") == .bluetooth)
        #expect(ControllerTransport.bluetooth.displayLabel == "BT")
        #expect(ControllerTransport(hidTransportString: "USB") == .usb)
        #expect(ControllerTransport.usb.displayLabel == "USB")
        #expect(ControllerTransport(hidTransportString: "Virtual") == .unknown)
        #expect(ControllerTransport.unknown.displayLabel == "Unknown")

        let wired = ControllerSnapshot(
            id: ControllerID(hidVendorID: 0x045E, locationID: 0x00123456, fallbackName: "Xbox"),
            name: "Xbox Wireless Controller",
            transport: .usb,
            batteryLevel: nil,
            batteryState: .unknown,
            isActive: true
        )
        #expect(wired.batteryPercentage == nil)
        #expect(wired.id.rawValue == "hid:045e:00123456")

        let wireless = ControllerSnapshot(
            id: ControllerID(rawValue: "gc:1"),
            name: "Xbox Wireless Controller",
            transport: .bluetoothLE,
            batteryLevel: 0.846,
            batteryState: .discharging,
            isActive: true
        )
        #expect(wireless.batteryPercentage == 85)

        // Apple GameController sentinel (0.0 + .unknown) must resolve to nil instead of a bogus 0%
        #expect(ControllerBatteryPolicy.resolvedLevel(rawLevel: 0.0, state: .unknown) == nil)
        #expect(ControllerBatteryPolicy.resolvedLevel(rawLevel: -1.0, state: .discharging) == nil)
        #expect(ControllerBatteryPolicy.resolvedLevel(rawLevel: 0.0, state: .discharging) == 0.0)
        #expect(ControllerBatteryPolicy.resolvedLevel(rawLevel: 0.72, state: .discharging) == 0.72)
        #expect(ControllerBatteryPolicy.resolvedLevel(rawLevel: 1.25, state: .full) == 1.0)
    }
}
