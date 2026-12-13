//
//  JSONSettingsBackupServiceTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import ShortcutRecorder
import XCTest
@testable import Keyty

final class JSONSettingsBackupServiceTests: XCTestCase {
    func testRoundTripBetweenStores() throws {
        let source = Fixture()
        source.settings.appSettings.visibleAtLaunch = false
        source.settings.keyboardVisualizerSettings.applyCustomPlacement(screenID: 8, normalizedX: 0.25, normalizedY: 0.75)
        source.settings.keyboardVisualizerSettings.stackAxis = .horizontal
        source.settings.keyboardVisualizerSettings.scale = 1.5
        source.settings.pointerRingSettings.isEnabled = true
        source.settings.pointerIconSettings.sizeIndex = 5
        source.settings.pointerRipplesSettings.color = .red
        let shortcut = Shortcut(code: .ansiB, modifierFlags: [.control, .shift], characters: nil, charactersIgnoringModifiers: nil)
        source.shortcutManager.toggleCapturingShortcut = shortcut

        let destination = Fixture()
        destination.settings.keyboardVisualizerSettings.screenID = 42
        destination.store.set("local", forKey: "unrelated")
        let original = try source.backup.exportData()
        let plan = try destination.backup.planImport(original)
        XCTAssertTrue(destination.settings.appSettings.visibleAtLaunch)
        plan.apply()

        XCTAssertEqual(try destination.backup.exportData(), original)
        XCTAssertEqual(destination.settings.keyboardVisualizerSettings.screenID, 42)
        XCTAssertEqual(destination.store.string(forKey: "unrelated"), "local")
        XCTAssertEqual(destination.settings.keyboardVisualizerSettings.coordinateSpace, .fullDisplay)
        XCTAssertEqual(destination.settings.keyboardVisualizerSettings.customPositionNormalizedX, 0.25)
        XCTAssertEqual(destination.settings.shortcutSettings.capturingHotKeyData.flatMap(ShortcutArchiver.shortcut(from:)), shortcut)
        XCTAssertTrue(destination.settings.pointerRingSettings.isEnabled)
        XCTAssertEqual(destination.settings.pointerIconSettings.sizeIndex, 5)
    }

    func testShortcutImportRegistersThroughShortcutManager() throws {
        let fixture = Fixture()
        let data = Data(#"{"formatVersion":1,"settings":{"captureShortcut":{"code":11,"modifiers":262144}}}"#.utf8)
        try fixture.backup.planImport(data).apply()

        let expected = Shortcut(code: .ansiB, modifierFlags: [.control], characters: nil, charactersIgnoringModifiers: nil)
        XCTAssertEqual(fixture.shortcutManager.toggleCapturingShortcut, expected)
        XCTAssertEqual(fixture.globalShortcutMonitor.addedActions.last?.shortcut, expected)
        XCTAssertEqual(fixture.menuItemPresenter.displayedShortcuts.last, expected)
    }

    func testEveryStoredSettingIsBackedUpOrDeliberatelyExcluded() throws {
        let source = Fixture()
        // Setters that skip unchanged values only write when the imported value differs from the default.
        source.settings.keyboardVisualizerSettings.isEnabled = false
        let destination = Fixture()
        try destination.backup.planImport(source.backup.exportData()).apply()

        let excluded: Set<String> = [
            // Display IDs are specific to one Mac.
            KeyboardVisualizerSettingsKeys.screenID,
        ]
        let missing = destination.store.registeredKeys
            .subtracting(destination.store.storedKeys)
            .subtracting(excluded)
        XCTAssertEqual(missing, [], "Add these settings to JSONSettingsBackupService or list them as excluded")
    }

    func testImportPlanListsOnlyKeysInFile() throws {
        let fixture = Fixture()
        let data = Data(#"{"formatVersion":1,"settings":{"ring.size":24,"app.visibleAtLaunch":false,"unknown":1}}"#.utf8)
        XCTAssertEqual(try fixture.backup.planImport(data).keys, ["app.visibleAtLaunch", "ring.size"])
    }

    func testPartialImportIgnoresUnknownKeysAndPublishesLiveChange() throws {
        let fixture = Fixture()
        fixture.settings.appSettings.visibleAtLaunch = false
        var opacities: [CGFloat] = []
        let subscription = fixture.settings.keyboardVisualizerSettings.opacityChanges.sink { opacities.append($0) }
        defer { subscription.cancel() }

        let data = Data(#"{"formatVersion":1,"settings":{"keyboard.opacity":0.5,"unknown":true}}"#.utf8)
        try fixture.backup.planImport(data).apply()

        XCTAssertFalse(fixture.settings.appSettings.visibleAtLaunch)
        XCTAssertEqual(opacities, [0.5])
        XCTAssertNil(fixture.store.object(forKey: "unknown"))
    }

    func testVersionOneFieldRepresentations() throws {
        let fixture = Fixture()
        let json = ##"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"keyboard.axis":1,"ring.size":24,"icon.tintColor":"#33669980"}}"##
        try fixture.backup.planImport(Data(json.utf8)).apply()

        XCTAssertFalse(fixture.settings.appSettings.visibleAtLaunch)
        XCTAssertEqual(fixture.settings.keyboardVisualizerSettings.stackAxis, .horizontal)
        XCTAssertEqual(fixture.settings.pointerRingSettings.size, 24)
        XCTAssertEqual(fixture.settings.pointerIconSettings.tintColor.hexString, "#33669980")

        let document = try XCTUnwrap(JSONSerialization.jsonObject(with: fixture.backup.exportData()) as? [String: Any])
        let fields = try XCTUnwrap(document["settings"] as? [String: Any])
        XCTAssertEqual(document["formatVersion"] as? Int, 1)
        XCTAssertEqual(fields["app.visibleAtLaunch"] as? Bool, false)
        XCTAssertEqual(fields["keyboard.axis"] as? Int, 1)
        XCTAssertEqual(fields["ring.size"] as? Double, 24)
        XCTAssertEqual(fields["icon.tintColor"] as? String, "#33669980")
    }

    func testUnsupportedVersionTakesPrecedenceOverUnknownPayload() {
        let fixture = Fixture()
        let data = Data(#"{"formatVersion":2,"settings":[]}"#.utf8)
        XCTAssertThrowsError(try fixture.backup.planImport(data)) { error in
            guard case SettingsBackupError.unsupportedVersion = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testShortcutConflictPreservesValidationMessage() {
        let fixture = Fixture(validationMessage: "Already assigned")
        let data = Data(#"{"formatVersion":1,"settings":{"captureShortcut":{"code":11,"modifiers":262144}}}"#.utf8)
        XCTAssertThrowsError(try fixture.backup.planImport(data)) { error in
            guard case SettingsBackupError.shortcut(let message) = error else {
                return XCTFail("Unexpected error: \(error)")
            }
            XCTAssertEqual(message, "Already assigned")
        }
    }

    func testInvalidFilesCannotPartiallyApply() throws {
        let fixture = Fixture(validationMessage: "Shortcut unavailable")
        let documents = [
            "invalid JSON",
            #"{"formatVersion":2,"settings":{"app.visibleAtLaunch":false}}"#,
            #"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"keyboard.opacity":2}}"#,
            #"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"keyboard.axis":17}}"#,
            ##"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"ring.color":"#01XXXX"}}"##,
            #"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"icon.size":true}}"#,
            #"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"keyboard.isEnabled":null}}"#,
            #"{"formatVersion":1,"settings":{"app.visibleAtLaunch":false,"captureShortcut":{"code":11,"modifiers":262144}}}"#,
            #"{"formatVersion":1,"settings":{"keyboard.screenID":42}}"#
        ]
        for json in documents {
            XCTAssertThrowsError(try fixture.backup.planImport(Data(json.utf8)), json)
            XCTAssertTrue(fixture.settings.appSettings.visibleAtLaunch)
        }
    }

    func testFileImportRejectsOversizedFiles() throws {
        let fixture = Fixture()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data(repeating: 0x20, count: JSONSettingsBackupService.maxFileSize + 1).write(to: url)

        XCTAssertThrowsError(try fixture.backup.planImport(contentsOf: url)) { error in
            guard case SettingsBackupError.invalid = error else {
                return XCTFail("Unexpected error: \(error)")
            }
        }
    }

    func testFileExportAndImportRoundTrip() throws {
        let source = Fixture()
        source.settings.pointerRingSettings.size = 24
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        try source.backup.export(to: url)

        let destination = Fixture()
        try destination.backup.planImport(contentsOf: url).apply()
        XCTAssertEqual(destination.settings.pointerRingSettings.size, 24)
    }
}

private final class Fixture {
    let store = InMemoryKeyValueStore()
    let settings: AppSettingsContainer
    let globalShortcutMonitor = RecordingGlobalShortcutMonitor()
    let menuItemPresenter = RecordingShortcutMenuItemPresenter()
    let shortcutManager: ShortcutManager
    let backup: JSONSettingsBackupService

    init(validationMessage: String? = nil) {
        self.settings = AppSettingsContainer(store: self.store)
        self.shortcutManager = ShortcutManager(
            settings: self.settings.shortcutSettings,
            globalShortcutMonitor: self.globalShortcutMonitor,
            shortcutValidator: StubShortcutValidator(message: validationMessage),
            menuItemPresenter: self.menuItemPresenter,
            onToggleCapturingShortcut: {}
        )
        self.backup = JSONSettingsBackupService(settings: self.settings, shortcutManager: self.shortcutManager)
    }
}

private final class RecordingGlobalShortcutMonitor: GlobalShortcutMonitoring {
    private(set) var addedActions: [ShortcutAction] = []

    func addAction(_ action: ShortcutAction, forKeyEvent keyEvent: KeyEventType) {
        self.addedActions.append(action)
    }

    func removeAction(_ action: ShortcutAction) {}
}

private final class StubShortcutValidator: ShortcutValidating {
    let message: String?

    init(message: String?) {
        self.message = message
    }

    func validationMessage(for shortcut: Shortcut) -> String? { self.message }
}

private final class RecordingShortcutMenuItemPresenter: ShortcutMenuItemPresenting {
    private(set) var displayedShortcuts: [Shortcut?] = []

    func displayShortcut(_ shortcut: Shortcut?) {
        self.displayedShortcuts.append(shortcut)
    }
}
