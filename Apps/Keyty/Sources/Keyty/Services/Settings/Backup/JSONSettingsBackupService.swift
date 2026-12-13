//
//  JSONSettingsBackupService.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import Foundation

/// Stores portable preferences as a versioned JSON document.
///
/// Version 1 contains only portable preferences. Each field reads and writes through its settings model,
/// so imported values publish the same live changes as edits made in Settings.
struct JSONSettingsBackupService: SettingsBackupService {
    /// Largest backup file `planImport(contentsOf:)` will read.
    static let maxFileSize = 1024 * 1024

    private let fields: [BackupField]

    init(settings: AppSettingsContainer, shortcutManager: ShortcutManager) {
        let app = settings.appSettings
        let keyboard = settings.keyboardVisualizerSettings
        let ring = settings.pointerRingSettings
        let ripples = settings.pointerRipplesSettings
        let icon = settings.pointerIconSettings

        self.fields = [
            .init("app.visibleAtLaunch", app, \.visibleAtLaunch),
            .init("app.allowsURLAutomation", app, \.allowsURLAutomation),
            .init("keyboard.isEnabled", keyboard, \.isEnabled),
            .enumeration("keyboard.axis", keyboard, \.stackAxis),
            .init("keyboard.maxCount", keyboard, \.maxCount, valid: (1...12).contains),
            .init("keyboard.isReversed", keyboard, \.isReversed),
            .init("keyboard.fadeDelay", keyboard, \.fadeDelay, valid: (0.2...5).contains),
            .init("keyboard.fadeDuration", keyboard, \.fadeDuration, valid: (0...1).contains),
            .enumeration("keyboard.style", keyboard, \.style),
            .enumeration("keyboard.theme", keyboard, \.theme),
            .enumeration("keyboard.legendColorMode", keyboard, \.legendColorMode),
            .color("keyboard.customLegendColor", keyboard, \.customLegendColor),
            .init("keyboard.usesCustomThemePalette", keyboard, \.usesCustomThemePalette),
            .enumeration("keyboard.modifierTheme", keyboard, \.modifierTheme),
            .enumeration("keyboard.specialTheme", keyboard, \.specialTheme),
            .enumeration("keyboard.mediaTheme", keyboard, \.mediaTheme),
            .enumeration("keyboard.mouseTheme", keyboard, \.mouseTheme),
            .enumeration("keyboard.groupBackgroundTheme", keyboard, \.groupBackgroundTheme),
            .enumeration("keyboard.anchor", keyboard, \.anchor),
            .enumeration("keyboard.placementMode", keyboard, \.placementMode),
            .enumeration("keyboard.coordinateSpace", keyboard, \.coordinateSpace),
            .init("keyboard.customX", keyboard, \.customPositionNormalizedX, valid: (0...1).contains),
            .init("keyboard.customY", keyboard, \.customPositionNormalizedY, valid: (0...1).contains),
            .enumeration("keyboard.horizontalAlignment", keyboard, \.customHorizontalAlignment),
            .enumeration("keyboard.verticalAlignment", keyboard, \.customVerticalAlignment),
            .init("keyboard.scale", keyboard, \.scale, valid: (0.5...2).contains),
            .init("keyboard.opacity", keyboard, \.opacity, valid: (KeyboardVisualizerSettings.minOpacity...KeyboardVisualizerSettings.maxOpacity).contains),
            .init("keyboard.windowPadding", keyboard, \.windowPadding, valid: (KeyboardVisualizerSettings.minWindowPadding...KeyboardVisualizerSettings.maxWindowPadding).contains),
            .init("keyboard.onlyShowModifiedKeystrokes", keyboard, \.onlyShowModifiedKeystrokes),
            .init("keyboard.collapseRepeatedGroups", keyboard, \.collapseRepeatedGroups),
            .init("keyboard.showSpecialKeys", keyboard, \.showSpecialKeys),
            .init("keyboard.showMediaKeyButtons", keyboard, \.showMediaKeyButtons),
            .init("keyboard.showMouseEvents", keyboard, \.showMouseEvents),
            .init("ring.isEnabled", ring, \.isEnabled),
            .init("ring.alwaysVisible", ring, \.alwaysVisible),
            .color("ring.color", ring, \.color),
            .init("ring.size", ring, \.size, valid: PointerRingSettingsKeys.sizeRange.contains),
            .init("ring.thickness", ring, \.thickness, valid: PointerRingSettingsKeys.thicknessRange.contains),
            .enumeration("ring.shape", ring, \.shape),
            .init("ring.displayDuration", ring, \.displayDuration, valid: PointerRingSettingsKeys.displayDurationRange.contains),
            .init("ring.fadeDuration", ring, \.fadeDuration, valid: PointerRingSettingsKeys.fadeDurationRange.contains),
            .init("ripples.isEnabled", ripples, \.isEnabled),
            .color("ripples.color", ripples, \.color),
            .init("ripples.size", ripples, \.size, valid: PointerRipplesSettingsKeys.sizeRange.contains),
            .init("ripples.thickness", ripples, \.thickness, valid: PointerRipplesSettingsKeys.thicknessRange.contains),
            .enumeration("ripples.shape", ripples, \.shape),
            .init("ripples.duration", ripples, \.duration, valid: PointerRipplesSettingsKeys.durationRange.contains),
            .init("icon.isEnabled", icon, \.isEnabled),
            .init("icon.alwaysVisible", icon, \.alwaysVisible),
            .enumeration("icon.anchor", icon, \.anchor),
            .init("icon.offset", icon, \.offset, valid: (0...80).contains),
            .color("icon.backgroundColor", icon, \.backgroundColor),
            .color("icon.tintColor", icon, \.tintColor),
            .init("icon.size", icon, \.sizeIndex, valid: PointerIconSettingsKeys.iconSizes.indices.contains),
            .init("icon.clickDuration", icon, \.clickDisplayDuration, valid: PointerIconSettingsKeys.clickDisplayDurationRange.contains),
            .init("icon.scrollDuration", icon, \.scrollDisplayDuration, valid: PointerIconSettingsKeys.scrollDisplayDurationRange.contains),
            BackupShortcut.field(shortcutManager: shortcutManager)
        ]
    }

    func exportData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Output(fields: self.fields))
    }

    func export(to url: URL) throws {
        try self.exportData().write(to: url, options: .atomic)
    }

    /// Reads at most `maxFileSize` bytes from `url` and prepares them for import.
    func planImport(contentsOf url: URL) throws -> SettingsImportPlan {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard
            let data = try file.read(upToCount: Self.maxFileSize + 1),
            data.count <= Self.maxFileSize
        else { throw SettingsBackupError.invalid }
        return try self.planImport(data)
    }

    /// Validates every field before touching live preferences. The caller applies the result after confirmation.
    func planImport(_ data: Data) throws -> SettingsImportPlan {
        do {
            let input = try JSONDecoder().decode(Input.self, from: data)
            var changes: [SettingsImportPlan.Change] = []
            for field in self.fields {
                guard let apply = try field.prepare(input.settings) else { continue }
                changes.append(.init(key: field.name, apply: apply))
            }
            guard !changes.isEmpty else { throw SettingsBackupError.invalid }
            return SettingsImportPlan(changes: changes)
        } catch is DecodingError {
            throw SettingsBackupError.invalid
        }
    }
}

// MARK: - Document
private extension JSONSettingsBackupService {
    enum Keys: String, CodingKey { case formatVersion, settings }
    static let version = 1

    struct Input: Decodable {
        let settings: KeyedDecodingContainer<BackupField.Key>

        init(from decoder: Decoder) throws {
            let document = try decoder.container(keyedBy: Keys.self)
            guard try document.decode(Int.self, forKey: .formatVersion) == JSONSettingsBackupService.version else {
                throw SettingsBackupError.unsupportedVersion
            }
            self.settings = try document.nestedContainer(keyedBy: BackupField.Key.self, forKey: .settings)
        }
    }

    struct Output: Encodable {
        let fields: [BackupField]

        func encode(to encoder: Encoder) throws {
            var document = encoder.container(keyedBy: Keys.self)
            try document.encode(JSONSettingsBackupService.version, forKey: .formatVersion)
            var settings = document.nestedContainer(keyedBy: BackupField.Key.self, forKey: .settings)
            for field in self.fields { try field.encode(&settings) }
        }
    }
}
