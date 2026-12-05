import AppKit
import Foundation
import OSLog
import QuartzCore
import MacGameBarCore

@MainActor
public final class OverlayPanelController {
    private static let ultraCompactTargetSize = NSSize(width: 1060, height: 114)
    private static let ultraCompactTVTargetSize = NSSize(width: 1280, height: 148)
    private static let ultraCompactTopMargin: CGFloat = 24
    private static let ultraCompactTVTopMargin: CGFloat = 36
    private static let compactTargetSize = NSSize(width: 1020, height: 660)
    private static let compactTVTargetSize = NSSize(width: 1260, height: 780)
    private static let compactOverscanMargin: CGFloat = 48
    private static let compactTVOverscanMargin: CGFloat = 56
    private static let fullScreenOverscanMargin: CGFloat = 24
    private static let fullScreenTVOverscanMargin: CGFloat = 36
    private static let presentationAnimationDuration: TimeInterval = 0.22

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "OverlayPanelController"
    )

    public var contentViewProvider: (() -> NSView)?
    public var onRequestDismiss: (() -> Void)?

    private var panel: GameOverlayPanel?
    private var previousFrontmostApp: NSRunningApplication?
    private var currentPresentation: OverlayPresentation = .hidden
    private var elevatedLevel: Bool = false
    private var tvModeEnabled: Bool = false
    private var hasAttachedContentView: Bool = false
    private nonisolated(unsafe) var screenObserverToken: NSObjectProtocol?
    private nonisolated(unsafe) var wakeObserverToken: NSObjectProtocol?

    public init() {
        screenObserverToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleScreenParametersChanged(reason: "screen parameters changed")
            }
        }

        wakeObserverToken = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleScreenParametersChanged(reason: "system wake")
            }
        }
    }

    deinit {
        if let token = screenObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
        if let token = wakeObserverToken {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
        }
    }

    public func show(presentation: OverlayPresentation) {
        guard presentation.isVisible else {
            return
        }

        if currentPresentation.isVisible {
            setPresentation(presentation, animated: true)
            return
        }

        capturePreviousFrontmostApp()

        let overlayPanel = ensurePanel()
        hideRegularApplicationWindows(excluding: overlayPanel)
        attachContentViewIfNeeded(to: overlayPanel)
        overlayPanel.setElevatedLevel(elevatedLevel)

        let screen = resolveActiveScreen()
        let frame = targetFrame(for: presentation, on: screen)

        currentPresentation = presentation
        overlayPanel.hasShadow = presentation != .fullScreenHub
        overlayPanel.setFrame(frame, display: true)
        overlayPanel.contentView?.frame = NSRect(origin: .zero, size: frame.size)
        NSApp.activate()
        overlayPanel.makeKeyAndOrderFront(nil)

        logger.info(
            "Overlay presented (mode=\(presentation.rawValue, privacy: .public), elevated=\(self.elevatedLevel, privacy: .public), frame=\(Int(frame.width))x\(Int(frame.height)))"
        )
    }

    public func setPresentation(_ presentation: OverlayPresentation, animated: Bool = true) {
        guard presentation.isVisible else {
            hide(restorePreviousApp: true)
            return
        }

        if currentPresentation == .hidden {
            show(presentation: presentation)
            return
        }

        let overlayPanel = ensurePanel()
        hideRegularApplicationWindows(excluding: overlayPanel)
        attachContentViewIfNeeded(to: overlayPanel)
        overlayPanel.setElevatedLevel(elevatedLevel)

        let target = targetFrame(for: presentation, on: resolveActiveScreen())
        currentPresentation = presentation
        overlayPanel.hasShadow = presentation != .fullScreenHub

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.presentationAnimationDuration
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                overlayPanel.animator().setFrame(target, display: true)
            }
        } else {
            overlayPanel.setFrame(target, display: true)
        }
        overlayPanel.contentView?.frame = NSRect(origin: .zero, size: target.size)

        NSApp.activate()
        overlayPanel.makeKeyAndOrderFront(nil)

        logger.info(
            "Overlay presentation transitioned (mode=\(presentation.rawValue, privacy: .public), animated=\(animated, privacy: .public), frame=\(Int(target.width))x\(Int(target.height)))"
        )
    }

    public func hide(restorePreviousApp: Bool = true) {
        if !restorePreviousApp {
            previousFrontmostApp = nil
        }

        guard panel != nil || currentPresentation != .hidden else {
            return
        }

        currentPresentation = .hidden
        panel?.orderOut(nil)

        if restorePreviousApp {
            if let app = previousFrontmostApp {
                previousFrontmostApp = nil
                if !app.isTerminated {
                    app.activate()
                    logger.debug(
                        "Restored activation to previous frontmost app '\(app.localizedName ?? app.bundleIdentifier ?? "unknown", privacy: .public)'"
                    )
                }
            }
        } else {
            previousFrontmostApp = nil
            logger.debug("Suppressed previous frontmost app restoration for launch handoff")
        }

        logger.info("Overlay dismissed via orderOut(nil)")
    }

    public func setElevatedLevel(_ elevated: Bool) {
        elevatedLevel = elevated
        panel?.setElevatedLevel(elevated)
    }

    public func setTVModeEnabled(_ enabled: Bool, animated: Bool = true) {
        guard tvModeEnabled != enabled else { return }
        tvModeEnabled = enabled
        guard currentPresentation.isVisible, let overlayPanel = panel else { return }

        let target = targetFrame(for: currentPresentation, on: resolveActiveScreen())
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = Self.presentationAnimationDuration
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                overlayPanel.animator().setFrame(target, display: true)
            }
        } else {
            overlayPanel.setFrame(target, display: true)
        }
    }

    public func stop() {
        if let token = screenObserverToken {
            NotificationCenter.default.removeObserver(token)
            screenObserverToken = nil
        }
        if let token = wakeObserverToken {
            NSWorkspace.shared.notificationCenter.removeObserver(token)
            wakeObserverToken = nil
        }

        hide()
        panel?.onCancelPressed = nil
        panel = nil
        hasAttachedContentView = false
    }

    private func ensurePanel() -> GameOverlayPanel {
        if let existing = panel {
            return existing
        }

        let initialFrame = targetFrame(for: .compactBar, on: resolveActiveScreen())
        let created = GameOverlayPanel(contentRect: initialFrame)
        created.setElevatedLevel(elevatedLevel)
        created.onCancelPressed = { [weak self] in
            self?.onRequestDismiss?()
        }
        panel = created
        hasAttachedContentView = false
        return created
    }

    private func attachContentViewIfNeeded(to overlayPanel: GameOverlayPanel) {
        guard !hasAttachedContentView, let provider = contentViewProvider else {
            return
        }

        let view = provider()
        view.frame = NSRect(origin: .zero, size: overlayPanel.frame.size)
        view.autoresizingMask = [.width, .height]
        overlayPanel.contentView = view
        hasAttachedContentView = true
    }

    private func capturePreviousFrontmostApp() {
        guard let frontmost = NSWorkspace.shared.frontmostApplication else {
            previousFrontmostApp = nil
            return
        }

        if let selfBundleID = Bundle.main.bundleIdentifier,
           frontmost.bundleIdentifier == selfBundleID {
            return
        }

        if frontmost.processIdentifier == ProcessInfo.processInfo.processIdentifier {
            return
        }

        previousFrontmostApp = frontmost
    }

    private func hideRegularApplicationWindows(excluding overlayPanel: NSPanel) {
        for window in NSApp.windows {
            if window === overlayPanel {
                continue
            }
            guard window.isVisible else {
                continue
            }

            let className = NSStringFromClass(type(of: window))

            // Never orderOut NSStatusBarWindow (the menu bar icon itself).
            if className.contains("NSStatusBarWindow") {
                continue
            }

            // Always dismiss the MenuBarExtra popover window when entering the Game Bar,
            // Dashboard, Hub, or Settings overlay so it never lingers behind/above the bar.
            if className.contains("MenuBarExtra") || className.contains("Popover") {
                logger.debug("Closing MenuBarExtra popover window before overlay summon")
                window.orderOut(nil)
                continue
            }

            if window is NSPanel {
                continue
            }

            // Keep elevated full-screen Xbox stream windows visible behind the floating Game Bar.
            if window.level.rawValue >= NSWindow.Level.mainMenu.rawValue {
                continue
            }

            logger.debug("Ordering out non-auxiliary window before overlay summon")
            window.orderOut(nil)
        }
    }

    private func handleScreenParametersChanged(reason: String) {
        guard currentPresentation.isVisible, let overlayPanel = panel else {
            return
        }

        let updatedFrame = targetFrame(for: currentPresentation, on: resolveActiveScreen())
        overlayPanel.setFrame(updatedFrame, display: true)
        logger.debug("Re-clamped overlay frame after \(reason, privacy: .public)")
    }

    private func resolveActiveScreen() -> NSScreen? {
        let cursorLocation = NSEvent.mouseLocation
        if let cursorScreen = NSScreen.screens.first(where: { NSMouseInRect(cursorLocation, $0.frame, false) }) {
            return cursorScreen
        }
        return NSScreen.main ?? NSScreen.screens.first
    }

    private func targetFrame(for presentation: OverlayPresentation, on screen: NSScreen?) -> NSRect {
        guard let screen else {
            return NSRect(origin: .zero, size: Self.compactTargetSize)
        }

        switch presentation {
        case .hidden:
            return .zero

        case .ultraCompactStrip:
            let topMargin = tvModeEnabled ? Self.ultraCompactTVTopMargin : Self.ultraCompactTopMargin
            let targetSize = tvModeEnabled ? Self.ultraCompactTVTargetSize : Self.ultraCompactTargetSize
            let sideMargin = tvModeEnabled ? Self.compactTVOverscanMargin : Self.compactOverscanMargin
            let insetBounds = screen.visibleFrame.insetBy(
                dx: sideMargin,
                dy: topMargin
            )
            let safeBounds = (insetBounds.width > 0 && insetBounds.height > 0)
                ? insetBounds
                : screen.visibleFrame

            let width = min(targetSize.width, max(1, safeBounds.width)).rounded()
            let height = min(targetSize.height, max(1, safeBounds.height)).rounded()
            let originX = (safeBounds.midX - (width / 2.0)).rounded()
            let originY = (safeBounds.maxY - height).rounded()
            return NSRect(x: originX, y: originY, width: width, height: height)

        case .compactBar:
            let overscan = tvModeEnabled ? Self.compactTVOverscanMargin : Self.compactOverscanMargin
            let targetSize = tvModeEnabled ? Self.compactTVTargetSize : Self.compactTargetSize
            let insetBounds = screen.visibleFrame.insetBy(
                dx: overscan,
                dy: overscan
            )
            let safeBounds = (insetBounds.width > 0 && insetBounds.height > 0)
                ? insetBounds
                : screen.visibleFrame

            let width = min(targetSize.width, max(1, safeBounds.width)).rounded()
            let height = min(targetSize.height, max(1, safeBounds.height)).rounded()
            let originX = (safeBounds.midX - (width / 2.0)).rounded()
            let originY = (safeBounds.midY - (height / 2.0)).rounded()
            return NSRect(x: originX, y: originY, width: width, height: height)

        case .fullScreenHub:
            // True edge-to-edge full-screen covering Menu Bar and Dock; internal TV overscan
            // padding is applied inside FullScreenHubView so the backdrop fills 100% of the display.
            return screen.frame.integral
        }
    }
}
