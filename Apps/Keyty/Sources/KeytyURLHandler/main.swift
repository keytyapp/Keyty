//
//  main.swift
//  KeytyURLHandler
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import AppKit
import OSLog

/// Launch Services can activate a running URL handler. This background app
/// forwards the command to the containing Keyty app with activation disabled.
@MainActor
private final class URLHandler: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "app.keyty.Keyty", category: "URL automation")

    private let keytyURL = Bundle.main.bundleURL
        .deletingLastPathComponent() // Helpers
        .deletingLastPathComponent() // Contents
        .deletingLastPathComponent()

    private var pendingURLs: [URL] = []
    private var isForwarding = false
    private var quitTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        self.forwardPendingURLs()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        self.pendingURLs.append(contentsOf: urls.compactMap { AutomationCommand(publicURL: $0)?.forwardedURL })
        self.forwardPendingURLs()
    }

    private func forwardPendingURLs() {
        guard !self.isForwarding else { return }

        self.quitTimer?.invalidate()
        guard !self.pendingURLs.isEmpty else {
            // Keep the receiver available while the caller dispatches follow-up links.
            self.quitTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: false) { _ in
                MainActor.assumeIsolated { NSApp.terminate(nil) }
            }
            return
        }

        let urls = self.pendingURLs
        self.pendingURLs.removeAll()
        self.isForwarding = true

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.allowsRunningApplicationSubstitution = false
        configuration.promptsUserIfNeeded = false
        NSWorkspace.shared.open(urls, withApplicationAt: self.keytyURL, configuration: configuration) { [weak self] _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error = error as NSError? {
                    self.logger.error("Could not forward automation to Keyty: \(error.domain, privacy: .public) \(error.code)")
                }
                self.isForwarding = false
                self.forwardPendingURLs()
            }
        }
    }
}

let app = NSApplication.shared
MainActor.assumeIsolated {
    let delegate = URLHandler()
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
}
