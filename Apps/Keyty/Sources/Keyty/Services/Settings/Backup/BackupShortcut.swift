//
//  BackupShortcut.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import AppKit
import ShortcutRecorder

/// The portable representation of the capture shortcut in a settings backup.
struct BackupShortcut: Codable {
    let code: UInt16
    let modifiers: UInt

    init(_ shortcut: Shortcut) {
        self.code = shortcut.keyCode.rawValue
        self.modifiers = shortcut.modifierFlags.rawValue
    }

    func shortcut() throws -> Shortcut {
        let allowed: NSEvent.ModifierFlags = [.shift, .control, .option, .command]
        guard
            self.code < 128, let code = KeyCode(rawValue: self.code),
            self.modifiers != 0, self.modifiers & ~allowed.rawValue == 0
        else { throw SettingsBackupError.invalid }

        return Shortcut(code: code, modifierFlags: .init(rawValue: self.modifiers),
                        characters: nil, charactersIgnoringModifiers: nil)
    }

    /// Reads and writes through `ShortcutManager`, so an import persists, re-registers, and
    /// updates the menu the same way recording a shortcut in Settings does.
    static func field(shortcutManager: ShortcutManager) -> BackupField {
        BackupField("captureShortcut", read: {
            Self(shortcutManager.toggleCapturingShortcut ?? ShortcutArchiver.defaultShortcut())
        }, prepare: { (value: Self) in
            let shortcut = try value.shortcut()
            if let message = shortcutManager.validationMessage(for: shortcut) {
                throw SettingsBackupError.shortcut(message)
            }
            return { shortcutManager.toggleCapturingShortcut = shortcut }
        })
    }
}
