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
            AgentStatusPopoverView(coordinator: coordinator)
        } label: {
            Image(systemName: coordinator.menuBarIconState.symbolName)
                .symbolRenderingMode(.hierarchical)
                .accessibilityLabel(Text("MacGameBar"))
        }
        .menuBarExtraStyle(.window)
    }
}

private struct AgentStatusPopoverView: View {
    let coordinator: AgentCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: coordinator.menuBarIconState.symbolName)
                    .font(.title3)
                Text("MacGameBar")
                    .font(.headline)
                Spacer()
                Text(coordinator.isRunning ? "Active" : "Stopped")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Controllers")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if coordinator.connectedControllers.isEmpty {
                        Text("None Connected")
                            .font(.subheadline)
                    } else {
                        Text("\(coordinator.connectedControllers.count) Connected")
                            .font(.subheadline)
                    }
                }

                HStack {
                    Text("Launch at Login")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(loginStatusLabel)
                        .font(.subheadline)
                }
            }

            Divider()

            HStack {
                Spacer()
                Button("Quit MacGameBar") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q")
            }
        }
        .padding(14)
        .frame(width: 280)
        .onAppear {
            coordinator.refreshSystemStatuses()
        }
    }

    private var loginStatusLabel: LocalizedStringKey {
        switch coordinator.loginItemStatus {
        case .notRegistered:
            return "Off"
        case .enabled:
            return "On"
        case .requiresApproval:
            return "Requires Approval"
        case .notFound:
            return "Unavailable"
        }
    }
}
