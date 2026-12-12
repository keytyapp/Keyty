//
//  KeyboardVisualizerDockOverlapTests.swift
//  KeytyTests
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import Combine
import XCTest
@testable import Keyty

/// Custom placement resolved against the full display, so the overlay can sit over the Dock.
@MainActor
final class KeyboardVisualizerDockOverlapTests: XCTestCase {
    private static let dockHeight: CGFloat = 87

    private var store: InMemoryKeyValueStore!
    private var settings: KeyboardVisualizerSettings!
    private var screens: DockScreenService!

    override func setUp() {
        super.setUp()
        self.store = InMemoryKeyValueStore()
        self.settings = KeyboardVisualizerSettings(store: self.store)
        self.settings.registerDefaults()
        self.settings.placementMode = .custom
        self.screens = DockScreenService(bottomInset: Self.dockHeight)
    }

    override func tearDown() {
        self.screens = nil
        self.settings = nil
        self.store = nil
        super.tearDown()
    }

    func testLegacyPositionResolvesAgainstUsableArea() throws {
        let screen = try XCTUnwrap(self.screens.mainDisplay())
        self.settings.customPositionNormalizedX = 0.5
        self.settings.customPositionNormalizedY = 0

        let position = self.settings.displayPosition(on: screen, using: self.screens)

        XCTAssertEqual(self.settings.coordinateSpace, .visibleFrame)
        XCTAssertEqual(position.x, 0.5, accuracy: 0.0001)
        XCTAssertEqual(position.y, Self.dockHeight / screen.frame.height, accuracy: 0.0001)
    }

    func testFullDisplayPositionIsUsedAsStored() throws {
        let screen = try XCTUnwrap(self.screens.mainDisplay())
        self.settings.applyCustomPlacement(screenID: screen.id, normalizedX: 0.25, normalizedY: 0.01)

        let position = self.settings.displayPosition(on: screen, using: self.screens)

        XCTAssertEqual(position.x, 0.25, accuracy: 0.0001)
        XCTAssertEqual(position.y, 0.01, accuracy: 0.0001)
    }

    func testLegacyBottomPositionStraddlesDockInPreviewAndLiveWindow() throws {
        self.settings.stackAxis = .horizontal
        self.settings.customVerticalAlignment = .center
        self.settings.customPositionNormalizedY = 0
        let controller = KeyboardVisualizerPlacementWindowController(settings: self.settings, screensService: self.screens)
        controller.startSettingPosition { _ in XCTFail("Opening the preview should preserve the saved position") }

        let preview = try XCTUnwrap(controller.window)
        let live = KeyboardVisualizerWindow(settings: self.settings, screensService: self.screens)
        let group = live.appendGroup(with: KeyboardVisualizerPlacementWindowController.previewItems(settings: self.settings))

        XCTAssertEqual(live.frame.midY, Self.dockHeight, accuracy: 1)
        XCTAssertLessThan(live.frame.minY, Self.dockHeight)
        XCTAssertEqual(preview.frame.midY, live.frame.midY, accuracy: 1)
        XCTAssertEqual(group.frame.origin, .zero)
        XCTAssertNil(controller.stopSettingPosition())
        XCTAssertEqual(self.settings.coordinateSpace, .visibleFrame)
    }

    func testDropInsideDockSavesFullDisplayPositionAndReopensThere() throws {
        self.settings.customHorizontalAlignment = .center
        self.settings.customVerticalAlignment = .center
        let screen = try XCTUnwrap(self.screens.mainDisplay())
        let controller = KeyboardVisualizerPlacementWindowController(settings: self.settings, screensService: self.screens)
        controller.startSettingPosition { _ in }
        let preview = try XCTUnwrap(controller.window)
        preview.setFrameOrigin(CGPoint(x: 100, y: 1))
        let dropped = preview.frame

        let placement = try XCTUnwrap(controller.stopSettingPosition())
        XCTAssertEqual(placement.positionX, dropped.midX / screen.frame.width, accuracy: 0.0001)
        XCTAssertEqual(placement.positionY, dropped.midY / screen.frame.height, accuracy: 0.0001)
        self.settings.applyCustomPlacement(
            screenID: placement.screenID,
            normalizedX: placement.positionX,
            normalizedY: placement.positionY
        )

        let restored = KeyboardVisualizerSettings(store: self.store)
        restored.registerDefaults()
        XCTAssertEqual(restored.coordinateSpace, .fullDisplay)
        let frame = try XCTUnwrap(restored.customFrame(for: dropped.size, using: self.screens))
        XCTAssertEqual(frame.midX, dropped.midX, accuracy: 0.0001)
        XCTAssertEqual(frame.midY, dropped.midY, accuracy: 0.0001)
    }

    func testLiveGroupsStayInsideWindowAtAllPhysicalEdges() throws {
        let screen = try XCTUnwrap(self.screens.mainDisplay())
        for axis in [KeyboardVisualizerStackAxis.horizontal, .vertical] {
            self.settings.stackAxis = axis
            for point in [CGPoint.zero, CGPoint(x: 1, y: 1)] {
                self.settings.applyCustomPlacement(screenID: screen.id, normalizedX: point.x, normalizedY: point.y)
                let live = KeyboardVisualizerWindow(settings: self.settings, screensService: self.screens)
                let group = live.appendGroup(
                    with: KeyboardVisualizerPlacementWindowController.previewItems(settings: self.settings)
                )

                XCTAssertTrue(screen.frame.contains(live.frame), "\(axis) at \(point)")
                XCTAssertEqual(group.frame.origin, .zero, "\(axis) at \(point)")
            }
        }
    }
}

/// One 1920×1080 display whose usable area starts above a bottom Dock.
private final class DockScreenService: ScreenServiceProvider {
    private let screensSubject: CurrentValueSubject<[Screen], Never>
    private let bottomInset: CGFloat

    let screens: [Screen]

    var screensDidChange: AnyPublisher<[Screen], Never> {
        self.screensSubject.eraseToAnyPublisher()
    }

    init(bottomInset: CGFloat) {
        self.bottomInset = bottomInset
        self.screens = [
            Screen(
                id: 1,
                displayName: "Display",
                wallpaperImageURL: nil,
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
            ),
        ]
        self.screensSubject = CurrentValueSubject(self.screens)
    }

    func display(for id: CGDirectDisplayID) -> Screen? {
        self.screens.first { $0.id == id }
    }

    func mainDisplay() -> Screen? {
        self.screens.first
    }

    func visibleFrame(for id: CGDirectDisplayID) -> CGRect? {
        self.display(for: id)?.frame.divided(atDistance: self.bottomInset, from: .minYEdge).remainder
    }

    func mainVisibleFrame() -> CGRect? {
        self.mainDisplay().flatMap { self.visibleFrame(for: $0.id) }
    }
}
