//
//  CaptureControllerTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import XCTest
@testable import Keyty

@MainActor
final class CaptureControllerTests: XCTestCase {
    private var settings: AppSettingsContainer!
    private var keyboardVisualizer: KeyboardVisualizer!
    private var pointerVisualizersManager: PointerVisualizersManager!
    private var permissionsService: TestPermissionsService!
    private var eventTap: TestEventTap!
    private var controller: CaptureController!

    override func setUp() {
        super.setUp()
        self.settings = AppSettingsContainer(store: InMemoryKeyValueStore())
        self.keyboardVisualizer = KeyboardVisualizer(settings: self.settings.keyboardVisualizerSettings)
        self.pointerVisualizersManager = PointerVisualizersManager(
            pointerRingSettings: self.settings.pointerRingSettings,
            pointerRipplesSettings: self.settings.pointerRipplesSettings,
            pointerIconSettings: self.settings.pointerIconSettings
        )
        self.permissionsService = TestPermissionsService()
        self.eventTap = TestEventTap()
        self.controller = CaptureController(
            pointerVisualizersManager: self.pointerVisualizersManager,
            keyboardVisualizer: self.keyboardVisualizer,
            permissionsService: self.permissionsService,
            eventTap: self.eventTap
        )
    }

    override func tearDown() {
        self.controller = nil
        self.eventTap = nil
        self.permissionsService = nil
        self.pointerVisualizersManager = nil
        self.keyboardVisualizer = nil
        self.settings = nil
        super.tearDown()
    }

    // MARK: - Permission Gating

    func testStartInstallsTapWhenPermissionIsGranted() {
        self.permissionsService.currentStatus = .granted

        self.controller.start()

        XCTAssertEqual(self.eventTap.installCount, 1)
        XCTAssertTrue(self.controller.isCapturing)
    }

    func testStartInstallsTapWhenOnlyInputCapturePermissionIsGranted() {
        self.permissionsService.currentStatus = .notGranted
        self.permissionsService.statuses[.inputCapture] = .granted

        self.controller.start()

        XCTAssertEqual(self.eventTap.installCount, 1)
        XCTAssertTrue(self.controller.isCapturing)
    }

    func testStartDoesNotInstallTapWhenPermissionIsNotGranted() {
        self.permissionsService.currentStatus = .notGranted

        self.controller.start()

        XCTAssertEqual(self.eventTap.installCount, 0)
        XCTAssertFalse(self.controller.isCapturing)
    }

    func testStartDoesNotPromptForPermission() {
        self.permissionsService.currentStatus = .notGranted

        self.controller.start()

        XCTAssertEqual(self.permissionsService.requestedPermissions, [])
    }

    func testExplicitCaptureEnableRequestsInputCapturePermission() {
        self.permissionsService.currentStatus = .notGranted
        self.controller.stopCapturing()

        self.controller.toggleCapturing()

        XCTAssertEqual(self.permissionsService.requestedPermissions, [.inputCapture])
    }

    func testCapturingStartsOncePermissionIsGrantedLater() {
        self.permissionsService.currentStatus = .notGranted
        self.controller.start()
        XCTAssertFalse(self.controller.isCapturing)

        self.permissionsService.currentStatus = .granted
        self.permissionsService.notifyChange()

        XCTAssertEqual(self.eventTap.installCount, 1)
        XCTAssertTrue(self.controller.isCapturing)
    }

    func testCapturingStopsWhenTapCannotBeInstalled() {
        self.permissionsService.currentStatus = .granted
        self.eventTap.installError = .portCreationFailed

        self.controller.start()

        XCTAssertFalse(self.controller.isCapturing)
    }

    func testStopCapturingRemovesTap() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        self.controller.stopCapturing()

        XCTAssertEqual(self.eventTap.removeCount, 1)
        XCTAssertFalse(self.controller.isCapturing)
    }

    // MARK: - URL Automation

    func testAutomationCanBeDisabledAndResetReenablesIt() {
        XCTAssertTrue(self.settings.appSettings.allowsURLAutomation)
        self.settings.appSettings.allowsURLAutomation = false
        let reloadedSettings = AppSettingsContainer(store: self.settings.store)
        XCTAssertFalse(reloadedSettings.appSettings.allowsURLAutomation)

        self.controller.start()
        AutomationCommand.disableVisualizers.apply(settings: self.settings, captureController: self.controller)
        AutomationCommand.disableKeyboardVisualizer.apply(settings: self.settings, captureController: self.controller)
        XCTAssertTrue(self.controller.isCapturing)
        XCTAssertTrue(self.settings.keyboardVisualizerSettings.isEnabled)

        self.settings.resetAllSettingsToDefaults()

        XCTAssertTrue(self.settings.appSettings.allowsURLAutomation)
        AutomationCommand.disableVisualizers.apply(settings: self.settings, captureController: self.controller)
        XCTAssertFalse(self.controller.isCapturing)
    }

    func testOnlySupportedURLsMatchAutomationCommands() throws {
        let validURLs: [String: AutomationCommand] = [
            "keyty://visualizers/on": .enableVisualizers,
            "keyty://visualizers/off": .disableVisualizers,
            "keyty://keyboard-visualizer/on": .enableKeyboardVisualizer,
            "keyty://keyboard-visualizer/off": .disableKeyboardVisualizer,
            "keyty://mouse-visualizer/ring/on": .enablePointerRing,
            "keyty://mouse-visualizer/ring/off": .disablePointerRing,
            "keyty://mouse-visualizer/icon/on": .enablePointerIcon,
            "keyty://mouse-visualizer/icon/off": .disablePointerIcon,
            "keyty://mouse-visualizer/ripples/on": .enablePointerRipples,
            "keyty://mouse-visualizer/ripples/off": .disablePointerRipples,
        ]
        for (link, command) in validURLs {
            let url = try XCTUnwrap(URL(string: link))
            XCTAssertEqual(AutomationCommand(publicURL: url), command)
            let forwardedURL = try XCTUnwrap(command.forwardedURL)
            XCTAssertEqual(AutomationCommand(forwardedURL: forwardedURL), command)
            XCTAssertNil(AutomationCommand(publicURL: forwardedURL))
        }

        for link in [
            "https://visualizers/on", "keyty:/visualizers/on", "keyty://visualizers",
            "keyty://visualizers/toggle", "keyty://mouse-visualizer/off",
            "keyty://mouse-visualizer/unknown/on", "keyty://mouse-visualizer/ring/toggle",
            "keyty://visualizers/on/", "keyty://visualizers/on?value=off", "keyty://visualizers/on#off",
            "keyty://user@visualizers/on", "keyty://visualizers:123/on", "keyty://visualizers/%6Fn",
        ] {
            let url = try XCTUnwrap(URL(string: link))
            XCTAssertNil(AutomationCommand(publicURL: url), link)
        }
    }

    func testGlobalAutomationIsIdempotentAndPreservesOverlayPreferences() {
        self.settings.keyboardVisualizerSettings.isEnabled = false
        self.settings.pointerRingSettings.isEnabled = true
        self.settings.pointerRipplesSettings.isEnabled = false
        self.settings.pointerIconSettings.isEnabled = true
        self.controller.start()

        for _ in 0..<2 {
            AutomationCommand.disableVisualizers.apply(settings: self.settings, captureController: self.controller)
        }
        XCTAssertFalse(self.controller.isCapturing)
        XCTAssertEqual(self.eventTap.removeCount, 1)

        for _ in 0..<2 {
            AutomationCommand.enableVisualizers.apply(settings: self.settings, captureController: self.controller)
        }
        XCTAssertTrue(self.controller.isCapturing)
        XCTAssertEqual(self.eventTap.installCount, 2)
        XCTAssertFalse(self.settings.keyboardVisualizerSettings.isEnabled)
        XCTAssertTrue(self.settings.pointerRingSettings.isEnabled)
        XCTAssertFalse(self.settings.pointerRipplesSettings.isEnabled)
        XCTAssertTrue(self.settings.pointerIconSettings.isEnabled)
    }

    func testColdLaunchAutomationCanKeepCaptureOff() {
        AutomationCommand.disableVisualizers.apply(settings: self.settings, captureController: self.controller)
        self.controller.start()

        XCTAssertFalse(self.controller.isCapturing)
        XCTAssertEqual(self.eventTap.installCount, 0)
    }

    func testGlobalAutomationWaitsSilentlyForPermission() {
        self.permissionsService.currentStatus = .notGranted
        self.controller.stopCapturing()

        AutomationCommand.enableVisualizers.apply(settings: self.settings, captureController: self.controller)

        XCTAssertFalse(self.controller.isCapturing)
        XCTAssertEqual(self.eventTap.installCount, 0)
        XCTAssertEqual(self.permissionsService.requestedPermissions, [])

        self.permissionsService.currentStatus = .granted
        self.permissionsService.notifyChange()
        XCTAssertTrue(self.controller.isCapturing)
    }

    func testKeyboardAutomationPreservesGlobalSwitchAndMousePreferences() {
        self.settings.pointerRingSettings.isEnabled = true
        self.settings.pointerRipplesSettings.isEnabled = false
        self.settings.pointerIconSettings.isEnabled = true
        self.controller.stopCapturing()

        let model = KeyboardSettingsPaneViewModel(settings: self.settings.keyboardVisualizerSettings)
        AutomationCommand.disableKeyboardVisualizer.apply(settings: self.settings, captureController: self.controller)
        XCTAssertFalse(model.isEnabled)
        AutomationCommand.enableKeyboardVisualizer.apply(settings: self.settings, captureController: self.controller)
        XCTAssertTrue(model.isEnabled)
        XCTAssertTrue(self.settings.keyboardVisualizerSettings.isEnabled)
        XCTAssertFalse(self.controller.isCapturing)
        XCTAssertFalse(self.keyboardVisualizer.isPresentationActive)
        XCTAssertEqual(self.eventTap.installCount, 0)
        XCTAssertTrue(self.settings.pointerRingSettings.isEnabled)
        XCTAssertFalse(self.settings.pointerRipplesSettings.isEnabled)
        XCTAssertTrue(self.settings.pointerIconSettings.isEnabled)
    }

    func testMouseAutomationSetsOnlyTheSelectedOverlayPreference() {
        let commands: [(on: AutomationCommand, off: AutomationCommand, preferences: [Bool])] = [
            (.enablePointerRing, .disablePointerRing, [true, false, false]),
            (.enablePointerIcon, .disablePointerIcon, [false, true, false]),
            (.enablePointerRipples, .disablePointerRipples, [false, false, true]),
        ]
        let mousePreferences = {
            [
                self.settings.pointerRingSettings.isEnabled,
                self.settings.pointerIconSettings.isEnabled,
                self.settings.pointerRipplesSettings.isEnabled,
            ]
        }
        let allDisabled = [false, false, false]
        self.controller.stopCapturing()

        self.settings.appSettings.allowsURLAutomation = false
        for command in commands {
            command.on.apply(settings: self.settings, captureController: self.controller)
        }
        XCTAssertEqual(mousePreferences(), allDisabled)

        self.settings.appSettings.allowsURLAutomation = true
        for command in commands {
            command.on.apply(settings: self.settings, captureController: self.controller)
            command.on.apply(settings: self.settings, captureController: self.controller)
            XCTAssertEqual(mousePreferences(), command.preferences)

            command.off.apply(settings: self.settings, captureController: self.controller)
            XCTAssertEqual(mousePreferences(), allDisabled)
        }

        for command in commands {
            command.on.apply(settings: self.settings, captureController: self.controller)
        }
        for command in commands {
            command.off.apply(settings: self.settings, captureController: self.controller)
            command.off.apply(settings: self.settings, captureController: self.controller)
            XCTAssertEqual(mousePreferences(), command.preferences.map { !$0 })
            command.on.apply(settings: self.settings, captureController: self.controller)
        }

        XCTAssertTrue(self.settings.keyboardVisualizerSettings.isEnabled)
        XCTAssertFalse(self.controller.isCapturing)
        XCTAssertFalse(self.pointerVisualizersManager.isPresentationActive)
        XCTAssertEqual(self.eventTap.installCount, 0)
    }

    // MARK: - Tap Recovery

    func testTapIsNotReinstalledBelowTheDisableThreshold() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()

        XCTAssertEqual(self.eventTap.installCount, 1)
        XCTAssertTrue(self.controller.isCapturing)
    }

    func testTapIsReenabledBelowTheDisableThreshold() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()

        XCTAssertEqual(self.eventTap.reenableCount, 2)
        XCTAssertFalse(self.eventTap.isDisabled)
    }

    func testTapIsReinstalledRatherThanReenabledAtTheDisableThreshold() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()

        XCTAssertEqual(self.eventTap.reenableCount, 2)
        XCTAssertEqual(self.eventTap.installCount, 2)
    }

    func testTapIsReinstalledAfterRepeatedDisables() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()

        XCTAssertEqual(self.eventTap.installCount, 2)
        XCTAssertTrue(self.controller.isCapturing)
    }

    func testDisableCountResetsAfterAReinstall() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        for _ in 0..<3 { self.eventTap.simulateDisable() }
        XCTAssertEqual(self.eventTap.installCount, 2)

        // A fresh run of disables must be needed before the next reinstall.
        self.eventTap.simulateDisable()
        self.eventTap.simulateDisable()
        XCTAssertEqual(self.eventTap.installCount, 2)

        self.eventTap.simulateDisable()
        XCTAssertEqual(self.eventTap.installCount, 3)
    }

    func testCapturingStopsWhenTapReportsFailure() {
        self.permissionsService.currentStatus = .granted
        self.controller.start()

        self.eventTap.simulateFailure()

        XCTAssertFalse(self.controller.isCapturing)
    }
}

// MARK: - Test Doubles

private final class TestEventTap: EventTapping {
    var onEvent: ((EventTap.Event) -> Void)?
    var onStateChanged: ((EventTap.State) -> Void)?
    var installError: EventTap.Error?

    private(set) var isInstalled = false
    private(set) var isDisabled = false
    private(set) var installCount = 0
    private(set) var removeCount = 0
    private(set) var reenableCount = 0

    func install() throws(EventTap.Error) {
        if let installError = self.installError { throw installError }
        guard !self.isInstalled else { return }
        self.isInstalled = true
        self.isDisabled = false
        self.installCount += 1
        self.onStateChanged?(.installed)
    }

    func remove() {
        guard self.isInstalled else { return }
        self.isInstalled = false
        self.isDisabled = false
        self.removeCount += 1
        self.onStateChanged?(.idle)
    }

    func reenable() {
        guard self.isInstalled, self.isDisabled else { return }
        self.isDisabled = false
        self.reenableCount += 1
        self.onStateChanged?(.installed)
    }

    /// The system turns the tap off; it stays off until the owner acts.
    func simulateDisable(_ reason: EventTap.DisableReason = .timeout) {
        guard self.isInstalled else { return }
        self.isDisabled = true
        self.onStateChanged?(.disabled(reason))
    }

    func simulateFailure() {
        self.isInstalled = false
        self.isDisabled = false
        self.onStateChanged?(.failed(.portCreationFailed))
    }
}

private final class TestPermissionsService: PermissionsService {
    var currentStatus: Permission.Status = .granted
    var statuses: [Permission: Permission.Status] = [:]
    private(set) var requestedPermissions: [Permission] = []
    private var observers: [UUID: () -> Void] = [:]

    func status(for permission: Permission) -> Permission.Status {
        self.statuses[permission] ?? self.currentStatus
    }

    func request(_ permission: Permission) {
        self.requestedPermissions.append(permission)
    }

    func observeChanges(handler: @escaping () -> Void) -> PermissionObservationToken {
        let id = UUID()
        self.observers[id] = handler
        return PermissionObservationToken { [weak self] in
            self?.observers.removeValue(forKey: id)
        }
    }

    func notifyChange() {
        self.observers.values.forEach { $0() }
    }
}
