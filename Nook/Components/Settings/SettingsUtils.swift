// Licensed under GPL-3.0. See LICENSE.
//
//  SettingsUtils.swift
//  Nook
//
//  Created by Maciek Bagiński on 03/08/2025.
//
import Foundation
import SwiftUI

enum SettingsTabs: String, Hashable, CaseIterable {
    case general
    case appearance
    case ai
    case privacy
    case adBlocker
    case tweaks
    case links
    case spaces
    case shortcuts
    case extensions
    case developer

    var name: String {
        switch self {
        case .general: return String(localized: "General")
        case .appearance: return String(localized: "Appearance")
        case .ai: return String(localized: "AI")
        case .privacy: return String(localized: "Privacy")
        case .adBlocker: return String(localized: "Ad Blocker")
        case .tweaks: return String(localized: "Tweaks")
        case .links: return String(localized: "Links")
        case .spaces: return String(localized: "Spaces")
        case .shortcuts: return String(localized: "Shortcuts")
        case .extensions: return String(localized: "Extensions")
        case .developer: return String(localized: "Developer")
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .appearance: return "paintbrush"
        case .ai: return "sparkles"
        case .privacy: return "lock.shield"
        case .adBlocker: return "shield.lefthalf.filled"
        case .tweaks: return "wand.and.stars"
        case .links: return "link"
        case .spaces: return "square.on.square"
        case .shortcuts: return "keyboard"
        case .extensions: return "puzzlepiece.extension"
        case .developer: return "hammer"
        }
    }

    /// Extra search terms, so a pane is findable by what it holds rather than only its name.
    var searchKeywords: [String] {
        switch self {
        case .general: return ["startup", "search engine", "tabs", "quit", "update"]
        case .appearance: return ["theme", "dark", "light", "sidebar", "app icon", "dock"]
        case .ai: return ["gemini", "openrouter", "ollama", "rapid-mlx", "mcp"]
        case .privacy: return ["cookies", "cache", "tracking", "website data"]
        case .adBlocker: return ["ads", "filters", "blocking", "allowlist", "whitelist"]
        case .tweaks: return ["youtube", "shorts", "thumbnails", "sponsorblock", "facebook", "instagram", "reels", "download", "social media"]
        case .links: return ["air traffic control", "routing", "rules", "domains", "external", "mini window"]
        case .spaces: return ["accent", "colour", "color", "rename"]
        case .shortcuts: return ["keyboard", "keys", "hotkeys"]
        case .extensions: return ["web extensions", "chrome", "add-ons"]
        case .developer: return ["devtools", "inspector", "console", "network", "mcp", "browser control"]
        }
    }

    func matches(_ query: String) -> Bool {
        let term = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !term.isEmpty else { return true }
        return name.lowercased().contains(term)
            || searchKeywords.contains { $0.contains(term) }
    }

    var iconColor: Color {
        switch self {
        case .general: return .gray
        case .appearance: return .pink
        case .ai: return .purple
        case .privacy: return .blue
        case .adBlocker: return .green
        case .tweaks: return .orange
        case .links: return .mint
        case .spaces: return .cyan
        case .shortcuts: return .indigo
        case .extensions: return .teal
        case .developer: return .gray
        }
    }

    /// Sidebar groups, separated by visual spacing. A titled group gets a section header.
    static var sidebarGroups: [(title: String?, tabs: [SettingsTabs])] {
        [
            (nil, [.general, .appearance]),
            (nil, [.ai]),
            (nil, [.privacy, .adBlocker, .links]),
            (nil, [.spaces, .shortcuts, .extensions, .developer]),
            (nil, [.tweaks]),
        ]
    }
}
