import AppKit
import Foundation
import OSLog
import MacGameBarCore

@MainActor
public final class DiagnosticFeedbackService {
    private let logger = Logger(
        subsystem: "com.macgamebar.MacGameBar",
        category: "DiagnosticFeedbackService"
    )

    private var bannerPanel: NSPanel?
    private var titleLabel: NSTextField?
    private var subtitleLabel: NSTextField?
    private var dismissTask: Task<Void, Never>?

    public init() {}

    public func presentFeedback(
        for event: TriggerEvent,
        soundEnabled: Bool,
        bannerEnabled: Bool
    ) {
        if soundEnabled {
            playSoundCue(for: event.kind)
        }

        if bannerEnabled {
            showTestBanner(for: event)
        }
    }

    public func presentHintBanner(
        title: String,
        subtitle: String,
        durationSeconds: TimeInterval = 4.5
    ) {
        let panel = ensureBannerPanel()
        let hintSize = NSSize(width: 520, height: 68)
        resizeBannerPanel(panel, to: hintSize)

        titleLabel?.stringValue = title
        subtitleLabel?.stringValue = subtitle

        positionTopCenterBannerPanel(panel)
        panel.orderFrontRegardless()

        let durationMs = max(500, Int((durationSeconds * 1000.0).rounded()))
        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(durationMs))
            guard let self, !Task.isCancelled else { return }
            self.bannerPanel?.orderOut(nil)
            self.dismissTask = nil
        }
    }

    public func dismissBanner() {
        dismissTask?.cancel()
        dismissTask = nil
        bannerPanel?.orderOut(nil)
    }

    private func playSoundCue(for kind: TriggerKind) {
        let soundName: NSSound.Name
        switch kind {
        case .guideShortPress, .guideLongPress:
            soundName = NSSound.Name("Tink")
        case .fallbackChord:
            soundName = NSSound.Name("Pop")
        }

        if let sound = NSSound(named: soundName)?.copy() as? NSSound {
            sound.play()
        } else if let sound = NSSound(named: soundName) {
            sound.stop()
            sound.play()
        } else {
            logger.debug("System diagnostic sound '\(soundName, privacy: .public)' unavailable")
        }
    }

    private func showTestBanner(for event: TriggerEvent) {
        let panel = ensureBannerPanel()
        resizeBannerPanel(panel, to: NSSize(width: 316, height: 64))

        titleLabel?.stringValue = event.kind.displayName
        subtitleLabel?.stringValue = "\(event.controllerName) • \(event.source.displayName) • \(event.holdDurationMs) ms"

        positionBannerPanel(panel)
        panel.orderFrontRegardless()

        dismissTask?.cancel()
        dismissTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(1500))
            guard let self, !Task.isCancelled else { return }
            self.bannerPanel?.orderOut(nil)
            self.dismissTask = nil
        }
    }

    private func ensureBannerPanel() -> NSPanel {
        if let existing = bannerPanel {
            return existing
        }

        let panelSize = NSSize(width: 316, height: 64)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let effectView = NSVisualEffectView(frame: NSRect(origin: .zero, size: panelSize))
        effectView.autoresizingMask = [.width, .height]
        effectView.material = .hudWindow
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.wantsLayer = true
        effectView.layer?.cornerRadius = 12
        effectView.layer?.masksToBounds = true

        let iconView = NSImageView()
        iconView.translatesAutoresizingMaskIntoConstraints = false
        if let symbol = NSImage(
            systemSymbolName: "gamecontroller.fill",
            accessibilityDescription: "MacGameBar Trigger"
        ) {
            let config = NSImage.SymbolConfiguration(pointSize: 18, weight: .semibold)
            iconView.image = symbol.withSymbolConfiguration(config)
        }
        iconView.contentTintColor = .controlAccentColor

        let titleField = NSTextField(labelWithString: "")
        titleField.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        titleField.textColor = .labelColor
        titleField.lineBreakMode = .byTruncatingTail

        let subtitleField = NSTextField(labelWithString: "")
        subtitleField.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        subtitleField.textColor = .secondaryLabelColor
        subtitleField.lineBreakMode = .byTruncatingTail

        let textStack = NSStackView(views: [titleField, subtitleField])
        textStack.orientation = .vertical
        textStack.alignment = .leading
        textStack.spacing = 2
        textStack.translatesAutoresizingMaskIntoConstraints = false

        let rowStack = NSStackView(views: [iconView, textStack])
        rowStack.orientation = .horizontal
        rowStack.alignment = .centerY
        rowStack.spacing = 10
        rowStack.translatesAutoresizingMaskIntoConstraints = false

        effectView.addSubview(rowStack)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 24),
            iconView.heightAnchor.constraint(equalToConstant: 24),
            rowStack.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 14),
            rowStack.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -14),
            rowStack.centerYAnchor.constraint(equalTo: effectView.centerYAnchor)
        ])

        panel.contentView = effectView

        self.bannerPanel = panel
        self.titleLabel = titleField
        self.subtitleLabel = subtitleField
        return panel
    }

    private func resizeBannerPanel(_ panel: NSPanel, to size: NSSize) {
        panel.setContentSize(size)
        panel.contentView?.frame = NSRect(origin: .zero, size: size)
    }

    private func positionBannerPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visibleFrame = screen.visibleFrame
        let margin: CGFloat = 16
        let origin = NSPoint(
            x: visibleFrame.maxX - panel.frame.width - margin,
            y: visibleFrame.maxY - panel.frame.height - margin
        )
        panel.setFrameOrigin(origin)
    }

    private func positionTopCenterBannerPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visibleFrame = screen.visibleFrame
        let topMargin: CGFloat = 24
        let origin = NSPoint(
            x: visibleFrame.midX - (panel.frame.width / 2),
            y: visibleFrame.maxY - panel.frame.height - topMargin
        )
        panel.setFrameOrigin(origin)
    }
}
