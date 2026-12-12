//
//  AutomationCommand+Apply.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

extension AutomationCommand {
    @MainActor
    func apply(settings: AppSettingsContainer, captureController: CaptureController) {
        guard settings.appSettings.allowsURLAutomation else { return }

        switch self {
        case .enableVisualizers:
            captureController.setCapturing(true)
        case .disableVisualizers:
            captureController.setCapturing(false)
        case .enableKeyboardVisualizer:
            settings.keyboardVisualizerSettings.isEnabled = true
        case .disableKeyboardVisualizer:
            settings.keyboardVisualizerSettings.isEnabled = false
        case .enablePointerRing, .disablePointerRing:
            let enabled = self == .enablePointerRing
            if settings.pointerRingSettings.isEnabled != enabled {
                settings.pointerRingSettings.isEnabled = enabled
            }
        case .enablePointerIcon, .disablePointerIcon:
            let enabled = self == .enablePointerIcon
            if settings.pointerIconSettings.isEnabled != enabled {
                settings.pointerIconSettings.isEnabled = enabled
            }
        case .enablePointerRipples, .disablePointerRipples:
            let enabled = self == .enablePointerRipples
            if settings.pointerRipplesSettings.isEnabled != enabled {
                settings.pointerRipplesSettings.isEnabled = enabled
            }
        }
    }
}
