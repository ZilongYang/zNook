// Licensed under GPL-3.0. See LICENSE.
//
//  SponsorBlockCategory.swift
//  NookSettings
//
//  The persisted half of SponsorBlock: which categories exist and how each one
//  is skipped. Segments and API responses are runtime and live in the app.
//

import Foundation

// MARK: - Category

public enum SponsorBlockCategory: String, Codable, CaseIterable, Identifiable {
    case sponsor
    case selfpromo
    case exclusive_access
    case interaction
    case intro
    case outro
    case preview
    case filler
    case music_offtopic
    case poi_highlight

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .sponsor: return String(localized: "Sponsor")
        case .selfpromo: return String(localized: "Self-Promotion")
        case .exclusive_access: return String(localized: "Exclusive Access")
        case .interaction: return String(localized: "Interaction Reminder")
        case .intro: return String(localized: "Intermission/Intro")
        case .outro: return String(localized: "Endcards/Credits")
        case .preview: return String(localized: "Preview/Recap")
        case .filler: return String(localized: "Filler")
        case .music_offtopic: return String(localized: "Non-Music Section")
        case .poi_highlight: return String(localized: "Highlight")
        }
    }

    public var description: String {
        switch self {
        case .sponsor: return String(localized: "Paid promotion, paid referral, or direct advertisement")
        case .selfpromo: return String(localized: "Promoting a product or service that is directly related to the creator")
        case .exclusive_access: return String(localized: "Showcasing a product or service in exchange for access")
        case .interaction: return String(localized: "Asking for likes, subscriptions, or comments")
        case .intro: return String(localized: "Intermission or intro animation")
        case .outro: return String(localized: "Endcards, credits, or outro")
        case .preview: return String(localized: "Preview of upcoming content or recap of previous episodes")
        case .filler: return String(localized: "Tangential scenes that are not directly related to the main topic")
        case .music_offtopic: return String(localized: "Non-music sections in music videos")
        case .poi_highlight: return String(localized: "The most important point of the video")
        }
    }

    /// Hex color matching SponsorBlock's official category colors
    public var color: String {
        switch self {
        case .sponsor: return "#00D400"
        case .selfpromo: return "#FFFF00"
        case .exclusive_access: return "#008A5C"
        case .interaction: return "#CC00FF"
        case .intro: return "#00FFFF"
        case .outro: return "#0202ED"
        case .preview: return "#008FD6"
        case .filler: return "#7300FF"
        case .music_offtopic: return "#FF9900"
        case .poi_highlight: return "#FF1684"
        }
    }
}

// MARK: - Skip Option (per-category behavior)

public enum SponsorBlockSkipOption: String, Codable, CaseIterable, Identifiable {
    case autoSkip = "auto"
    case manualSkip = "manual"
    case disabled = "disabled"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .autoSkip: return String(localized: "Auto Skip")
        case .manualSkip: return String(localized: "Show Skip Button")
        case .disabled: return String(localized: "Off")
        }
    }
}

extension SponsorBlockCategory {
    /// Default skip option per category, matching SponsorBlock's defaults.
    public var defaultSkipOption: SponsorBlockSkipOption {
        switch self {
        case .sponsor: return .autoSkip
        case .poi_highlight: return .manualSkip
        default: return .disabled
        }
    }

    /// Builds the full default options dictionary.
    public static var defaultCategoryOptions: [String: String] {
        var options: [String: String] = [:]
        for category in Self.allCases {
            options[category.rawValue] = category.defaultSkipOption.rawValue
        }
        return options
    }
}
