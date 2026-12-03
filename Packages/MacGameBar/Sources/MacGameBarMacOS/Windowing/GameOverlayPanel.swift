import AppKit
import Foundation

@MainActor
public final class GameOverlayPanel: NSPanel {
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
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle
        ]
        level = .statusBar
    }

    public override var canBecomeKey: Bool {
        true
    }

    public override var canBecomeMain: Bool {
        false
    }

    public func setElevatedLevel(_ elevated: Bool) {
        level = elevated ? .screenSaver : .statusBar
    }

    public override func cancelOperation(_ sender: Any?) {
        onCancelPressed?()
    }
}
