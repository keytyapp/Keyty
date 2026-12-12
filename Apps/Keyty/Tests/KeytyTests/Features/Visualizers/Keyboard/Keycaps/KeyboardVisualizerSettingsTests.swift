//
//  KeyboardVisualizerSettingsTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import Combine
import XCTest
@testable import Keyty

final class KeyboardVisualizerSettingsTests: XCTestCase {
    private var store: InMemoryKeyValueStore!
    private var settings: KeyboardVisualizerSettings!

    override func setUp() {
        super.setUp()
        self.store = InMemoryKeyValueStore()
        self.settings = KeyboardVisualizerSettings(store: self.store)
    }

    override func tearDown() {
        self.settings = nil
        self.store = nil
        super.tearDown()
    }

    func testRegistersDefaults() {
        self.settings.registerDefaults()

        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.isEnabled), true)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.axis), KeyboardVisualizerStackAxis.vertical.storedValue)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.maxCount), KeyboardVisualizerSettingsKeys.defaultMaxCount)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.fadeDelay), 2.0, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.fadeDuration), 0.2, accuracy: 0.0001)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.theme), KeyboardVisualizerTheme.black.rawValue)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.usesCustomThemePalette), false)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.style), KeycapStyle.apple.rawValue)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.scale), 1.0, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.opacity), 1.0, accuracy: 0.0001)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.placementMode), KeyboardVisualizerSettings.PlacementMode.anchored.rawValue)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.customPositionNormalizedX), 0.5, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.customPositionNormalizedY), 0.5, accuracy: 0.0001)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.customHorizontalAlignment), KeyboardVisualizerAlignment.center.rawValue)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.customVerticalAlignment), KeyboardVisualizerAlignment.center.rawValue)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.windowPadding), Double(Size.KeyboardVisualizer.windowPadding), accuracy: 0.0001)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.onlyShowModifiedKeystrokes), false)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.collapseRepeatedGroups), false)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.isReversed), false)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.showSpecialKeys), true)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.showMediaKeyButtons), true)
        XCTAssertEqual(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.showMouseEvents), false)
    }

    func testSharedKeyboardVisualizerSettingsFallbackAndClamping() {
        self.settings.maxCount = 0
        XCTAssertEqual(self.settings.maxCount, 1)

        self.settings.stackAxis = .horizontal
        XCTAssertEqual(self.settings.stackAxis, .horizontal)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.axis), KeyboardVisualizerStackAxis.horizontal.storedValue)

        self.store.set(3, forKey: KeyboardVisualizerSettingsKeys.axis)
        XCTAssertEqual(self.settings.stackAxis, .horizontal)
    }

    func testPersistsIsEnabled() {
        self.settings.isEnabled = false

        XCTAssertFalse(self.settings.isEnabled)
        XCTAssertFalse(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.isEnabled))
    }

    func testPublishesIsEnabledChanges() {
        self.settings.registerDefaults()
        var receivedValues: [Bool] = []
        let cancellable = self.settings.isEnabledChanges.sink { value in
            receivedValues.append(value)
        }

        self.settings.isEnabled = false

        XCTAssertEqual(receivedValues, [false])
        cancellable.cancel()
    }

    func testDoesNotPublishIsEnabledWhenValueIsUnchanged() {
        self.settings.registerDefaults()
        var receivedValues: [Bool] = []
        let cancellable = self.settings.isEnabledChanges.sink { value in
            receivedValues.append(value)
        }

        self.settings.isEnabled = true

        XCTAssertTrue(receivedValues.isEmpty)
        cancellable.cancel()
    }

    func testPersistsScale() {
        self.settings.scale = 1.5

        XCTAssertEqual(self.settings.scale, 1.5, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.scale), 1.5, accuracy: 0.0001)
    }

    func testScaleClampsAndFallsBack() {
        self.settings.scale = 5.0
        XCTAssertEqual(self.settings.scale, 2.0, accuracy: 0.0001)

        self.settings.scale = 0.1
        XCTAssertEqual(self.settings.scale, 0.5, accuracy: 0.0001)

        // Unset (zero) falls back to the 100% default.
        self.store.set(0.0, forKey: KeyboardVisualizerSettingsKeys.scale)
        XCTAssertEqual(self.settings.scale, 1.0, accuracy: 0.0001)
    }

    func testPersistsOpacity() {
        self.settings.opacity = 0.6

        XCTAssertEqual(self.settings.opacity, 0.6, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.opacity), 0.6, accuracy: 0.0001)
    }

    func testOpacityClampsAndFallsBack() {
        self.settings.opacity = 1.5
        XCTAssertEqual(self.settings.opacity, KeyboardVisualizerSettings.maxOpacity, accuracy: 0.0001)

        self.settings.opacity = 0
        XCTAssertEqual(self.settings.opacity, KeyboardVisualizerSettings.minOpacity, accuracy: 0.0001)

        // Unset (zero) falls back to the 100% default.
        self.store.set(0.0, forKey: KeyboardVisualizerSettingsKeys.opacity)
        XCTAssertEqual(self.settings.opacity, 1.0, accuracy: 0.0001)
    }

    func testOpacityChangesPublishOnlyDistinctValues() {
        self.settings.registerDefaults()
        var received: [CGFloat] = []
        let cancellable = self.settings.opacityChanges.sink { received.append($0) }

        self.settings.opacity = 0.5
        self.settings.opacity = 0.5
        self.settings.resetToDefaults()

        XCTAssertEqual(received, [0.5, 1.0])
        cancellable.cancel()
    }

    func testPersistsWindowPadding() {
        self.settings.windowPadding = 24

        XCTAssertEqual(self.settings.windowPadding, 24, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.windowPadding), 24, accuracy: 0.0001)
    }

    func testWindowPaddingClamps() {
        self.settings.windowPadding = KeyboardVisualizerSettings.maxWindowPadding + 10
        XCTAssertEqual(self.settings.windowPadding, KeyboardVisualizerSettings.maxWindowPadding, accuracy: 0.0001)

        self.settings.windowPadding = KeyboardVisualizerSettings.minWindowPadding - 10
        XCTAssertEqual(self.settings.windowPadding, KeyboardVisualizerSettings.minWindowPadding, accuracy: 0.0001)
    }

    func testPersistsPlacementMode() {
        self.settings.placementMode = .custom

        XCTAssertEqual(self.settings.placementMode, .custom)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.placementMode), KeyboardVisualizerSettings.PlacementMode.custom.rawValue)
    }

    func testPersistsCustomHorizontalAlignment() {
        self.settings.customHorizontalAlignment = .trailing

        XCTAssertEqual(self.settings.customHorizontalAlignment, .trailing)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.customHorizontalAlignment), KeyboardVisualizerAlignment.trailing.rawValue)
    }

    func testCustomPlacementUsesCustomHorizontalAlignmentForVerticalStacks() {
        self.settings.placementMode = .custom
        self.settings.stackAxis = .vertical
        self.settings.customHorizontalAlignment = .leading

        XCTAssertEqual(self.settings.alignment, .leading)

        self.settings.customHorizontalAlignment = .trailing

        XCTAssertEqual(self.settings.alignment, .trailing)
    }

    func testPersistsCustomVerticalAlignment() {
        self.settings.customVerticalAlignment = .trailing

        XCTAssertEqual(self.settings.customVerticalAlignment, .trailing)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.customVerticalAlignment), KeyboardVisualizerAlignment.trailing.rawValue)
    }

    func testCustomPlacementUsesCustomVerticalAlignmentForHorizontalStacks() {
        self.settings.placementMode = .custom
        self.settings.stackAxis = .horizontal
        self.settings.customHorizontalAlignment = .trailing
        self.settings.customVerticalAlignment = .leading

        XCTAssertEqual(self.settings.alignment, .leading)

        self.settings.customVerticalAlignment = .center

        XCTAssertEqual(self.settings.alignment, .center)
    }

    func testAnchoredPlacementStillDerivesAlignmentFromAnchor() {
        self.settings.placementMode = .anchored
        self.settings.stackAxis = .vertical
        self.settings.anchor = .topLeft
        self.settings.customHorizontalAlignment = .trailing

        XCTAssertEqual(self.settings.alignment, .leading)

        self.settings.stackAxis = .horizontal
        self.settings.anchor = .topRight

        XCTAssertEqual(self.settings.alignment, .trailing)
    }

    func testCustomPositionClamps() {
        self.settings.customPositionNormalizedX = 1.5
        self.settings.customPositionNormalizedY = -0.5

        XCTAssertEqual(self.settings.customPositionNormalizedX, 1, accuracy: 0.0001)
        XCTAssertEqual(self.settings.customPositionNormalizedY, 0, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.customPositionNormalizedX), 1, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.customPositionNormalizedY), 0, accuracy: 0.0001)
    }

    func testApplyCustomPlacementStoresDisplayAndClampedPosition() {
        self.settings.applyCustomPlacement(
            screenID: 42,
            normalizedX: 1.5,
            normalizedY: -0.5
        )

        XCTAssertEqual(self.settings.screenID, 42)
        XCTAssertEqual(self.settings.customPositionNormalizedX, 1, accuracy: 0.0001)
        XCTAssertEqual(self.settings.customPositionNormalizedY, 0, accuracy: 0.0001)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.screenID), 42)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.customPositionNormalizedX), 1, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.customPositionNormalizedY), 0, accuracy: 0.0001)
    }

    func testCustomPositionDefaultsToUsableAreaCoordinateSpace() {
        self.settings.registerDefaults()

        XCTAssertEqual(self.settings.coordinateSpace, .visibleFrame)
    }

    func testApplyCustomPlacementSwitchesToFullDisplayCoordinateSpace() {
        self.settings.registerDefaults()

        self.settings.applyCustomPlacement(screenID: 42, normalizedX: 0.25, normalizedY: 0.75)

        XCTAssertEqual(self.settings.coordinateSpace, .fullDisplay)
        XCTAssertEqual(
            KeyboardVisualizerSettings(store: self.store).coordinateSpace,
            .fullDisplay
        )
    }

    func testResetToDefaultsRestoresUsableAreaCoordinateSpace() {
        self.settings.registerDefaults()
        self.settings.applyCustomPlacement(screenID: 42, normalizedX: 0.25, normalizedY: 0.75)

        self.settings.resetToDefaults()

        XCTAssertEqual(self.settings.coordinateSpace, .visibleFrame)
    }

    func testPublishesPlacementChangesForCustomPlacementSettings() {
        var receivedCount = 0
        let cancellable = self.settings.placementChanges.sink { _ in
            receivedCount += 1
        }

        self.settings.placementMode = .custom
        self.settings.customPositionNormalizedX = 0.25
        self.settings.customPositionNormalizedY = 0.75
        self.settings.customHorizontalAlignment = .leading

        XCTAssertEqual(receivedCount, 3)
        cancellable.cancel()
    }

    func testResetToDefaultsRestoresStoredValuesAndPublishesPlacementChange() {
        self.settings.registerDefaults()
        var placementChangeCount = 0
        let cancellable = self.settings.placementChanges.sink { _ in
            placementChangeCount += 1
        }

        self.settings.placementMode = .custom
        self.settings.customPositionNormalizedX = 0.25
        self.settings.customPositionNormalizedY = 0.75
        self.settings.customHorizontalAlignment = .leading
        self.settings.scale = 1.5
        self.settings.resetToDefaults()

        XCTAssertEqual(self.settings.placementMode, .anchored)
        XCTAssertEqual(self.settings.customPositionNormalizedX, 0.5, accuracy: 0.0001)
        XCTAssertEqual(self.settings.customPositionNormalizedY, 0.5, accuracy: 0.0001)
        XCTAssertEqual(self.settings.customHorizontalAlignment, .center)
        XCTAssertEqual(self.settings.scale, 1.0, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(placementChangeCount, 5)
        cancellable.cancel()
    }

    func testPersistsSharedTimingSettings() {
        self.settings.fadeDelay = 3.5
        self.settings.fadeDuration = 0.45

        XCTAssertEqual(self.settings.fadeDelay, 3.5, accuracy: 0.0001)
        XCTAssertEqual(self.settings.fadeDuration, 0.45, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.fadeDelay), 3.5, accuracy: 0.0001)
        XCTAssertEqual(self.store.double(forKey: KeyboardVisualizerSettingsKeys.fadeDuration), 0.45, accuracy: 0.0001)
    }

    func testPersistsStyle() {
        self.settings.style = .pbt

        XCTAssertEqual(self.settings.style, .pbt)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.style), KeycapStyle.pbt.rawValue)
    }

    func testPersistsTheme() {
        self.settings.theme = .gray

        XCTAssertEqual(self.settings.theme, .gray)
        XCTAssertEqual(self.store.integer(forKey: KeyboardVisualizerSettingsKeys.theme), 12)
        XCTAssertEqual(self.settings.themeTokens.textColor, KeyboardVisualizerTheme.gray.tokens.textColor)
    }

    func testPersistsShowMediaKeyButtons() {
        self.settings.showMediaKeyButtons = false

        XCTAssertFalse(self.settings.showMediaKeyButtons)
        XCTAssertFalse(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.showMediaKeyButtons))
    }

    func testPersistsOnlyShowModifiedKeystrokes() {
        self.settings.onlyShowModifiedKeystrokes = true

        XCTAssertTrue(self.settings.onlyShowModifiedKeystrokes)
        XCTAssertTrue(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.onlyShowModifiedKeystrokes))
    }

    func testPersistsCollapseRepeatedGroups() {
        self.settings.collapseRepeatedGroups = true

        XCTAssertTrue(self.settings.collapseRepeatedGroups)
        XCTAssertTrue(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.collapseRepeatedGroups))
    }

    func testPersistsIsReversed() {
        self.settings.isReversed = true

        XCTAssertTrue(self.settings.isReversed)
        XCTAssertTrue(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.isReversed))
    }

    func testPublishesPlacementChangeWhenReversedOrderChanges() {
        var receivedCount = 0
        let cancellable = self.settings.placementChanges.sink { _ in
            receivedCount += 1
        }

        self.settings.isReversed = true
        self.settings.isReversed = true

        XCTAssertEqual(receivedCount, 1)
        cancellable.cancel()
    }

    func testPersistsShowSpecialKeys() {
        self.settings.showSpecialKeys = false

        XCTAssertFalse(self.settings.showSpecialKeys)
        XCTAssertFalse(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.showSpecialKeys))
    }

    func testPersistsShowMouseEvents() {
        self.settings.showMouseEvents = false

        XCTAssertFalse(self.settings.showMouseEvents)
        XCTAssertFalse(self.store.bool(forKey: KeyboardVisualizerSettingsKeys.showMouseEvents))
    }

    func testAppearanceFollowsSelectedStyle() {
        self.settings.theme = .citrus
        self.settings.style = .apple
        let appleAppearance = self.settings.appearance

        self.settings.style = .pbt
        let pbtAppearance = self.settings.appearance

        XCTAssertEqual(appleAppearance.shared.textColor, pbtAppearance.shared.textColor)
        XCTAssertTrue(appleAppearance.apple != nil)
        XCTAssertTrue(pbtAppearance.pbt != nil)
        XCTAssertEqual(pbtAppearance.pbt?.bodyStrokeColor, KeyboardVisualizerTheme.citrus.appearance(for: .pbt).pbt?.bodyStrokeColor)
    }

    func testThemeExposesSemanticTokens() {
        self.settings.theme = .black

        XCTAssertEqual(self.settings.themeTokens.surfaceBaseColor, KeyboardVisualizerTheme.black.tokens.surfaceBaseColor)
        XCTAssertEqual(self.settings.themeTokens.recessColor, KeyboardVisualizerTheme.black.tokens.recessColor)
    }


    func testM0116StyleUsesWhiteWithoutOverwritingSavedThemes() {
        self.settings.theme = .black
        self.settings.modifierTheme = .purple
        self.settings.specialTheme = .rose
        self.settings.mediaTheme = .blue
        self.settings.mouseTheme = .green
        self.settings.groupBackgroundTheme = .orange
        self.settings.style = .m0116

        XCTAssertEqual(self.settings.theme, .black)
        XCTAssertEqual(self.settings.modifierTheme, .purple)
        XCTAssertEqual(self.settings.specialTheme, .rose)
        XCTAssertEqual(self.settings.mediaTheme, .blue)
        XCTAssertEqual(self.settings.mouseTheme, .green)
        XCTAssertEqual(self.settings.groupBackgroundTheme, .orange)
        XCTAssertEqual(self.settings.themeTokens.surfaceBaseColor, KeyboardVisualizerTheme.white.tokens.surfaceBaseColor)
        XCTAssertNotNil(self.settings.appearance.m0116)
        XCTAssertNotEqual(self.settings.appearance.m0116?.shared.textColor, KeyboardVisualizerTheme.white.tokens.textColor)

        self.settings.style = .apple

        XCTAssertEqual(self.settings.theme, .black)
        XCTAssertEqual(self.settings.modifierTheme, .purple)
    }
}
