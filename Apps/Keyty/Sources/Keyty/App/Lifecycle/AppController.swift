//
//  AppController.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import AppKit
import CoreServices

#if !APP_STORE
import AppMover
#endif

@MainActor
final class AppController: NSObject {
    private let menuController: MenuController
    private let statusItemController: StatusItemController
    private let dependencies: AppDependencies
    private let updateService: any UpdateService
    private var permissionsObservationToken: PermissionObservationToken?
    
    private var hasReceivedOpenURLs = false
    private var requestedInteractiveLaunch = false
    private var isWaitingForLaunchURL = false

    override init() {
        self.updateService = UpdateServiceFactory.make()
        self.menuController = MenuController()
        let statusShortcutItem = self.menuController.makeStatusShortcutMenuItem()
        self.dependencies = AppDependencies(
            statusShortcutItem: statusShortcutItem,
            updateService: self.updateService
        )
        self.statusItemController = StatusItemController(
            menu: self.menuController.makeStatusMenu(
                shortcutItem: statusShortcutItem,
                settings: self.dependencies.settings
            ),
            shortcutItem: statusShortcutItem
        )
        super.init()
        self.menuController.setAppController(self)
        NSApp.mainMenu = self.menuController.makeMainMenu()
        self.dependencies.captureController.onCapturingChanged = { [weak self] isCapturing in
            self?.statusItemController.isCapturing = isCapturing
        }
        self.statusItemController.hasEventListeningPermission = self.dependencies.permissionsService.canCaptureInputEvents
        self.permissionsObservationToken = self.dependencies.permissionsService.observeChanges { [weak self] in
            Task { @MainActor [weak self] in
                self?.updatePermissionStatus()
            }
        }
    }
}

// MARK: - NSApplicationDelegate
extension AppController: NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        guard ProcessEnvironment.isRunningApp else {
            return
        }

        if self.hasReceivedOpenURLs {
            self.finishAutomationLaunch()
            return
        }

        guard self.requestedInteractiveLaunch else {
            // Launch Services can deliver a background launch's URL after this callback.
            self.isWaitingForLaunchURL = true
            return
        }

        NSApp.activate(ignoringOtherApps: true)

        #if !DEBUG && !APP_STORE
        if AppMover.moveIfNecessary() {
            return
        }
        #endif

        self.registerAutomationURLHandler()
        self.updateService.start()
        self.dependencies.captureController.start()

        if self.dependencies.permissionsOnboardingWindowController.needsOnboarding {
            self.dependencies.permissionsOnboardingWindowController.onCompletion = { [weak self] in
                guard let self else { return }
                self.dependencies.permissionsOnboardingWindowController.close()
                self.dependencies.captureController.start()
                self.showSettingsWindow(self)
            }
            self.dependencies.permissionsOnboardingWindowController.showWindow(self)
            return
        }

        self.checkForUpdatesAtLaunchIfNeeded()
        self.showSettingsAtLaunchIfNeeded()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard ProcessEnvironment.isRunningApp else { return }

        self.hasReceivedOpenURLs = true
        for url in urls {
            AutomationCommand(forwardedURL: url)?.apply(
                settings: self.dependencies.settings,
                captureController: self.dependencies.captureController
            )
        }
        if self.isWaitingForLaunchURL {
            self.isWaitingForLaunchURL = false
            self.finishAutomationLaunch()
        }
    }

    func applicationOpenUntitledFile(_ sender: NSApplication) -> Bool {
        self.requestedInteractiveLaunch = true
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard ProcessEnvironment.isRunningApp else {
            return
        }

        self.dependencies.captureController.stopCapturing()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        self.showSettingsWindow(self)
        return false
    }
}

// MARK: - Settings Presentation
private extension AppController {
    func finishAutomationLaunch() {
        guard self.dependencies.appSettings.allowsURLAutomation else {
            NSApp.terminate(nil)
            return
        }
        self.dependencies.captureController.start()
    }

    func registerAutomationURLHandler() {
        let helperURL = Bundle.main.bundleURL.appendingPathComponent(
            "Contents/Helpers/KeytyURLHandler.app",
            isDirectory: true
        )
        LSRegisterURL(helperURL as CFURL, true)
    }

    func updatePermissionStatus() {
        self.statusItemController.hasEventListeningPermission = self.dependencies.permissionsService.canCaptureInputEvents
    }

    func checkForUpdatesAtLaunchIfNeeded() {
        guard self.updateService.automaticallyChecksForUpdates else { return }
        self.updateService.checkForUpdatesInBackground()
    }

    func showSettingsAtLaunchIfNeeded() {
        guard self.dependencies.appSettings.visibleAtLaunch else { return }
        self.showSettingsWindow(self)
    }

    func showSettingsWindow(_ sender: Any?) {
        self.updateService.start()
        NSApp.activate(ignoringOtherApps: true)
        self.dependencies.settingsWindowController.window?.center()
        self.dependencies.settingsWindowController.showWindow(sender)
    }
}

// MARK: - Action
extension AppController {
    @objc
    func orderFrontKeytyAboutPanel(_ sender: Any?) {
        NSApp.activate(ignoringOtherApps: true)
        self.dependencies.aboutWindowController.window?.center()
        self.dependencies.aboutWindowController.showWindow(sender)
    }

    @objc
    func orderFrontKeytySettingsPanel(_ sender: Any?) {
        self.showSettingsWindow(sender)
    }

    @objc
    func toggleCapturing(_ sender: Any?) {
        self.dependencies.captureController.toggleCapturing()
    }

    @objc
    func toggleKeyboardVisualizer(_ sender: Any?) {
        self.dependencies.settings.keyboardVisualizerSettings.isEnabled.toggle()
    }

    @objc
    func togglePointerRingVisualizer(_ sender: Any?) {
        self.dependencies.settings.pointerRingSettings.isEnabled.toggle()
    }

    @objc
    func togglePointerRipplesVisualizer(_ sender: Any?) {
        self.dependencies.settings.pointerRipplesSettings.isEnabled.toggle()
    }

    @objc
    func togglePointerIconVisualizer(_ sender: Any?) {
        self.dependencies.settings.pointerIconSettings.isEnabled.toggle()
    }

    @objc
    func quitApplication(_ sender: Any?) {
        NSApp.terminate(sender)
    }
}
