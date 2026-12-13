//
//  GeneralSettingsPane.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import SwiftUI

struct GeneralSettingsPane: View {
    @StateObject private var model: GeneralSettingsPaneViewModel
    @State private var isShowingResetConfirmation = false

    init(
        shortcutManager: ShortcutManager,
        captureController: CaptureController,
        appSettings: any AppSettingsProtocol,
        settingsBackupService: any SettingsBackupService,
        onResetAllSettingsToDefaults: @escaping @MainActor () -> Void
    ) {
        _model = StateObject(wrappedValue: GeneralSettingsPaneViewModel(
            shortcutManager: shortcutManager,
            captureController: captureController,
            appSettings: appSettings,
            settingsBackupService: settingsBackupService,
            onResetAllSettingsToDefaults: onResetAllSettingsToDefaults
        ))
    }

    var body: some View {
        SettingsStack {
            SettingsSectionView(title: L10n.General.appearanceSectionTitle) {
                SettingsControlRow(
                    title: L10n.General.captureInput,
                    subtitle: L10n.General.captureInputSubtitle
                ) {
                    Toggle("", isOn: $model.isCapturing)
                        .labelsHidden()
                        .accessibilityLabel(L10n.General.captureInput)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }

                Divider()

                SettingsControlRow(
                    title: L10n.General.showSettingsAtLaunch,
                    subtitle: L10n.General.showSettingsAtLaunchSubtitle
                ) {
                    Toggle("", isOn: $model.visibleAtLaunch)
                        .labelsHidden()
                        .accessibilityLabel(L10n.General.showSettingsAtLaunch)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            SettingsSectionView(title: L10n.General.shortcutSectionTitle) {
                SettingsControlRow(
                    title: L10n.General.toggleCapturingLabel,
                    subtitle: L10n.General.toggleCapturingSubtitle
                ) {
                    VStack(alignment: .trailing, spacing: Spacing.xxs) {
                        ShortcutRecorderView(shortcutManager: model.shortcutManager)
                            .frame(Size.Settings.recorder)

                        if let validationMessage = model.shortcutValidationMessage {
                            Text(validationMessage)
                                .font(Typography.Settings.rowSubtitle)
                                .foregroundColor(Color.Theme.State.danger)
                                .multilineTextAlignment(.trailing)
                                .frame(width: Size.Control.settingsPickerWidth, alignment: .trailing)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            SettingsSectionView(title: L10n.General.automationSectionTitle) {
                SettingsControlRow(
                    title: L10n.General.allowUrlAutomation,
                    subtitle: L10n.General.allowUrlAutomationSubtitle
                ) {
                    Toggle("", isOn: $model.allowsURLAutomation)
                        .labelsHidden()
                        .accessibilityLabel(L10n.General.allowUrlAutomation)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            SettingsSectionView(title: L10n.General.backupAndResetSectionTitle) {
                SettingsBackupRow(
                    onImport: { self.model.importSettings() },
                    onExport: { self.model.exportSettings() }
                )

                Divider()

                SettingsControlRow(
                    title: L10n.General.resetAllSettingsTitle,
                    subtitle: L10n.General.resetAllSettingsSubtitle
                ) {
                    Button(L10n.General.resetAllSettingsButton) {
                        self.isShowingResetConfirmation = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
                }
            }
        }
        .alert(isPresented: self.$isShowingResetConfirmation) {
            Alert(
                title: Text(L10n.General.resetAllSettingsConfirmationTitle),
                message: Text(L10n.General.resetAllSettingsConfirmationMessage),
                primaryButton: .destructive(Text(L10n.General.resetAllSettingsConfirmationButton)) {
                    self.model.resetAllSettingsToDefaults()
                },
                secondaryButton: .cancel(Text(L10n.General.resetAllSettingsCancelButton))
            )
        }
    }
}
