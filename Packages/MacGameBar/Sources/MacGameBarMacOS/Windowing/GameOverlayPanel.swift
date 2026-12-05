import AppKit
import Foundation

@MainActor
public final class GameOverlayPanel: NSPanel {
    /// Default level sits strictly above macOS status bar (.statusBar = 25) and full-screen WebKit
    /// Xbox stream windows (statusBar + 1 / + 2) so the Game Bar always floats cleanly on top.
    private static let defaultOverlayLevel = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 5)

    public var onCancelPressed: (() -> Void)?

    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isReleasedWhenClosed = false
        isMovable = false
        minSize = .zero
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        level = Self.defaultOverlayLevel
    }

    /// Prevent AppKit from constraining the Full-Screen Hub panel below the macOS Menu Bar or above the Dock.
    public override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        frameRect
    }

    public override var canBecomeKey: Bool {
        true
    }

    public override var canBecomeMain: Bool {
        false
    }

    public func setElevatedLevel(_ elevated: Bool) {
        level = elevated ? .screenSaver : Self.defaultOverlayLevel
    }

    public override func cancelOperation(_ sender: Any?) {
        onCancelPressed?()
    }
}
