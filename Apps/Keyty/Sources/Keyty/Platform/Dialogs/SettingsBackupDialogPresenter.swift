//
//  SettingsBackupDialogPresenter.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import AppKit
import UniformTypeIdentifiers

/// The file pickers and alerts used to export and import a settings backup.
protocol SettingsBackupDialogPresenting {
    /// Asks the user where to save an exported settings backup.
    /// 
    /// - returns: The chosen file URL, or `nil` if the user cancels.
    func chooseExportDestination() -> URL?

    /// Asks the user to pick a settings backup file to import.
    ///
    /// - returns: The chosen file URL, or `nil` if the user cancels.
    func chooseImportFile() -> URL?

    /// Asks the user to confirm replacing their current preferences with the ones in the backup.
    ///
    /// - returns: `true` to apply the import, `false` if the user cancels.
    func confirmImport() -> Bool

    /// Tells the user that exporting or importing a settings backup failed.
    ///
    /// - parameter error: The failure; its localized description is shown to the user.
    func showError(_ error: Error)
}

struct SystemSettingsBackupDialogPresenter: SettingsBackupDialogPresenting {
    private static let suggestedFileName = "Keyty.json"

    func chooseExportDestination() -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = Self.suggestedFileName
        return panel.runModal() == .OK ? panel.url : nil
    }

    func chooseImportFile() -> URL? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        return panel.runModal() == .OK ? panel.url : nil
    }

    func confirmImport() -> Bool {
        let alert = NSAlert()
        alert.messageText = L10n.Backup.confirmTitle
        alert.informativeText = L10n.Backup.confirmMessage
        alert.addButton(withTitle: L10n.Backup.apply)
        alert.addButton(withTitle: L10n.General.resetAllSettingsCancelButton)
        return alert.runModal() == .alertFirstButtonReturn
    }

    func showError(_ error: Error) {
        NSAlert(error: error).runModal()
    }
}
