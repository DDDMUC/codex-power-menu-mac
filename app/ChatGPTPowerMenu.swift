import AppKit
import SwiftUI

private let chatGPTBundleID = "com.openai.codex"

private func localizedString(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

@MainActor
private final class PowerMenuModel: ObservableObject {
    @Published private(set) var status = localizedString("status.checking")
    @Published private(set) var busy = false

    func refresh() {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: chatGPTBundleID)
        status = localizedString(apps.isEmpty ? "status.not_running" : "status.running")
    }

    func run(_ action: PowerAction) {
        guard !busy else { return }
        busy = true
        status = localizedString(action == .restart ? "status.restarting" : "status.quitting")

        Task { @MainActor in
            do {
                // Keep the menu responsive and make the action visibly deliberate.
                try await Task.sleep(for: .milliseconds(600))
                switch action {
                case .quit:
                    try await requestGracefulQuit()
                    status = localizedString("status.quit")
                case .restart:
                    try await requestGracefulQuit()
                    try await launchChatGPT()
                    status = localizedString("status.restarted")
                }
            } catch {
                status = String.localizedStringWithFormat(
                    NSLocalizedString("status.action_failed", comment: "Shown when a menu action fails"),
                    error.localizedDescription
                )
            }
            busy = false
        }
    }

    private func requestGracefulQuit() async throws {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: chatGPTBundleID)
        guard !apps.isEmpty else { return }

        for app in apps where !app.terminate() {
            throw PowerMenuError.quitRejected
        }

        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            if NSRunningApplication.runningApplications(withBundleIdentifier: chatGPTBundleID).isEmpty {
                return
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        throw PowerMenuError.quitTimedOut
    }

    private func launchChatGPT() async throws {
        guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: chatGPTBundleID) else {
            throw PowerMenuError.appNotInstalled
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: ())
                }
            }
        }

        let deadline = Date().addingTimeInterval(30)
        while Date() < deadline {
            if !NSRunningApplication.runningApplications(withBundleIdentifier: chatGPTBundleID).isEmpty {
                return
            }
            try await Task.sleep(for: .milliseconds(250))
        }
        throw PowerMenuError.launchTimedOut
    }
}

private enum PowerAction {
    case quit
    case restart
}

private enum PowerMenuError: LocalizedError {
    case appNotInstalled
    case quitRejected
    case quitTimedOut
    case launchTimedOut

    var errorDescription: String? {
        switch self {
        case .appNotInstalled:
            return localizedString("error.app_not_installed")
        case .quitRejected:
            return localizedString("error.quit_rejected")
        case .quitTimedOut:
            return localizedString("error.quit_timed_out")
        case .launchTimedOut:
            return localizedString("error.launch_timed_out")
        }
    }
}

@main
private struct ChatGPTPowerMenuApp: App {
    @StateObject private var model = PowerMenuModel()

    var body: some Scene {
        MenuBarExtra {
            Text(model.status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .onAppear { model.refresh() }

            Divider()

            Button(localizedString("action.restart")) { model.run(.restart) }
                .disabled(model.busy)

            Button(localizedString("action.quit")) { model.run(.quit) }
                .disabled(model.busy)

            Divider()

            Button(localizedString("action.quit_power_menu")) { NSApplication.shared.terminate(nil) }
        } label: {
            Image(systemName: "power")
                .accessibilityLabel(localizedString("app.accessibility_label"))
        }
        .menuBarExtraStyle(.menu)
    }
}
