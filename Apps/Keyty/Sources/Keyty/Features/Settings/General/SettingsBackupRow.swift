//
//  SettingsBackupRow.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import SwiftUI

struct SettingsBackupRow: View {
    let onImport: () -> Void
    let onExport: () -> Void

    var body: some View {
        SettingsControlRow(title: L10n.Backup.title, subtitle: L10n.Backup.subtitle) {
            HStack {
                Button(L10n.Backup.importButton, action: self.onImport)
                Button(L10n.Backup.exportButton, action: self.onExport)
            }
        }
    }
}
