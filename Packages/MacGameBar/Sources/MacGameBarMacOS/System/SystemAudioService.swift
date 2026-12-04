import AudioToolbox
import CoreAudio
import Foundation
import OSLog
import MacGameBarCore

public final class SystemAudioService: SystemAudioControlling, Sendable {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "SystemAudioService"
    )

    public init() {}

    public func currentState() -> SystemAudioState {
        let defaultOutputID = defaultOutputDeviceID()
        let devices = enumerateOutputDevices(defaultID: defaultOutputID)

        guard let deviceID = defaultOutputID else {
            return SystemAudioState(
                volumePercent: 0,
                isMuted: false,
                isVolumeAvailable: false,
                outputDevices: devices
            )
        }

        let volume = readVolumeScalar(for: deviceID)
        let isMuted = readMuteState(for: deviceID) ?? false

        if let volume {
            return SystemAudioState(
                volumePercent: Int((volume * 100.0).rounded()),
                isMuted: isMuted,
                isVolumeAvailable: true,
                outputDevices: devices
            )
        }

        return SystemAudioState(
            volumePercent: 0,
            isMuted: isMuted,
            isVolumeAvailable: false,
            outputDevices: devices
        )
    }

    public func setVolumePercent(_ percent: Int) -> SystemAudioState {
        let clamped = SystemAudioState.clampedVolume(percent)
        guard let deviceID = defaultOutputDeviceID() else {
            return currentState()
        }

        let scalar = Float32(clamped) / 100.0
        if writeVolumeScalar(scalar, for: deviceID) {
            if clamped > 0 {
                _ = writeMuteState(false, for: deviceID)
            }
            logger.debug("Set macOS default output volume to \(clamped, privacy: .public)%")
        }
        return currentState()
    }

    public func adjustVolume(by delta: Int) -> SystemAudioState {
        let before = currentState()
        guard before.isVolumeAvailable else {
            return before
        }

        let base = (before.isMuted && delta > 0) ? max(0, before.volumePercent) : before.volumePercent
        let target = SystemAudioState.clampedVolume(base + delta)
        return setVolumePercent(target)
    }

    public func toggleMute() -> SystemAudioState {
        guard let deviceID = defaultOutputDeviceID() else {
            return currentState()
        }

        let currentlyMuted = readMuteState(for: deviceID) ?? false
        if !writeMuteState(!currentlyMuted, for: deviceID) {
            // Fallback for devices that support volume but not dedicated mute property
            if currentlyMuted {
                _ = writeVolumeScalar(0.5, for: deviceID)
            } else {
                _ = writeVolumeScalar(0.0, for: deviceID)
            }
        }
        return currentState()
    }

    public func selectOutputDevice(id: UInt32) -> SystemAudioState {
        var mutableID = AudioDeviceID(id)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &mutableID
        )
        if status == noErr {
            logger.info("Switched default macOS audio output device to ID \(id, privacy: .public)")
        } else {
            logger.warning("Failed to switch macOS audio output device to ID \(id, privacy: .public) (OSStatus=\(status, privacy: .public))")
        }

        return currentState()
    }

    public func cycleOutputDevice() -> SystemAudioState {
        let state = currentState()
        guard state.canSwitchOutputDevice, let nextID = state.nextOutputDeviceID() else {
            return state
        }
        return selectOutputDevice(id: nextID)
    }

    // MARK: - CoreAudio Low-Level Helpers

    private func defaultOutputDeviceID() -> AudioDeviceID? {
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )

        guard status == noErr, deviceID != kAudioObjectUnknown else {
            return nil
        }
        return deviceID
    }

    private func enumerateOutputDevices(defaultID: AudioDeviceID?) -> [AudioOutputDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        ) == noErr, dataSize > 0 else {
            return []
        }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = Array(repeating: AudioDeviceID(kAudioObjectUnknown), count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &deviceIDs
        ) == noErr else {
            return []
        }

        var results: [AudioOutputDevice] = []
        for deviceID in deviceIDs where hasOutputStreams(deviceID) {
            if let name = readDeviceName(for: deviceID), !name.isEmpty {
                results.append(
                    AudioOutputDevice(
                        id: UInt32(deviceID),
                        name: name,
                        isDefault: deviceID == defaultID
                    )
                )
            }
        }

        return results.sorted { lhs, rhs in
            if lhs.name.localizedCaseInsensitiveCompare(rhs.name) != .orderedSame {
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
            return lhs.id < rhs.id
        }
    }

    private func hasOutputStreams(_ deviceID: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        var dataSize: UInt32 = 0
        let status = AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &dataSize)
        return status == noErr && dataSize > 0
    }

    private func readDeviceName(for deviceID: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        var cfName: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &cfName)
        guard status == noErr, let cfName else {
            return nil
        }
        return cfName.takeRetainedValue() as String
    }

    private func readVolumeScalar(for deviceID: AudioDeviceID) -> Float32? {
        var virtualAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        if AudioObjectHasProperty(deviceID, &virtualAddress) {
            var volume: Float32 = 0
            var size = UInt32(MemoryLayout<Float32>.size)
            if AudioObjectGetPropertyData(deviceID, &virtualAddress, 0, nil, &size, &volume) == noErr {
                return min(max(volume, 0.0), 1.0)
            }
        }

        for element: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] {
            var scalarAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            if AudioObjectHasProperty(deviceID, &scalarAddress) {
                var volume: Float32 = 0
                var size = UInt32(MemoryLayout<Float32>.size)
                if AudioObjectGetPropertyData(deviceID, &scalarAddress, 0, nil, &size, &volume) == noErr {
                    return min(max(volume, 0.0), 1.0)
                }
            }
        }

        return nil
    }

    private func writeVolumeScalar(_ value: Float32, for deviceID: AudioDeviceID) -> Bool {
        var clamped = min(max(value, 0.0), 1.0)
        var virtualAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )

        var isSettable = DarwinBoolean(false)
        if AudioObjectHasProperty(deviceID, &virtualAddress),
           AudioObjectIsPropertySettable(deviceID, &virtualAddress, &isSettable) == noErr,
           isSettable.boolValue {
            let status = AudioObjectSetPropertyData(
                deviceID,
                &virtualAddress,
                0,
                nil,
                UInt32(MemoryLayout<Float32>.size),
                &clamped
            )
            if status == noErr {
                return true
            }
        }

        var wroteAnyChannel = false
        for element: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] {
            var scalarAddress = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyVolumeScalar,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            var channelSettable = DarwinBoolean(false)
            if AudioObjectHasProperty(deviceID, &scalarAddress),
               AudioObjectIsPropertySettable(deviceID, &scalarAddress, &channelSettable) == noErr,
               channelSettable.boolValue {
                let status = AudioObjectSetPropertyData(
                    deviceID,
                    &scalarAddress,
                    0,
                    nil,
                    UInt32(MemoryLayout<Float32>.size),
                    &clamped
                )
                if status == noErr {
                    wroteAnyChannel = true
                }
            }
        }
        return wroteAnyChannel
    }

    private func readMuteState(for deviceID: AudioDeviceID) -> Bool? {
        for element: UInt32 in [kAudioObjectPropertyElementMain, 1] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            if AudioObjectHasProperty(deviceID, &address) {
                var muted: UInt32 = 0
                var size = UInt32(MemoryLayout<UInt32>.size)
                if AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &muted) == noErr {
                    return muted != 0
                }
            }
        }
        return nil
    }

    private func writeMuteState(_ muted: Bool, for deviceID: AudioDeviceID) -> Bool {
        var value: UInt32 = muted ? 1 : 0
        var wrote = false
        for element: UInt32 in [kAudioObjectPropertyElementMain, 1, 2] {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: element
            )
            var isSettable = DarwinBoolean(false)
            if AudioObjectHasProperty(deviceID, &address),
               AudioObjectIsPropertySettable(deviceID, &address, &isSettable) == noErr,
               isSettable.boolValue {
                if AudioObjectSetPropertyData(
                    deviceID,
                    &address,
                    0,
                    nil,
                    UInt32(MemoryLayout<UInt32>.size),
                    &value
                ) == noErr {
                    wrote = true
                }
            }
        }
        return wrote
    }
}
