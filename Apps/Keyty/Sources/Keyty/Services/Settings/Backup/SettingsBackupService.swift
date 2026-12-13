//
//  SettingsBackupService.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import Foundation

/// Exports portable preferences to a backup file and imports them back.
protocol SettingsBackupService {
    /// Writes the current portable preferences to a backup file.
    ///
    /// - parameter url: The destination file. An existing file is replaced atomically.
    func export(to url: URL) throws

    /// Reads and validates a backup file without changing any preferences.
    ///
    /// - parameter url: The backup file to read.
    /// - returns: A plan of the validated changes; call `apply()` on it to write them.
    /// - throws: `SettingsBackupError` when the file is too large, malformed, from an unsupported
    ///   format version, or contains a value that cannot be applied on this Mac.
    func planImport(contentsOf url: URL) throws -> SettingsImportPlan
}

/// The validated changes from a backup file, not yet written to live preferences.
struct SettingsImportPlan {
    struct Change {
        /// The backup key this change comes from.
        let key: String
        let apply: () -> Void
    }

    private let changes: [Change]

    init(changes: [Change]) {
        self.changes = changes
    }

    /// Backup keys this import changes, in application order.
    var keys: [String] { self.changes.map(\.key) }

    /// Writes every change to live preferences.
    func apply() {
        self.changes.forEach { $0.apply() }
    }
}

/// Why a settings backup could not be imported.
enum SettingsBackupError: LocalizedError {
    /// The backup exceeds the size limit, contains malformed data, or has no recognized settings.
    case invalid

    /// The backup declares a format version this build of Keyty cannot read.
    case unsupportedVersion

    /// The capture shortcut failed validation on this Mac. The associated message explains why.
    case shortcut(String)

    var errorDescription: String? {
        switch self {
        case .invalid: return L10n.Backup.invalid
        case .unsupportedVersion: return L10n.Backup.unsupportedVersion
        case .shortcut(let message): return message
        }
    }
}
