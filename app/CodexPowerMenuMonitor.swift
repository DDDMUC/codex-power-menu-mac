import AppKit
import Foundation

private let codexBundleID = "com.openai.codex"
private let powerMenuBundleID = "local.codex.chatgpt-power-menu"

@main
private struct CodexPowerMenuMonitor {
    private static var isOpeningPowerMenu = false

    static func main() {
        let workspace = NSWorkspace.shared
        let observer = workspace.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: workspace,
            queue: .main
        ) { notification in
            guard
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                app.bundleIdentifier == codexBundleID
            else {
                return
            }

            openPowerMenuIfNeeded()
        }

        // Cover the case where the monitor is installed while Codex is already running.
        if workspace.runningApplications.contains(where: { $0.bundleIdentifier == codexBundleID }) {
            openPowerMenuIfNeeded()
        }

        withExtendedLifetime(observer) {
            RunLoop.main.run()
        }
    }

    private static func openPowerMenuIfNeeded() {
        guard !isOpeningPowerMenu else { return }
        guard NSRunningApplication.runningApplications(withBundleIdentifier: powerMenuBundleID).isEmpty else { return }
        isOpeningPowerMenu = true

        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(600)) {
            if !NSRunningApplication.runningApplications(withBundleIdentifier: powerMenuBundleID).isEmpty {
                isOpeningPowerMenu = false
                return
            }

            let helperURL = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
            let appURL = helperURL
                .deletingLastPathComponent()
                .deletingLastPathComponent()
                .deletingLastPathComponent()

            guard appURL.pathExtension == "app" else {
                NSLog("Codex Power Menu monitor could not locate its containing app bundle.")
                isOpeningPowerMenu = false
                return
            }

            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = false
            NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
                if let error {
                    NSLog("Codex Power Menu could not be opened: %@", error.localizedDescription)
                }
                DispatchQueue.main.async {
                    isOpeningPowerMenu = false
                }
            }
        }
    }
}
