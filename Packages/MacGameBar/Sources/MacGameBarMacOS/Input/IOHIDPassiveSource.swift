import Foundation
import IOKit.hid
import IOKit.hidsystem
import OSLog
import MacGameBarCore

public struct HIDTransportHint: Equatable, Sendable {
    public let vendorID: Int
    public let productName: String
    public let locationID: UInt32
    public let transport: ControllerTransport

    public init(
        vendorID: Int,
        productName: String,
        locationID: UInt32,
        transport: ControllerTransport
    ) {
        self.vendorID = vendorID
        self.productName = productName
        self.locationID = locationID
        self.transport = transport
    }
}

private final class HIDTransportRegistry: @unchecked Sendable {
    private let lock = NSLock()
    private var hintsByDeviceKey: [UInt: HIDTransportHint] = [:]

    func upsert(_ hint: HIDTransportHint, forDeviceKey key: UInt) {
        lock.lock()
        hintsByDeviceKey[key] = hint
        lock.unlock()
    }

    func remove(forDeviceKey key: UInt) {
        lock.lock()
        hintsByDeviceKey.removeValue(forKey: key)
        lock.unlock()
    }

    func removeAll() {
        lock.lock()
        hintsByDeviceKey.removeAll()
        lock.unlock()
    }

    func snapshot() -> [HIDTransportHint] {
        lock.lock()
        let values = Array(hintsByDeviceKey.values)
        lock.unlock()
        return values
    }
}

private final class HIDCallbackBox: Sendable {
    let onSignal: @Sendable (RawInputSignal) -> Void
    let onDeviceInventoryChange: @Sendable () -> Void
    let transportRegistry: HIDTransportRegistry
    let logger: Logger

    init(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onDeviceInventoryChange: @escaping @Sendable () -> Void,
        transportRegistry: HIDTransportRegistry,
        logger: Logger
    ) {
        self.onSignal = onSignal
        self.onDeviceInventoryChange = onDeviceInventoryChange
        self.transportRegistry = transportRegistry
        self.logger = logger
    }
}

private struct HIDCancelContext: @unchecked Sendable {
    let manager: IOHIDManager
    let rawContext: UnsafeMutableRawPointer
}

public final class IOHIDPassiveSource: @unchecked Sendable {
    private static let microsoftVendorID = 0x045E

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "IOHIDPassiveSource"
    )
    private let queue = DispatchQueue(
        label: "com.macgamebar.hid.passive",
        qos: .userInteractive
    )
    private let transportRegistry = HIDTransportRegistry()
    private var manager: IOHIDManager?

    public init() {}

    deinit {
        if let active = manager {
            manager = nil
            IOHIDManagerCancel(active)
        }
    }

    public func transportHints() -> [HIDTransportHint] {
        transportRegistry.snapshot()
    }

    public func start(
        onSignal: @escaping @Sendable (RawInputSignal) -> Void,
        onDeviceInventoryChange: @escaping @Sendable () -> Void
    ) {
        queue.async { [self] in
            stopOnQueue()

            // Passively check Input Monitoring TCC status without triggering a launch modal.
            let access = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)
            guard access == kIOHIDAccessTypeGranted else {
                logger.notice(
                    "Input Monitoring not granted (status=\(access.rawValue, privacy: .public)); passive IOHIDManager idle"
                )
                return
            }

            // Strictly passive mode (kIOHIDOptionsTypeNone) — NEVER seize devices exclusively.
            let hidManager = IOHIDManagerCreate(
                kCFAllocatorDefault,
                IOOptionBits(kIOHIDOptionsTypeNone)
            )

            // Match ONLY Generic Desktop Gamepad/Multi-Axis and Consumer Page 0x0C for Xbox/AC Home.
            // NEVER match keyboard usage pages (T-01-08).
            let matching: [[String: Any]] = [
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                    kIOHIDDeviceUsageKey as String: kHIDUsage_GD_GamePad
                ],
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                    kIOHIDDeviceUsageKey as String: kHIDUsage_GD_MultiAxisController
                ],
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_Consumer,
                    kIOHIDVendorIDKey as String: Self.microsoftVendorID
                ],
                [
                    kIOHIDDeviceUsagePageKey as String: kHIDPage_Consumer,
                    kIOHIDDeviceUsageKey as String: kHIDUsage_Csmr_ACHome
                ]
            ]
            IOHIDManagerSetDeviceMatchingMultiple(hidManager, matching as CFArray)

            let box = HIDCallbackBox(
                onSignal: onSignal,
                onDeviceInventoryChange: onDeviceInventoryChange,
                transportRegistry: transportRegistry,
                logger: logger
            )
            let rawContext = Unmanaged.passRetained(box).toOpaque()

            // Register all callbacks BEFORE activating the GCD-scheduled IOHIDManager.
            IOHIDManagerRegisterInputValueCallback(hidManager, hidInputValueCallback, rawContext)
            IOHIDManagerRegisterDeviceMatchingCallback(hidManager, hidDeviceMatchingCallback, rawContext)
            IOHIDManagerRegisterDeviceRemovalCallback(hidManager, hidDeviceRemovalCallback, rawContext)

            IOHIDManagerSetDispatchQueue(hidManager, queue)

            let cancelContext = HIDCancelContext(manager: hidManager, rawContext: rawContext)
            IOHIDManagerSetCancelHandler(hidManager) {
                // Drain complete — safe to close manager and release retained context box (T-01-09).
                IOHIDManagerClose(cancelContext.manager, IOOptionBits(kIOHIDOptionsTypeNone))
                Unmanaged<HIDCallbackBox>.fromOpaque(cancelContext.rawContext).release()
            }

            let openStatus = IOHIDManagerOpen(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))
            guard openStatus == kIOReturnSuccess else {
                logger.error(
                    "IOHIDManagerOpen failed: 0x\(String(openStatus, radix: 16), privacy: .public)"
                )
                Unmanaged<HIDCallbackBox>.fromOpaque(rawContext).release()
                return
            }

            IOHIDManagerActivate(hidManager)
            self.manager = hidManager
            logger.info("Passive IOHIDManager activated")
        }
    }

    public func stop() {
        queue.async { [self] in
            stopOnQueue()
        }
    }

    private func stopOnQueue() {
        transportRegistry.removeAll()
        if let active = manager {
            manager = nil
            IOHIDManagerCancel(active)
            logger.info("Passive IOHIDManager cancelled")
        }
    }
}

private func isXboxOrGamepadDevice(
    vendorID: Int,
    productName: String,
    primaryUsagePage: Int,
    primaryUsage: Int
) -> Bool {
    if vendorID == 0x045E {
        return true
    }

    if primaryUsagePage == kHIDPage_GenericDesktop
        && (primaryUsage == kHIDUsage_GD_GamePad || primaryUsage == kHIDUsage_GD_MultiAxisController) {
        return true
    }

    if productName.localizedCaseInsensitiveContains("Xbox")
        || productName.localizedCaseInsensitiveContains("Controller") {
        return true
    }

    return false
}

private func extractDeviceMetadata(from device: IOHIDDevice) -> (
    vendorID: Int,
    productName: String,
    primaryUsagePage: Int,
    primaryUsage: Int,
    locationID: UInt32,
    transportString: String
) {
    let vendorID = (IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? NSNumber)?.intValue ?? 0
    let productName = (IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String) ?? ""
    let primaryUsagePage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsagePageKey as CFString) as? NSNumber)?.intValue ?? 0
    let primaryUsage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsageKey as CFString) as? NSNumber)?.intValue ?? 0
    let locationID = (IOHIDDeviceGetProperty(device, kIOHIDLocationIDKey as CFString) as? NSNumber)?.uint32Value ?? 0
    let transportString = (IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String) ?? ""
    return (vendorID, productName, primaryUsagePage, primaryUsage, locationID, transportString)
}

private func hidDeviceMatchingCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    device: IOHIDDevice
) {
    guard result == kIOReturnSuccess, let context else { return }
    let metadata = extractDeviceMetadata(from: device)

    guard isXboxOrGamepadDevice(
        vendorID: metadata.vendorID,
        productName: metadata.productName,
        primaryUsagePage: metadata.primaryUsagePage,
        primaryUsage: metadata.primaryUsage
    ) else {
        return
    }

    let box = Unmanaged<HIDCallbackBox>.fromOpaque(context).takeUnretainedValue()
    let deviceKey = UInt(bitPattern: Unmanaged.passUnretained(device).toOpaque())
    let hint = HIDTransportHint(
        vendorID: metadata.vendorID,
        productName: metadata.productName,
        locationID: metadata.locationID,
        transport: ControllerTransport(hidTransportString: metadata.transportString)
    )
    box.transportRegistry.upsert(hint, forDeviceKey: deviceKey)
    box.logger.debug(
        "Matched passive HID controller: vid=0x\(String(metadata.vendorID, radix: 16), privacy: .public) transport=\(hint.transport.displayLabel, privacy: .public)"
    )
    box.onDeviceInventoryChange()
}

private func hidDeviceRemovalCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    device: IOHIDDevice
) {
    guard result == kIOReturnSuccess, let context else { return }
    let box = Unmanaged<HIDCallbackBox>.fromOpaque(context).takeUnretainedValue()
    let deviceKey = UInt(bitPattern: Unmanaged.passUnretained(device).toOpaque())
    box.transportRegistry.remove(forDeviceKey: deviceKey)
    box.onDeviceInventoryChange()
}

private func hidInputValueCallback(
    context: UnsafeMutableRawPointer?,
    result: IOReturn,
    sender: UnsafeMutableRawPointer?,
    value: IOHIDValue
) {
    guard result == kIOReturnSuccess, let context else { return }

    let element = IOHIDValueGetElement(value)
    let device = IOHIDElementGetDevice(element)
    let metadata = extractDeviceMetadata(from: device)

    // Strictly reject non-gamepad / keyboard devices (T-01-08).
    guard isXboxOrGamepadDevice(
        vendorID: metadata.vendorID,
        productName: metadata.productName,
        primaryUsagePage: metadata.primaryUsagePage,
        primaryUsage: metadata.primaryUsage
    ) else {
        return
    }

    let usagePage = Int(IOHIDElementGetUsagePage(element))
    let usage = Int(IOHIDElementGetUsage(element))
    let intValue = IOHIDValueGetIntegerValue(value)
    let box = Unmanaged<HIDCallbackBox>.fromOpaque(context).takeUnretainedValue()

    // Capture Consumer Page 0x0C / Usage 0x0223 (AC Home) for Xbox Guide button.
    if usagePage == kHIDPage_Consumer && usage == kHIDUsage_Csmr_ACHome {
        let pressed = intValue != 0
        let controllerID = ControllerID(
            hidVendorID: metadata.vendorID,
            locationID: metadata.locationID,
            fallbackName: metadata.productName
        )
        let transport = ControllerTransport(hidTransportString: metadata.transportString)

        box.onSignal(
            .guideButtonChanged(
                controllerID: controllerID,
                isPressed: pressed,
                source: .ioHID,
                transportHint: transport
            )
        )
        return
    }

    // Research Open Question #1: Emit .debug telemetry strictly for non-zero button/consumer/vendor
    // presses on Microsoft Vendor ID 0x045E to reveal USB-C Guide HID usage if different from 0x0223.
    if metadata.vendorID == 0x045E && intValue != 0 {
        let elementType = IOHIDElementGetType(element)
        let isDiagnosticButton = elementType == kIOHIDElementTypeInput_Button
            || usagePage == kHIDPage_Button
            || usagePage == kHIDPage_Consumer
            || usagePage >= 0xFF00

        if isDiagnosticButton {
            box.logger.debug(
                "Microsoft HID 0x045E button press: usagePage=0x\(String(usagePage, radix: 16), privacy: .public) usage=0x\(String(usage, radix: 16), privacy: .public) transport=\(metadata.transportString, privacy: .public)"
            )
        }
    }
}
