//
//  BackupShortcutTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import ShortcutRecorder
import XCTest
@testable import Keyty

final class BackupShortcutTests: XCTestCase {
    func testReadsAndWritesVersionOneShortcut() throws {
        let data = Data(#"{"code":11,"modifiers":262144}"#.utf8)
        let decoded = try JSONDecoder().decode(BackupShortcut.self, from: data)
        let shortcut = try decoded.shortcut()
        XCTAssertEqual(shortcut.keyCode, .ansiB)
        XCTAssertEqual(shortcut.modifierFlags, [.control])

        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        XCTAssertEqual(try encoder.encode(BackupShortcut(shortcut)), data)
    }

    func testRejectsUnsupportedCodesAndModifiers() throws {
        for json in [
            #"{"code":128,"modifiers":262144}"#,
            #"{"code":11,"modifiers":0}"#,
            #"{"code":11,"modifiers":262145}"#
        ] {
            let value = try JSONDecoder().decode(BackupShortcut.self, from: Data(json.utf8))
            XCTAssertThrowsError(try value.shortcut()) { error in
                guard case SettingsBackupError.invalid = error else {
                    return XCTFail("Unexpected error for \(json): \(error)")
                }
            }
        }
    }
}
