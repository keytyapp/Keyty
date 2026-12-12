//
//  KeyboardVisualizerSettings+CoordinateSpace.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

extension KeyboardVisualizerSettings {
    /// Area of the selected display that the stored custom position is normalized to.
    ///
    /// Positions saved before Dock overlap support have no stored value and read as
    /// `visibleFrame`, so they keep resolving to the same screen point.
    enum CoordinateSpace: Int {
        /// Normalized to the display's usable area, excluding the Dock and menu bar.
        case visibleFrame

        /// Normalized to the whole display, so the overlay can be placed over the Dock.
        case fullDisplay
    }
}
