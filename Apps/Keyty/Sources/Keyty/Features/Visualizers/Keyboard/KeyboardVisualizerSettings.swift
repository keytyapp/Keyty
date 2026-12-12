//
//  KeyboardVisualizerSettings.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov
//  SPDX-License-Identifier: BSD-3-Clause
//

import AppKit
import Combine

protocol KeyboardVisualizerSettingsProtocol: AnyObject {
    var isEnabled: Bool { get set }
    
    var stackAxis: KeyboardVisualizerStackAxis { get set }
    var maxCount: Int { get set }
    var isReversed: Bool { get set }
    
    var fadeDelay: TimeInterval { get set }
    var fadeDuration: TimeInterval { get set }
    
    var theme: KeyboardVisualizerTheme { get set }
    var legendColorMode: KeyboardLegendColorMode { get set }
    var customLegendColor: NSColor { get set }
    var usesCustomThemePalette: Bool { get set }
    
    var modifierTheme: KeyboardVisualizerTheme { get set }
    var specialTheme: KeyboardVisualizerTheme { get set }
    var mediaTheme: KeyboardVisualizerTheme { get set }
    var mouseTheme: KeyboardVisualizerTheme { get set }
    var groupBackgroundTheme: KeyboardVisualizerTheme { get set }

    var anchor: KeyboardVisualizerAnchor { get set }
    /// Selects whether the keyboard overlay uses a predefined anchor or a custom normalized position.
    var placementMode: KeyboardVisualizerSettings.PlacementMode { get set }
    /// Horizontal custom overlay position normalized to the stored coordinate space.
    var customPositionNormalizedX: CGFloat { get set }
    /// Vertical custom overlay position normalized to the stored coordinate space.
    var customPositionNormalizedY: CGFloat { get set }
    /// Horizontal alignment used when custom placement is selected.
    var customHorizontalAlignment: KeyboardVisualizerAlignment { get set }
    /// Vertical alignment used when custom placement is selected.
    var customVerticalAlignment: KeyboardVisualizerAlignment { get set }

    var screenID: CGDirectDisplayID { get set }
    var scale: CGFloat { get set }
    /// Overall opacity of the keyboard overlay, clamped to `minOpacity...maxOpacity`.
    var opacity: CGFloat { get set }
    var windowPadding: CGFloat { get set }
    var style: KeycapStyle { get set }
    var onlyShowModifiedKeystrokes: Bool { get set }
    var collapseRepeatedGroups: Bool { get set }
    var showSpecialKeys: Bool { get set }
    var showMediaKeyButtons: Bool { get set }
    var showMouseEvents: Bool { get set }

    func registerDefaults()
    func resetToDefaults()
    func applyCustomPlacement(screenID: CGDirectDisplayID, normalizedX: CGFloat, normalizedY: CGFloat)
}

final class KeyboardVisualizerSettings: KeyboardVisualizerSettingsProtocol, HasSettingsStore, PlacementReactiveSettings {
    static let minWindowPadding: CGFloat = Spacing.none
    static let maxWindowPadding: CGFloat = Spacing.grid(40)
    static let minOpacity: CGFloat = 0.1
    static let maxOpacity: CGFloat = 1.0

    let store: KeyValueStore
    private let isEnabledChangesSubject = PassthroughSubject<Bool, Never>()
    private let placementChangesSubject = PassthroughSubject<Void, Never>()
    private let opacityChangesSubject = PassthroughSubject<CGFloat, Never>()

    var isEnabledChanges: AnyPublisher<Bool, Never> {
        self.isEnabledChangesSubject.eraseToAnyPublisher()
    }

    var placementChanges: AnyPublisher<Void, Never> {
        self.placementChangesSubject.eraseToAnyPublisher()
    }

    /// Emits the effective overlay opacity whenever it changes.
    var opacityChanges: AnyPublisher<CGFloat, Never> {
        self.opacityChangesSubject.eraseToAnyPublisher()
    }

    init(store: KeyValueStore = UserDefaultsStore()) {
        self.store = store
    }

    func registerDefaults() {
        self.registerStoredDefaults()
    }

    func resetToDefaults() {
        self.resetStoredSettingsToDefaults()
        self.isEnabledChangesSubject.send(self.isEnabled)
        self.placementChangesSubject.send(())
        self.opacityChangesSubject.send(self.opacity)
    }

    func applyCustomPlacement(screenID: CGDirectDisplayID, normalizedX: CGFloat, normalizedY: CGFloat) {
        self.screenID = screenID
        self.customPositionNormalizedX = normalizedX
        self.customPositionNormalizedY = normalizedY
        self.coordinateSpace = .fullDisplay
    }

    /// Whether the keyboard overlay window should render input events.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.isEnabled, default: true))
    private var storedIsEnabled: Bool

    var isEnabled: Bool {
        get { self.storedIsEnabled }
        set {
            guard newValue != self.storedIsEnabled else { return }
            self.storedIsEnabled = newValue
            self.isEnabledChangesSubject.send(newValue)
        }
    }

    @Stored(.custom(
        key: KeyboardVisualizerSettingsKeys.axis,
        default: .vertical,
        registrationValue: KeyboardVisualizerStackAxis.vertical.storedValue,
        read: { store, key, _ in
            KeyboardVisualizerStackAxis(storedValue: store.integer(forKey: key))
        },
        write: { store, key, value in
            store.set(value.storedValue, forKey: key)
        }
    ))
    var stackAxis: KeyboardVisualizerStackAxis

    /// Horizontal alignment applied to custom placement.
    ///
    /// Only vertical stacks can be aligned horizontally - horizontal stacks always grow from a centered anchor.
    var effectiveHorizontalAlignment: KeyboardVisualizerAlignment {
        switch self.stackAxis {
        case .vertical:
            return self.customHorizontalAlignment
        case .horizontal:
            return .center
        }
    }

    /// Cross-axis alignment used by group layout.
    ///
    /// Preset anchors derive this from the pinned edge - custom placement uses whichever custom
    /// alignment names the cross axis of the current stack.
    var alignment: KeyboardVisualizerAlignment {
        if self.placementMode == .custom {
            switch self.stackAxis {
            case .vertical:   return self.effectiveHorizontalAlignment
            case .horizontal: return self.customVerticalAlignment
            }
        }

        switch stackAxis {
        case .vertical:
            switch anchor.horizontal {
            case .leading:  return .leading
            case .center:   return .center
            case .trailing: return .trailing
            }
        case .horizontal:
            switch anchor.vertical {
            case .top:    return .trailing
            case .middle: return .center
            case .bottom: return .leading
            }
        }
    }

    @Stored(.int(KeyboardVisualizerSettingsKeys.maxCount, default: KeyboardVisualizerSettingsKeys.defaultMaxCount))
    private var storedMaxCount: Int

    var maxCount: Int {
        get { self.storedMaxCount > 0 ? self.storedMaxCount : KeyboardVisualizerSettingsKeys.defaultMaxCount }
        set { self.storedMaxCount = max(KeyboardVisualizerSettingsKeys.minMaxCount, newValue) }
    }

    /// Whether groups stack away from the anchored edge, placing the newest group
    /// at the end of the stack instead of the beginning.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.isReversed, default: false))
    var isReversed: Bool {
        didSet {
            guard self.isReversed != oldValue else { return }
            self.placementChangesSubject.send(())
        }
    }

    @Stored(.timeInterval(KeyboardVisualizerSettingsKeys.fadeDelay, default: 2.0))
    private var storedFadeDelay: TimeInterval

    var fadeDelay: TimeInterval {
        get { self.storedFadeDelay > 0 ? self.storedFadeDelay : 2.0 }
        set { self.storedFadeDelay = newValue }
    }

    @Stored(.timeInterval(KeyboardVisualizerSettingsKeys.fadeDuration, default: 0.2))
    private var storedFadeDuration: TimeInterval

    var fadeDuration: TimeInterval {
        get { self.storedFadeDuration >= 0 ? self.storedFadeDuration : 0.2 }
        set { self.storedFadeDuration = newValue }
    }

    /// Base theme. Applies to regular keys and — when `usesCustomThemePalette` is off — every key.
    @Stored(.enum(KeyboardVisualizerSettingsKeys.theme, default: .black))
    private var storedTheme: KeyboardVisualizerTheme

    var theme: KeyboardVisualizerTheme {
        get { self.storedTheme }
        set { self.storedTheme = newValue }
    }

    /// Whether keycap legend drawing should use the theme-default color or a custom override.
    @Stored(.enum(KeyboardVisualizerSettingsKeys.legendColorMode, default: .automatic))
    var legendColorMode: KeyboardLegendColorMode

    /// User-selected override for text, glyph, and mouse icon color inside keycaps.
    @Stored(.color(KeyboardVisualizerSettingsKeys.customLegendColor, default: .white))
    var customLegendColor: NSColor

    /// When enabled, each key type draws from its own theme below; otherwise `theme` drives all.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.usesCustomThemePalette, default: false))
    var usesCustomThemePalette: Bool

    @Stored(.enum(KeyboardVisualizerSettingsKeys.modifierTheme, default: .black))
    private var storedModifierTheme: KeyboardVisualizerTheme

    var modifierTheme: KeyboardVisualizerTheme {
        get { self.storedModifierTheme }
        set { self.storedModifierTheme = newValue }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.specialTheme, default: .black))
    private var storedSpecialTheme: KeyboardVisualizerTheme

    var specialTheme: KeyboardVisualizerTheme {
        get { self.storedSpecialTheme }
        set { self.storedSpecialTheme = newValue }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.mediaTheme, default: .black))
    private var storedMediaTheme: KeyboardVisualizerTheme

    var mediaTheme: KeyboardVisualizerTheme {
        get { self.storedMediaTheme }
        set { self.storedMediaTheme = newValue }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.mouseTheme, default: .black))
    private var storedMouseTheme: KeyboardVisualizerTheme

    var mouseTheme: KeyboardVisualizerTheme {
        get { self.storedMouseTheme }
        set { self.storedMouseTheme = newValue }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.groupBackgroundTheme, default: .black))
    private var storedGroupBackgroundTheme: KeyboardVisualizerTheme

    var groupBackgroundTheme: KeyboardVisualizerTheme {
        get { self.storedGroupBackgroundTheme }
        set { self.storedGroupBackgroundTheme = newValue }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.anchor, default: .default))
    var anchor: KeyboardVisualizerAnchor {
        didSet {
            self.placementChangesSubject.send(())
        }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.placementMode, default: .anchored))
    var placementMode: PlacementMode {
        didSet {
            self.placementChangesSubject.send(())
        }
    }

    /// Coordinate space of `customPositionNormalizedX`/`Y`; set to `.fullDisplay` by `applyCustomPlacement`.
    @Stored(.enum(KeyboardVisualizerSettingsKeys.coordinateSpace, default: .visibleFrame))
    private(set) var coordinateSpace: CoordinateSpace {
        didSet { self.placementChangesSubject.send(()) }
    }

    @Stored(.cgFloat(KeyboardVisualizerSettingsKeys.customPositionNormalizedX, default: 0.5, clamp: 0...1))
    var customPositionNormalizedX: CGFloat {
        didSet {
            self.placementChangesSubject.send(())
        }
    }

    @Stored(.cgFloat(KeyboardVisualizerSettingsKeys.customPositionNormalizedY, default: 0.5, clamp: 0...1))
    var customPositionNormalizedY: CGFloat {
        didSet {
            self.placementChangesSubject.send(())
        }
    }

    @Stored(.enum(KeyboardVisualizerSettingsKeys.customHorizontalAlignment, default: .center))
    var customHorizontalAlignment: KeyboardVisualizerAlignment {
        didSet {
            guard oldValue != self.customHorizontalAlignment else { return }
            self.placementChangesSubject.send(())
        }
    }

    /// Vertical alignment applied to custom placement.
    @Stored(.enum(KeyboardVisualizerSettingsKeys.customVerticalAlignment, default: .center))
    var customVerticalAlignment: KeyboardVisualizerAlignment {
        didSet {
            guard oldValue != self.customVerticalAlignment else { return }
            self.placementChangesSubject.send(())
        }
    }

    /// Target display the window pins to, identified by `CGDirectDisplayID`. `0` means the
    /// main screen (and is the fallback whenever the stored display is not connected).
    @Stored(.custom(
        key: KeyboardVisualizerSettingsKeys.screenID,
        default: CGDirectDisplayID(0),
        registrationValue: 0,
        read: { store, key, _ in
            CGDirectDisplayID(store.integer(forKey: key))
        },
        write: { store, key, value in
            store.set(Int(value), forKey: key)
        }
    ))
    var screenID: CGDirectDisplayID {
        didSet {
            self.placementChangesSubject.send(())
        }
    }

    /// Uniform scale applied to the rendered keycaps, clamped to 50%–200% (1.0 == 100%).
    @Stored(.cgFloat(KeyboardVisualizerSettingsKeys.scale, default: 1.0))
    private var storedScale: CGFloat

    var scale: CGFloat {
        get {
            let value = self.storedScale > 0 ? self.storedScale : 1.0
            return min(max(value, 0.5), 2.0)
        }
        set {
            self.storedScale = min(max(newValue, 0.5), 2.0)
            self.placementChangesSubject.send(())
        }
    }

    /// Overall opacity of the keyboard overlay, clamped to `minOpacity...maxOpacity` (1.0 == 100%).
    @Stored(.cgFloat(
        KeyboardVisualizerSettingsKeys.opacity,
        default: KeyboardVisualizerSettings.maxOpacity,
        clamp: KeyboardVisualizerSettings.minOpacity...KeyboardVisualizerSettings.maxOpacity,
        fallback: { value, defaultValue in value > 0 ? value : defaultValue }
    ))
    private var storedOpacity: CGFloat

    var opacity: CGFloat {
        get { self.storedOpacity }
        set {
            let oldValue = self.storedOpacity
            self.storedOpacity = newValue
            guard self.storedOpacity != oldValue else { return }
            self.opacityChangesSubject.send(self.storedOpacity)
        }
    }

    /// Margin (in points) inset from the anchored screen edges,
    /// clamped to `minWindowPadding...maxWindowPadding`.
    @Stored(.cgFloat(KeyboardVisualizerSettingsKeys.windowPadding, default: Size.KeyboardVisualizer.windowPadding))
    private var storedWindowPadding: CGFloat

    var windowPadding: CGFloat {
        get {
            min(max(self.storedWindowPadding, Self.minWindowPadding), Self.maxWindowPadding)
        }
        set {
            self.storedWindowPadding = min(max(newValue, Self.minWindowPadding), Self.maxWindowPadding)
            self.placementChangesSubject.send(())
        }
    }

    /// Visual style of the rendered keycaps.
    @Stored(.enum(KeyboardVisualizerSettingsKeys.style, default: .default))
    var style: KeycapStyle

    /// Whether only keystrokes pressed with modifiers should be rendered.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.onlyShowModifiedKeystrokes, default: false))
    var onlyShowModifiedKeystrokes: Bool

    /// Whether identical consecutive finalized groups should reuse the previous group and show a repeat badge.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.collapseRepeatedGroups, default: false))
    var collapseRepeatedGroups: Bool

    /// Whether non-text keyboard keys (tab, return, arrows, fn, F-keys, etc.) should be rendered.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.showSpecialKeys, default: true))
    var showSpecialKeys: Bool

    /// Whether media-key button presses should be rendered in the keyboard overlay.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.showMediaKeyButtons, default: true))
    var showMediaKeyButtons: Bool

    /// Whether mouse clicks and wheel events should be rendered in the keyboard overlay.
    @Stored(.bool(KeyboardVisualizerSettingsKeys.showMouseEvents, default: false))
    var showMouseEvents: Bool

    var themeTokens: KeycapThemeTokens {
        self.effectiveTheme(self.theme).tokens(legendColorOverride: self.resolvedLegendColorOverride)
    }

    var appearance: KeycapAppearance {
        self.effectiveTheme(self.theme).appearance(for: self.style, legendColorOverride: self.resolvedLegendColorOverride)
    }

    /// Resolves per-key-type appearance. When `usesCustomThemePalette` is off, every category
    /// (and the group background) collapses to the base `theme` — identical to legacy behavior.
    var palette: KeycapThemePalette {
        let base = self.effectiveTheme(self.theme)
        func resolve(_ specific: KeyboardVisualizerTheme) -> KeyboardVisualizerTheme {
            self.usesCustomThemePalette ? self.effectiveTheme(specific) : base
        }
        return KeycapThemePalette(
            style: self.style,
            themes: [
                .regular:  base,
                .modifier: resolve(self.modifierTheme),
                .special:  resolve(self.specialTheme),
                .media:    resolve(self.mediaTheme),
                .mouse:    resolve(self.mouseTheme),
            ],
            groupBackgroundTheme: resolve(self.groupBackgroundTheme),
            legendColorOverride: self.resolvedLegendColorOverride
        )
    }

    /// Appearance whose group background/stroke panels a rendered group.
    var groupAppearance: KeycapAppearance {
        self.palette.groupAppearance
    }

    private var resolvedLegendColorOverride: NSColor? {
        guard self.usesCustomThemePalette else {
            return nil
        }

        switch self.legendColorMode {
        case .automatic:
            return nil
        case .custom:
            return self.customLegendColor
        }
    }

    private func effectiveTheme(_ theme: KeyboardVisualizerTheme) -> KeyboardVisualizerTheme {
        self.style.sanitize(theme: theme)
    }

}
