import AppKit
import SwiftUI
import MacGameBarCore
import MacGameBarMacOS

@MainActor
public final class MacGameBarAppDelegate: NSObject, NSApplicationDelegate {
    public let coordinator = AgentCoordinator()

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        coordinator.registerFocusGraph(CompactOverlayView.defaultFocusGraph(), preservingFocus: false)
        coordinator.configureOverlayContent { [coordinator] in
            let hostingView = NSHostingView(rootView: CompactOverlayView(coordinator: coordinator))
            hostingView.sizingOptions = []
            hostingView.wantsLayer = true
            return hostingView
        }
        coordinator.start()
    }

    public func applicationWillTerminate(_ notification: Notification) {
        coordinator.stop()
    }
}

public struct MacGameBarRootScene: Scene {
    public let coordinator: AgentCoordinator

    public init(coordinator: AgentCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(coordinator: coordinator)
        } label: {
            menuBarIcon
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(coordinator: coordinator)
        }
    }

    @ViewBuilder
    private var menuBarIcon: some View {
        switch coordinator.menuBarIconState {
        case .disconnected:
            Image(systemName: MenuBarIconState.disconnected.symbolName)
                .symbolRenderingMode(.hierarchical)
                .accessibilityLabel(Text("MacGameBar"))
        case .connected:
            Image(systemName: MenuBarIconState.connected.symbolName)
                .symbolRenderingMode(.hierarchical)
                .accessibilityLabel(Text("MacGameBar"))
        case .pulsing:
            Image(systemName: MenuBarIconState.pulsing.symbolName)
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.accentColor, Color.primary)
                .accessibilityLabel(Text("MacGameBar"))
        }
    }
}
