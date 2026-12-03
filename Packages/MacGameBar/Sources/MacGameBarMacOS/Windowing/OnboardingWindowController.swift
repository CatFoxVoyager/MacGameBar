import AppKit
import Foundation
import OSLog

@MainActor
public final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private static let targetSize = NSSize(width: 720, height: 560)

    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "OnboardingWindowController"
    )

    public var contentViewProvider: (() -> NSView)?
    public var onWindowClosed: (() -> Void)?

    private var window: NSWindow?
    private var hasAttachedContentView: Bool = false
    private var isPresented: Bool = false

    public var isVisible: Bool {
        window?.isVisible ?? false
    }

    public var hasContentProvider: Bool {
        contentViewProvider != nil
    }

    public override init() {
        super.init()
    }

    public func show() {
        let onboardingWindow = ensureWindow()
        attachContentViewIfNeeded(to: onboardingWindow)

        if !onboardingWindow.isVisible {
            centerWindowOnActiveScreen(onboardingWindow)
        }

        isPresented = true
        NSApp.activate()
        onboardingWindow.makeKeyAndOrderFront(nil)
        logger.info("Presented onboarding wizard window")
    }

    public func close() {
        if let onboardingWindow = window, onboardingWindow.isVisible {
            onboardingWindow.orderOut(nil)
        }
        notifyClosedIfNeeded()
    }

    public func windowWillClose(_ notification: Notification) {
        notifyClosedIfNeeded()
    }

    private func ensureWindow() -> NSWindow {
        if let existing = window {
            return existing
        }

        let created = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.targetSize),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        created.title = "MacGameBar Setup"
        created.isReleasedWhenClosed = false
        created.setContentSize(Self.targetSize)
        created.minSize = Self.targetSize
        created.maxSize = Self.targetSize
        created.collectionBehavior = [.moveToActiveSpace]
        created.delegate = self

        window = created
        hasAttachedContentView = false
        return created
    }

    private func attachContentViewIfNeeded(to onboardingWindow: NSWindow) {
        guard !hasAttachedContentView, let provider = contentViewProvider else {
            return
        }

        let view = provider()
        view.frame = NSRect(origin: .zero, size: Self.targetSize)
        view.autoresizingMask = [.width, .height]
        onboardingWindow.contentView = view
        hasAttachedContentView = true
    }

    private func centerWindowOnActiveScreen(_ onboardingWindow: NSWindow) {
        let cursorLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSMouseInRect(cursorLocation, $0.frame, false) })
            ?? NSScreen.main
            ?? NSScreen.screens.first

        guard let screen else {
            onboardingWindow.center()
            return
        }

        let visibleFrame = screen.visibleFrame
        let windowSize = onboardingWindow.frame.size
        let originX = (visibleFrame.midX - (windowSize.width / 2.0)).rounded()
        let originY = (visibleFrame.midY - (windowSize.height / 2.0)).rounded()
        onboardingWindow.setFrameOrigin(NSPoint(x: originX, y: originY))
    }

    private func notifyClosedIfNeeded() {
        guard isPresented else {
            return
        }
        isPresented = false
        if NSApp.activationPolicy() != .accessory {
            NSApp.setActivationPolicy(.accessory)
        }
        logger.info("Closed onboarding wizard window; returned to menu-bar accessory mode")
        onWindowClosed?()
    }
}
