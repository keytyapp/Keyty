//
//  BackupField.swift
//  Keyty
//
//  SPDX-FileCopyrightText: 2026 Serhii Bykov <esphynox@gmail.com>
//  SPDX-License-Identifier: BSD-3-Clause
//

import AppKit

/// Maps a portable JSON key to a live setting and validates its value before applying it.
struct BackupField {
    /// The key this field uses in the backup's `settings` object.
    let name: String
    let encode: (inout KeyedEncodingContainer<Key>) throws -> Void
    let prepare: (KeyedDecodingContainer<Key>) throws -> (() -> Void)?

    init<Value: Codable>(_ name: String, read: @escaping () -> Value,
                         prepare: @escaping (Value) throws -> () -> Void) {
        let key = Key(stringValue: name)
        self.name = name
        self.encode = { try $0.encode(read(), forKey: key) }
        self.prepare = { container in
            guard container.contains(key) else { return nil }
            return try prepare(container.decode(Value.self, forKey: key))
        }
    }

    init<Root, Value: Codable>(_ name: String, _ root: Root, _ path: ReferenceWritableKeyPath<Root, Value>,
                               valid: @escaping (Value) -> Bool = { _ in true }) {
        self.init(name, read: { root[keyPath: path] }, prepare: { value in
            guard valid(value) else { throw SettingsBackupError.invalid }
            return { root[keyPath: path] = value }
        })
    }

    static func enumeration<Root, Value: RawRepresentable>(
        _ name: String, _ root: Root, _ path: ReferenceWritableKeyPath<Root, Value>
    ) -> Self where Value.RawValue: Codable {
        Self(name, read: { root[keyPath: path].rawValue }, prepare: { raw in
            guard let value = Value(rawValue: raw) else { throw SettingsBackupError.invalid }
            return { root[keyPath: path] = value }
        })
    }

    static func color<Root>(_ name: String, _ root: Root, _ path: ReferenceWritableKeyPath<Root, NSColor>) -> Self {
        Self(name, read: { root[keyPath: path].hexString }, prepare: { hex in
            guard
                hex.hasPrefix("#"),
                hex.dropFirst().allSatisfy({ $0.isASCII && $0.isHexDigit }),
                let color = NSColor(hexString: hex)
            else { throw SettingsBackupError.invalid }
            return {
                root[keyPath: path] = color
            }
        })
    }
}

extension BackupField {
    struct Key: CodingKey {
        let stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }
}
