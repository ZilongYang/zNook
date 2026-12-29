// Licensed under GPL-3.0. See LICENSE.
//
//  SpaceAccent.swift
//  NookUI
//
//  Preset accent colors for spaces. A space's accent is its gradient's
//  primary color; new spaces are written as a single-node gradient.
//

import Foundation

public enum SpaceAccent {
    public static let presets: [(name: String, hex: String)] = [
        (String(localized: "Teal"), "#3A8FA3"),
        (String(localized: "Orange"), "#D6603A"),
        (String(localized: "Violet"), "#6B5BD6"),
        (String(localized: "Green"), "#2F9E6A"),
        (String(localized: "Red"), "#D64545"),
        (String(localized: "Blue"), "#2F6FDB"),
        (String(localized: "Pink"), "#C94F8E"),
        (String(localized: "Graphite"), "#6E6E73"),
    ]

    public static let defaultHex = presets[0].hex
}
