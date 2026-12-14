//
//  KeyboardVisualizerCustomAlignmentTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import XCTest
@testable import Keyty

/// Custom horizontal alignment decides which edge of a horizontal stack stays on the custom
/// position as the history grows.
@MainActor
final class KeyboardVisualizerCustomAlignmentTests: XCTestCase {
    private var store: InMemoryKeyValueStore!
    private var settings: KeyboardVisualizerSettings!
    private var screens: DockScreenService!

    override func setUp() {
        super.setUp()
        self.store = InMemoryKeyValueStore()
        self.settings = KeyboardVisualizerSettings(store: self.store)
        self.settings.registerDefaults()
        self.settings.placementMode = .custom
        self.settings.stackAxis = .horizontal
        self.settings.maxCount = 5
        self.screens = DockScreenService(bottomInset: 0)
    }

    override func tearDown() {
        self.screens = nil
        self.settings = nil
        self.store = nil
        super.tearDown()
    }

    func testRightToLeftKeepsTrailingEdgeAsHorizontalStackGrows() throws {
        self.settings.customHorizontalAlignment = .trailing
        let anchor = try self.place(atNormalizedX: 0.75)

        let widths = self.growLiveWindow { frame in
            XCTAssertEqual(frame.maxX, anchor, accuracy: 0.5)
        }

        XCTAssertGreaterThan(try XCTUnwrap(widths.last), try XCTUnwrap(widths.first))
    }

    func testLeftToRightKeepsLeadingEdgeAsHorizontalStackGrows() throws {
        self.settings.customHorizontalAlignment = .leading
        let anchor = try self.place(atNormalizedX: 0.1)

        self.growLiveWindow { frame in
            XCTAssertEqual(frame.minX, anchor, accuracy: 0.5)
        }
    }

    func testCenterOutKeepsCenterAsHorizontalStackGrows() throws {
        self.settings.customHorizontalAlignment = .center
        let anchor = try self.place(atNormalizedX: 0.5)

        self.growLiveWindow { frame in
            XCTAssertEqual(frame.midX, anchor, accuracy: 0.5)
        }
    }

    func testLeftToRightNearRightEdgeStaysOnScreen() throws {
        self.settings.customHorizontalAlignment = .leading
        _ = try self.place(atNormalizedX: 0.9)
        let screen = try XCTUnwrap(self.screens.mainDisplay())

        self.growLiveWindow { frame in
            XCTAssertLessThanOrEqual(frame.maxX, screen.frame.maxX + 0.5)
        }
    }

    func testPlacementPreviewMatchesLiveWindowForHorizontalStack() throws {
        self.settings.customHorizontalAlignment = .trailing
        _ = try self.place(atNormalizedX: 0.75)
        let controller = KeyboardVisualizerPlacementWindowController(settings: self.settings, screensService: self.screens)
        controller.startSettingPosition { _ in XCTFail("Opening the preview should preserve the saved position") }
        let preview = try XCTUnwrap(controller.window)
        let live = KeyboardVisualizerWindow(settings: self.settings, screensService: self.screens)
        live.appendGroup(with: KeyboardVisualizerPlacementWindowController.previewItems(settings: self.settings))

        XCTAssertEqual(preview.frame.maxX, live.frame.maxX, accuracy: 1)
        XCTAssertNil(controller.stopSettingPosition())
    }

    /// Saves a full-display custom position and returns its x in screen points.
    private func place(atNormalizedX x: CGFloat) throws -> CGFloat {
        let screen = try XCTUnwrap(self.screens.mainDisplay())
        self.settings.applyCustomPlacement(screenID: screen.id, normalizedX: x, normalizedY: 0.5)
        return screen.frame.width * x
    }

    @discardableResult
    private func growLiveWindow(assert: (NSRect) -> Void) -> [CGFloat] {
        let live = KeyboardVisualizerWindow(settings: self.settings, screensService: self.screens)
        var widths: [CGFloat] = []
        for _ in 0..<4 {
            live.appendGroup(with: KeyboardVisualizerPlacementWindowController.previewItems(settings: self.settings))
            assert(live.frame)
            widths.append(live.frame.width)
        }
        return widths
    }
}
