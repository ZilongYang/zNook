// Licensed under GPL-3.0. See LICENSE.
//
//  AppIcon.swift
//  Nook
//
//  Created by Bain Gurley on 28/12/2026.
//

import Foundation

/// The app icon a person can pick. Raw values are saved in settings and name the image,
/// `AppIcon-<rawValue>.png`, so never rename one.
public enum AppIcon: String, CaseIterable, Identifiable, Sendable {
    case classic
    case evergreen, ocean, violet, rose, tangerine, honey, graphite
    case midnight, spectrum, sunset, blueprint, cardboard
    case windowSeat = "window-seat"
    case littleGift = "little-gift"
    case neonSign = "neon-sign"
    case glassGarden = "glass-garden"
    case leadlight
    case paperFold = "paper-fold"
    case desktopEra = "desktop-era"
    case smallOrbit = "small-orbit"
    case woodInlay = "wood-inlay"
    case blueIce = "blue-ice"

    public var id: String { rawValue }

    /// Nil for the icon the app bundle carries, which has no image of its own.
    public var resourceName: String? { self == .classic ? nil : "AppIcon-\(rawValue)" }

    public var displayName: String {
        switch self {
        case .classic: return String(localized: "zNook")
        case .evergreen: return String(localized: "Evergreen")
        case .ocean: return String(localized: "Ocean")
        case .violet: return String(localized: "Violet")
        case .rose: return String(localized: "Rose")
        case .tangerine: return String(localized: "Tangerine")
        case .honey: return String(localized: "Honey")
        case .graphite: return String(localized: "Graphite")
        case .midnight: return String(localized: "Midnight")
        case .spectrum: return String(localized: "Spectrum")
        case .sunset: return String(localized: "Sunset")
        case .blueprint: return String(localized: "Blueprint")
        case .cardboard: return String(localized: "Cardboard")
        case .windowSeat: return String(localized: "Window Seat")
        case .littleGift: return String(localized: "Little Gift")
        case .neonSign: return String(localized: "Neon Sign")
        case .glassGarden: return String(localized: "Glass Garden")
        case .leadlight: return String(localized: "Leadlight")
        case .paperFold: return String(localized: "Paper Fold")
        case .desktopEra: return String(localized: "Desktop Era")
        case .smallOrbit: return String(localized: "Small Orbit")
        case .woodInlay: return String(localized: "Wood Inlay")
        case .blueIce: return String(localized: "Blue Ice")
        }
    }
}
