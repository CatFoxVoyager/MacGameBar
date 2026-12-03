import SwiftUI
import MacGameBarUI

@main
struct MacGameBarApp: App {
    @NSApplicationDelegateAdaptor(MacGameBarAppDelegate.self) private var appDelegate

    var body: some Scene {
        MacGameBarRootScene(coordinator: appDelegate.coordinator)
    }
}
