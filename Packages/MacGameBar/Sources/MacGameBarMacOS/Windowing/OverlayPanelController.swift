import AppKit
import Foundation
import OSLog
import MacGameBarCore

@MainActor
public final class OverlayPanelController {
    private static let compactTargetSize = NSSize(width: 1020, height: 660)
    private static let compactOverscanMargin: CGFloat = 48
    private static let fullScreenOverscanMargin: CGFloat = 32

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
    private var hasAttachedContentView: Bool = false
    private nonisolated(unsafe) var screenObserverToken: NSObjectProtocol?

    public init() {
        screenObserverToken = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleScreenParametersChanged()
            }
        }
    }

    deinit {
        if let token = screenObserverToken {
            NotificationCenter.default.removeObserver(token)
        }
    }

    public func show(presentation: OverlayPresentation) {
        guard presentation.isVisible else {
            return
        }

        if currentPresentation == .hidden {
            capturePreviousFrontmostApp()
        }

        let overlayPanel = ensurePanel()
        hideRegularApplicationWindows(excluding: overlayPanel)
        attachContentViewIfNeeded(to: overlayPanel)
        overlayPanel.setElevatedLevel(elevatedLevel)

        let screen = resolveActiveScreen()
        let frame = targetFrame(for: presentation, on: screen)

        currentPresentation = presentation
        overlayPanel.setFrame(frame, display: true)
        NSApp.activate()
        overlayPanel.makeKeyAndOrderFront(nil)

        logger.info(
            "Overlay presented (mode=\(presentation.rawValue, privacy: .public), elevated=\(self.elevatedLevel, privacy: .public))"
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

    public func stop() {
        if let token = screenObserverToken {
            NotificationCenter.default.removeObserver(token)
            screenObserverToken = nil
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
            if window is NSPanel {
                continue
            }
            guard window.isVisible else {
                continue
            }

            let className = NSStringFromClass(type(of: window))
            if className.contains("StatusBar") || className.contains("MenuBarExtra") {
                continue
            }
            if window.level == .statusBar || window.level == .mainMenu || window.level == .popUpMenu {
                continue
            }

            logger.debug("Ordering out non-auxiliary window before overlay summon")
            window.orderOut(nil)
        }
    }

    private func handleScreenParametersChanged() {
        guard currentPresentation.isVisible, let overlayPanel = panel else {
            return
        }

        let updatedFrame = targetFrame(for: currentPresentation, on: resolveActiveScreen())
        overlayPanel.setFrame(updatedFrame, display: true)
        logger.debug("Re-clamped overlay frame after screen parameter change")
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

        case .compactBar:
            let insetBounds = screen.visibleFrame.insetBy(
                dx: Self.compactOverscanMargin,
                dy: Self.compactOverscanMargin
            )
            let safeBounds = (insetBounds.width > 0 && insetBounds.height > 0)
                ? insetBounds
                : screen.visibleFrame

            let width = min(Self.compactTargetSize.width, max(1, safeBounds.width)).rounded()
            let height = min(Self.compactTargetSize.height, max(1, safeBounds.height)).rounded()
            let originX = (safeBounds.midX - (width / 2.0)).rounded()
            let originY = (safeBounds.midY - (height / 2.0)).rounded()
            return NSRect(x: originX, y: originY, width: width, height: height)

        case .fullScreenHub:
            let insetFrame = screen.frame.insetBy(
                dx: Self.fullScreenOverscanMargin,
                dy: Self.fullScreenOverscanMargin
            )
            let safeFrame = (insetFrame.width > 0 && insetFrame.height > 0)
                ? insetFrame
                : screen.frame
            return safeFrame.integral
        }
    }
}
