import AppKit
import SwiftUI

private let chatGPTBundleID = "com.openai.codex"

@MainActor
private final class PowerMenuModel: ObservableObject {
    @Published private(set) var status = "Checking ChatGPT…"
    @Published private(set) var busy = false

    func refresh() {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: chatGPTBundleID)
        status = apps.isEmpty ? "ChatGPT is not running" : "ChatGPT is running"
    }

    func run(_ action: PowerAction) {
        guard !busy else { return }
        busy = true
        status = action == .restart ? "Restarting ChatGPT…" : "Quitting ChatGPT…"

        Task { @MainActor in
            do {
                // Keep the menu responsive and make the action visibly deliberate.
                try await Task.sleep(for: .milliseconds(600))
                switch action {
                case .quit:
                    try await requestGracefulQuit()
                    status = "ChatGPT has quit"
                case .restart:
                    try await requestGracefulQuit()
                    try await launchChatGPT()
                    status = "ChatGPT has restarted"
                }
            } catch {
                status = "Action failed: \(error.localizedDescription)"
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
            return "ChatGPT Desktop was not found."
        case .quitRejected:
            return "ChatGPT did not accept the graceful quit request."
        case .quitTimedOut:
            return "ChatGPT is still running. It was not force-terminated."
        case .launchTimedOut:
            return "ChatGPT did not appear after launch."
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

            Button("Restart ChatGPT") { model.run(.restart) }
                .disabled(model.busy)

            Button("Quit ChatGPT") { model.run(.quit) }
                .disabled(model.busy)

            Divider()

            Button("Quit Power Menu") { NSApplication.shared.terminate(nil) }
        } label: {
            Image(systemName: "power")
        }
        .menuBarExtraStyle(.menu)
    }
}
