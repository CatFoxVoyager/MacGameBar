import Foundation

public struct AudioOutputDevice: Identifiable, Equatable, Hashable, Sendable, Codable {
    public let id: UInt32
    public let name: String
    public let isDefault: Bool

    public init(id: UInt32, name: String, isDefault: Bool) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
    }
}

public struct SystemAudioState: Equatable, Hashable, Sendable, Codable {
    public let volumePercent: Int
    public let isMuted: Bool
    public let isVolumeAvailable: Bool
    public let outputDevices: [AudioOutputDevice]

    public static let unavailable = SystemAudioState(
        volumePercent: 0,
        isMuted: false,
        isVolumeAvailable: false,
        outputDevices: []
    )

    public init(
        volumePercent: Int,
        isMuted: Bool,
        isVolumeAvailable: Bool,
        outputDevices: [AudioOutputDevice] = []
    ) {
        self.volumePercent = Self.clampedVolume(volumePercent)
        self.isMuted = isMuted
        self.isVolumeAvailable = isVolumeAvailable
        self.outputDevices = outputDevices
    }

    public var activeOutputDevice: AudioOutputDevice? {
        outputDevices.first(where: \.isDefault) ?? outputDevices.first
    }

    public var activeOutputDeviceName: String? {
        activeOutputDevice?.name
    }

    public var canSwitchOutputDevice: Bool {
        outputDevices.count > 1
    }

    public static func clampedVolume(_ value: Int) -> Int {
        min(max(value, 0), 100)
    }

    public func nextOutputDeviceID() -> UInt32? {
        guard !outputDevices.isEmpty else { return nil }
        guard outputDevices.count > 1 else { return outputDevices[0].id }

        if let currentIndex = outputDevices.firstIndex(where: \.isDefault) {
            let nextIndex = (currentIndex + 1) % outputDevices.count
            return outputDevices[nextIndex].id
        }
        return outputDevices[0].id
    }
}

public protocol SystemAudioControlling: Sendable {
    func currentState() -> SystemAudioState
    func setVolumePercent(_ percent: Int) -> SystemAudioState
    func adjustVolume(by delta: Int) -> SystemAudioState
    func toggleMute() -> SystemAudioState
    func selectOutputDevice(id: UInt32) -> SystemAudioState
    func cycleOutputDevice() -> SystemAudioState
}
