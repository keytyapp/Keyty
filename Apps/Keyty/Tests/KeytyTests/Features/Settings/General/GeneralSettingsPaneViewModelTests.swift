//
//  GeneralSettingsPaneViewModelTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import Combine
import ShortcutRecorder
import XCTest
@testable import Keyty

@MainActor
final class GeneralSettingsPaneViewModelTests: XCTestCase {
    func testResetAllSettingsToDefaultsRefreshesVisibleAtLaunchAfterReset() {
        let store = InMemoryKeyValueStore()
        let appSettings = AppSettings(store: store)
        let shortcutSettings = ShortcutSettings(store: store)
        let shortcutManager = ShortcutManager(
            settings: shortcutSettings,
            globalShortcutMonitor: FakeGlobalShortcutMonitor(),
            shortcutValidator: FakeShortcutValidator(),
            menuItemPresenter: FakeShortcutMenuItemPresenter(),
            onToggleCapturingShortcut: {}
        )

        appSettings.registerDefaults()
        shortcutSettings.registerDefaults()
        appSettings.visibleAtLaunch = false

        let model = GeneralSettingsPaneViewModel(
            shortcutManager: shortcutManager,
            captureController: self.makeCaptureController(),
            appSettings: appSettings,
            settingsBackupService: JSONSettingsBackupService(settings: AppSettingsContainer(store: store), shortcutManager: shortcutManager),
            onResetAllSettingsToDefaults: {
                appSettings.resetToDefaults()
                shortcutSettings.resetToDefaults()
            }
        )

        model.resetAllSettingsToDefaults()

        XCTAssertTrue(model.visibleAtLaunch)
    }

    func testCapturingToggleUpdatesCaptureController() {
        let controller = self.makeCaptureController()
        let model = self.makeModel(captureController: controller)

        model.isCapturing = false

        XCTAssertFalse(controller.isCapturing)
    }

    func testCaptureControllerChangesUpdateCapturingToggle() async {
        let controller = self.makeCaptureController()
        let model = self.makeModel(captureController: controller)
        let expectation = self.expectation(description: "Capturing toggle updates")
        let cancellable = model.$isCapturing
            .dropFirst()
            .sink { isCapturing in
                guard !isCapturing else { return }
                expectation.fulfill()
            }

        controller.toggleCapturing()

        await self.fulfillment(of: [expectation], timeout: 1)
        XCTAssertFalse(model.isCapturing)
        withExtendedLifetime(cancellable) {}
    }

    func testImportAppliesConfirmedBackupAndRefreshesModel() throws {
        let url = try self.writeBackup(#"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false}}"#)
        defer { try? FileManager.default.removeItem(at: url) }
        let dialogs = FakeSettingsBackupDialogs(importURL: url, confirms: true)
        let store = InMemoryKeyValueStore()
        let model = self.makeModel(captureController: self.makeCaptureController(), store: store, backupDialogs: dialogs)

        model.importSettings()

        XCTAssertFalse(model.visibleAtLaunch)
        XCTAssertFalse(AppSettings(store: store).visibleAtLaunch)
        XCTAssertEqual(dialogs.confirmationCount, 1)
        XCTAssertTrue(dialogs.errors.isEmpty)
    }

    func testImportDoesNothingWhenUserCancelsConfirmation() throws {
        let url = try self.writeBackup(#"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false}}"#)
        defer { try? FileManager.default.removeItem(at: url) }
        let dialogs = FakeSettingsBackupDialogs(importURL: url, confirms: false)
        let store = InMemoryKeyValueStore()
        let model = self.makeModel(captureController: self.makeCaptureController(), store: store, backupDialogs: dialogs)

        model.importSettings()

        XCTAssertTrue(model.visibleAtLaunch)
        XCTAssertTrue(AppSettings(store: store).visibleAtLaunch)
    }

    func testInvalidImportShowsErrorWithoutAskingForConfirmation() throws {
        let url = try self.writeBackup("not json")
        defer { try? FileManager.default.removeItem(at: url) }
        let dialogs = FakeSettingsBackupDialogs(importURL: url, confirms: true)
        let model = self.makeModel(captureController: self.makeCaptureController(), backupDialogs: dialogs)

        model.importSettings()

        XCTAssertEqual(dialogs.confirmationCount, 0)
        XCTAssertEqual(dialogs.errors.count, 1)
    }

    func testExportWritesBackupToChosenDestination() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let dialogs = FakeSettingsBackupDialogs(exportURL: url)
        let model = self.makeModel(captureController: self.makeCaptureController(), backupDialogs: dialogs)

        model.exportSettings()

        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        XCTAssertEqual(document["formatVersion"] as? Int, 1)
        XCTAssertTrue(dialogs.errors.isEmpty)
    }

    private func writeBackup(_ json: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        try Data(json.utf8).write(to: url)
        return url
    }

    private func makeModel(
        captureController: CaptureController,
        store: InMemoryKeyValueStore = InMemoryKeyValueStore(),
        backupDialogs: any SettingsBackupDialogPresenting = FakeSettingsBackupDialogs()
    ) -> GeneralSettingsPaneViewModel {
        let settings = AppSettingsContainer(store: store)
        let shortcutManager = ShortcutManager(
            settings: settings.shortcutSettings,
            globalShortcutMonitor: FakeGlobalShortcutMonitor(),
            shortcutValidator: FakeShortcutValidator(),
            menuItemPresenter: FakeShortcutMenuItemPresenter(),
            onToggleCapturingShortcut: {}
        )
        return GeneralSettingsPaneViewModel(
            shortcutManager: shortcutManager,
            captureController: captureController,
            appSettings: settings.appSettings,
            settingsBackupService: JSONSettingsBackupService(settings: settings, shortcutManager: shortcutManager),
            backupDialogs: backupDialogs,
            onResetAllSettingsToDefaults: {}
        )
    }

    private func makeCaptureController() -> CaptureController {
        let store = InMemoryKeyValueStore()
        let keyboardSettings = KeyboardVisualizerSettings(store: store)
        keyboardSettings.registerDefaults()
        let controller = CaptureController(
            pointerVisualizersManager: PointerVisualizersManager(),
            keyboardVisualizer: KeyboardVisualizer(settings: keyboardSettings),
            permissionsService: GeneralSettingsTestPermissionsService()
        )
        controller.start()
        return controller
    }
}

private final class FakeSettingsBackupDialogs: SettingsBackupDialogPresenting {
    private let exportURL: URL?
    private let importURL: URL?
    private let confirms: Bool
    private(set) var confirmationCount = 0
    private(set) var errors: [Error] = []

    init(exportURL: URL? = nil, importURL: URL? = nil, confirms: Bool = false) {
        self.exportURL = exportURL
        self.importURL = importURL
        self.confirms = confirms
    }

    func chooseExportDestination() -> URL? { self.exportURL }
    func chooseImportFile() -> URL? { self.importURL }

    func confirmImport() -> Bool {
        self.confirmationCount += 1
        return self.confirms
    }

    func showError(_ error: Error) {
        self.errors.append(error)
    }
}

private final class FakeGlobalShortcutMonitor: GlobalShortcutMonitoring {
    func addAction(_ action: ShortcutAction, forKeyEvent keyEvent: KeyEventType) {}
    func removeAction(_ action: ShortcutAction) {}
}

private final class FakeShortcutValidator: ShortcutValidating {
    func validationMessage(for shortcut: Shortcut) -> String? { nil }
}

private final class FakeShortcutMenuItemPresenter: ShortcutMenuItemPresenting {
    func displayShortcut(_ shortcut: Shortcut?) {}
}

private final class GeneralSettingsTestPermissionsService: PermissionsService {
    func status(for permission: Permission) -> Permission.Status { .granted }
    func request(_ permission: Permission) {}
    func observeChanges(handler: @escaping () -> Void) -> PermissionObservationToken {
        PermissionObservationToken {}
    }
}
