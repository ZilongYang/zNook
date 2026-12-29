// Licensed under GPL-3.0. See LICENSE.
//
//  SitePermission.swift
//  Nook
//
//  Created by Bain Gurley on 21/09/2026.
//

import Foundation

/// A capability a page can ask for and Nook can answer without prompting.
///
/// Only camera and microphone are here. WebKit routes those through
/// `requestMediaCaptureAuthorization`, so a stored answer can be applied. Geolocation and web
/// notifications have no per-origin delegate on macOS, so there is nothing to store an answer
/// for; those stay app-level and the menu says so rather than implying otherwise.
public enum SitePermission: String, Codable, CaseIterable, Sendable {
    case camera
    case microphone
}

/// What to do when a site asks. `.ask` means prompt, which is WebKit's own behaviour.
public enum SitePermissionPolicy: String, Codable, CaseIterable, Sendable {
    case ask
    case allow
    case block

    public var label: String {
        switch self {
        case .ask: return String(localized: "Ask")
        case .allow: return String(localized: "Allow")
        case .block: return String(localized: "Block")
        }
    }
}

/// Safari's three Auto-Play choices for a site. `.allowAll` is what a site with no choice gets.
public enum SiteAutoplay: String, Codable, CaseIterable, Sendable {
    case allowAll
    case stopMediaWithSound
    case never

    public var label: String {
        switch self {
        case .allowAll: return String(localized: "Allow All Auto-Play")
        case .stopMediaWithSound: return String(localized: "Stop Media with Sound")
        case .never: return String(localized: "Never Auto-Play")
        }
    }

    /// Whether Nook may retry a background tab's refused play() with its own gesture when the
    /// tab is shown. Only Allow All permits it; the other choices stay WebKit's to enforce.
    public var allowsBackgroundAutoplayRetry: Bool { self == .allowAll }

    /// The value Safari-style WebKit expects from `_setAutoplayPolicy:`: 1 allows sound,
    /// 2 allows only silent media, 3 allows none. Allow All is set explicitly rather than
    /// leaving WebKit's default, which can be Stop Media with Sound.
    public var webKitAutoplayPolicy: Int {
        switch self {
        case .allowAll: return 1
        case .stopMediaWithSound: return 2
        case .never: return 3
        }
    }
}

/// One site's stored answers, keyed by host. Hosts are stored lowercased with `www.` dropped so
/// `www.example.com` and `example.com` share one decision.
public struct SitePermissionRecord: Codable, Equatable, Sendable {
    public var host: String
    public var policies: [SitePermission: SitePermissionPolicy]
    /// Nil is `.allowAll`. An older build ignores this and the next field, and drops them on save.
    public var autoplay: SiteAutoplay?
    /// Whether leaving a tab moves its playing video to the sidebar. Nil follows Settings.
    public var autoPictureInPicture: Bool?

    public init(host: String, policies: [SitePermission: SitePermissionPolicy] = [:]) {
        self.host = host
        self.policies = policies
    }

    public var isEmpty: Bool { policies.isEmpty && autoplay == nil && autoPictureInPicture == nil }

    /// The canonical key for a host, so one site has one record.
    public static func key(for host: String) -> String {
        let lower = host.lowercased()
        return lower.hasPrefix("www.") ? String(lower.dropFirst(4)) : lower
    }
}

extension Dictionary where Key == String, Value == SitePermissionRecord {
    public func autoplay(for host: String?) -> SiteAutoplay {
        host.flatMap { self[SitePermissionRecord.key(for: $0)]?.autoplay } ?? .allowAll
    }

    /// The site's own choice, else `fallback`, the switch in Settings.
    public func autoPictureInPicture(for host: String?, fallback: Bool) -> Bool {
        host.flatMap { self[SitePermissionRecord.key(for: $0)]?.autoPictureInPicture } ?? fallback
    }

    /// Changes one site's record, and drops it once it holds nothing so the store does not grow forever.
    public mutating func update(_ host: String, _ change: (inout SitePermissionRecord) -> Void) {
        let key = SitePermissionRecord.key(for: host)
        var record = self[key] ?? SitePermissionRecord(host: key)
        change(&record)
        self[key] = record.isEmpty ? nil : record
    }
}
