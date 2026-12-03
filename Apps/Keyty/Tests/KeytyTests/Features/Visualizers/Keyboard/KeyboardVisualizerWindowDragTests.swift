//
//  KeyboardVisualizerWindowDragTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import XCTest
@testable import Keyty

@MainActor
final class KeyboardVisualizerWindowDragTests: XCTestCase {
    private var settings: KeyboardVisualizerSettings!
    private var window: KeyboardVisualizerWindow!

    override func setUp() {
        super.setUp()
        self.settings = KeyboardVisualizerSettings(store: InMemoryKeyValueStore())
        self.settings.registerDefaults()
        self.settings.fadeDelay = 0.1
        self.settings.fadeDuration = 0
        self.window = KeyboardVisualizerWindow(settings: self.settings)
        self.window.orderFront(nil)
    }

    override func tearDown() {
        self.window.orderOut(nil)
        self.window = nil
        self.settings = nil
        super.tearDown()
    }

    func testOverlayOnlyAcceptsMouseWhileGroupsAreVisible() {
        XCTAssertTrue(self.window.ignoresMouseEvents)

        self.appendGroup()
        XCTAssertFalse(self.window.ignoresMouseEvents)

        self.window.removeAllGroups()
        XCTAssertTrue(self.window.ignoresMouseEvents)
    }

    func testDragMovesOverlayAndStoresCustomPlacement() {
        self.settings.anchor = .bottomLeft
        self.appendGroup()
        let start = self.window.frame

        self.drag(by: CGPoint(x: 120, y: 90))

        XCTAssertEqual(self.settings.placementMode, .custom)
        XCTAssertEqual(self.settings.customHorizontalAlignment, .leading)
        XCTAssertEqual(self.settings.customVerticalAlignment, .leading)
        XCTAssertEqual(self.window.frame.minX, start.minX + 120, accuracy: 1)
        XCTAssertEqual(self.window.frame.minY, start.minY + 90, accuracy: 1)

        let dropped = self.window.frame
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        XCTAssertEqual(self.window.frame, dropped)
    }

    func testClickWithoutMovementKeepsPlacement() {
        self.appendGroup()
        let start = self.window.frame

        self.drag(by: CGPoint(x: 1, y: 1))

        XCTAssertEqual(self.settings.placementMode, .anchored)
        XCTAssertEqual(self.window.frame, start)
    }

    func testGroupsStayVisibleUntilReleased() {
        self.appendGroup()
        self.window.beginDrag(at: self.center)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(self.window.groupCount, 1)

        self.window.endDrag()
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertEqual(self.window.groupCount, 0)
    }

    private var center: CGPoint {
        CGPoint(x: self.window.frame.midX, y: self.window.frame.midY)
    }

    private func appendGroup() {
        self.window.appendGroup(with: KeyboardVisualizerPlacementWindowController.previewItems(settings: self.settings))
    }

    private func drag(by offset: CGPoint) {
        let start = self.center
        self.window.beginDrag(at: start)
        self.window.continueDrag(to: CGPoint(x: start.x + offset.x, y: start.y + offset.y))
        self.window.endDrag()
    }
}
