//
//  SettingsContext.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

@MainActor
final class SettingsContext {
    let settings: AppSettingsContainer
    let shortcutManager: ShortcutManager
    let captureController: CaptureController
    let pointerRingVisualizer: PointerRingVisualizer
    let pointerRipplesVisualizer: PointerRipplesVisualizer
    let permissionsService: any PermissionsService
    let updateService: any UpdateService
    let placementCoordinator: any KeyboardVisualizerPlacementCoordinating
    let settingsBackupService: any SettingsBackupService

    var appSettings: any AppSettingsProtocol { self.settings.appSettings }
    var pointerRingSettings: any PointerRingSettingsProtocol & ReactiveSettings { self.settings.pointerRingSettings }
    var pointerRipplesSettings: any PointerRipplesSettingsProtocol & ReactiveSettings { self.settings.pointerRipplesSettings }
    var pointerIconSettings: any PointerIconSettingsProtocol & ReactiveSettings { self.settings.pointerIconSettings }
    var keyboardVisualizerSettings: KeyboardVisualizerSettings { self.settings.keyboardVisualizerSettings }

    init(
        settings: AppSettingsContainer,
        shortcutManager: ShortcutManager,
        captureController: CaptureController,
        pointerRingVisualizer: PointerRingVisualizer,
        pointerRipplesVisualizer: PointerRipplesVisualizer,
        permissionsService: any PermissionsService,
        updateService: any UpdateService,
        placementCoordinator: any KeyboardVisualizerPlacementCoordinating
    ) {
        self.settings = settings
        self.shortcutManager = shortcutManager
        self.captureController = captureController
        self.pointerRingVisualizer = pointerRingVisualizer
        self.pointerRipplesVisualizer = pointerRipplesVisualizer
        self.permissionsService = permissionsService
        self.updateService = updateService
        self.placementCoordinator = placementCoordinator
        self.settingsBackupService = JSONSettingsBackupService(settings: settings, shortcutManager: shortcutManager)
    }

    func resetAllSettingsToDefaults() {
        self.settings.resetAllSettingsToDefaults()
        self.shortcutManager.reloadFromSettings()
    }
}
