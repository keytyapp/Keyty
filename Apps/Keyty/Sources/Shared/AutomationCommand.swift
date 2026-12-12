//
//  AutomationCommand.swift
//  Keyty and KeytyURLHandler
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import Foundation

enum AutomationCommand: String {
    case enableVisualizers = "visualizers/on"
    case disableVisualizers = "visualizers/off"
    case enableKeyboardVisualizer = "keyboard-visualizer/on"
    case disableKeyboardVisualizer = "keyboard-visualizer/off"
    case enablePointerRing = "mouse-visualizer/ring/on"
    case disablePointerRing = "mouse-visualizer/ring/off"
    case enablePointerIcon = "mouse-visualizer/icon/on"
    case disablePointerIcon = "mouse-visualizer/icon/off"
    case enablePointerRipples = "mouse-visualizer/ripples/on"
    case disablePointerRipples = "mouse-visualizer/ripples/off"

    // The sandboxed helper can forward only a scheme the containing app claims.
    private static let forwardingPrefix = "app.keyty.automation://"

    init?(publicURL: URL) {
        self.init(url: publicURL, prefix: "keyty://")
    }

    init?(forwardedURL: URL) {
        self.init(url: forwardedURL, prefix: Self.forwardingPrefix)
    }

    var forwardedURL: URL? {
        URL(string: Self.forwardingPrefix + self.rawValue)
    }

    private init?(url: URL, prefix: String) {
        let link = url.absoluteString
        guard link.hasPrefix(prefix) else { return nil }
        self.init(rawValue: String(link.dropFirst(prefix.count)))
    }
}
