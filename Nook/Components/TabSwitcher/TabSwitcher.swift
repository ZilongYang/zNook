// Licensed under GPL-3.0. See LICENSE.
//
//  TabSwitcher.swift
//  Nook
//
//  Arc's Control-Tab: hold Control, press Tab to step through this window's recent tabs on a
//  card of page pictures, let go to switch; Shift goes back, Escape stays put.
//

import AppKit
import SwiftUI
import NookDesign
import NookTabsCore
import NookWeb
import NookUI

@MainActor
enum TabSwitcher {
    /// Watches for Control being let go (and Escape) while the card is open, and only then:
    /// a modifier release reaches no view, so nothing else can see it.
    private static var monitor: Any?
    private static var resignObserver: NSObjectProtocol?
    private static var closeObserver: NSObjectProtocol?
    private static var presentWork: DispatchWorkItem?
    private static let maxTabs = 8

    /// Control-Tab (`step` 1) or Control-Shift-Tab (-1): opens the card, or moves along it.
    static func step(_ step: Int, in window: BrowserWindowState, tabs: TabsController) {
        if var state = window.tabSwitcher {
            state.advance(by: step)
            window.tabSwitcher = state
            return
        }
        guard let state = TabSwitcherState.start(items: Array(tabs.recentItems(in: window).prefix(maxTabs)), step: step) else { return }
        // A quick tap can let Control go before this runs: then it is a plain flip to the last tab.
        guard NSEvent.modifierFlags.contains(.control) else {
            tabs.select(state.highlighted, in: window)
            return
        }
        window.tabSwitcher = state
        install(window: window, tabs: tabs)
        schedulePresent(window)
    }

    /// Shows the card once Control has been held `presentDelay`; a tap let go sooner never draws it.
    private static func schedulePresent(_ window: BrowserWindowState) {
        let started = ProcessInfo.processInfo.systemUptime
        let work = DispatchWorkItem { [weak window] in
            guard let window, var state = window.tabSwitcher,
                  TabSwitcherState.shouldPresent(elapsed: ProcessInfo.processInfo.systemUptime - started) else { return }
            state.isPresented = true
            withAnimation(NookDesign.Motion.quick) { window.tabSwitcher = state }
        }
        presentWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + TabSwitcherState.presentDelay, execute: work)
    }

    /// Switches to the highlighted tab, or to `itemID` when one was clicked.
    static func commit(_ window: BrowserWindowState, tabs: TabsController, to itemID: UUID? = nil) {
        guard let state = window.tabSwitcher else { return }
        finish(window)
        tabs.select(itemID ?? state.highlighted, in: window)
    }

    static func cancel(_ window: BrowserWindowState) { finish(window) }

    private static func finish(_ window: BrowserWindowState) {
        presentWork?.cancel()
        presentWork = nil
        window.tabSwitcher = nil
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        resignObserver = nil
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        closeObserver = nil
    }

    private static func install(window: BrowserWindowState, tabs: TabsController) {
        if let monitor { NSEvent.removeMonitor(monitor) }
        if let resignObserver { NotificationCenter.default.removeObserver(resignObserver) }
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        // A closing window takes the card with it (the key window is the one the keystroke came from).
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: NSApp.keyWindow, queue: .main) { [weak window] _ in
            MainActor.assumeIsolated { if let window { cancel(window) } }
        }
        // Control let go in another app is never seen here, so losing focus closes the card.
        resignObserver = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak window] _ in
            MainActor.assumeIsolated { if let window { cancel(window) } }
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak window] event in
            guard let window, window.tabSwitcher != nil else { return event }
            switch event.type {
            case .flagsChanged where !event.modifierFlags.contains(.control):
                commit(window, tabs: tabs)
            case .keyDown where event.keyCode == 53: // Escape
                cancel(window)
                return nil
            default:
                break
            }
            return event
        }
    }
}

/// The card: a row of recent tabs, each its page's picture over its icon and title.
///
/// The chosen tile is the only one at full strength: an accent ring, an accent-tinted fill and a
/// card a touch larger than its neighbours. The tint comes from the space's accent, as the window
/// chrome does. A plain `nookRowSelection` would not do here: it fills the selection with
/// `Surface.raised`, and the card itself is `Surface.raised`, so the chosen tile looked like every
/// other one and the hairline was the only cue — invisible over a page picture.
struct TabSwitcherOverlay: View {
    @Environment(BrowserWindowState.self) private var windowState
    @Environment(TabsController.self) private var tabs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let tileWidth: CGFloat = 180
    private let pictureHeight: CGFloat = 112
    /// The chosen tile's edge: thick enough to read over a page picture.
    private let ringWidth: CGFloat = 2.5
    /// How far the tiles that are not chosen step back, and how much their pictures dim.
    private let restingScale: CGFloat = 0.94
    private let restingOpacity: Double = 0.5

    /// The space's accent, as the window chrome uses it; a private window keeps the neutral one.
    private var accent: Color {
        if windowState.isIncognito { return SpaceGradient.incognito.primaryColor }
        guard let spaceID = windowState.spaceID,
              let hex = tabs.space(spaceID)?.accentHex
        else { return SpaceGradient.default.primaryColor }
        return SpaceGradient.accent(hex: hex).primaryColor
    }

    var body: some View {
        if let state = windowState.tabSwitcher, state.isPresented {
            VStack(spacing: NookDesign.Spacing.sm) {
                HStack(spacing: NookDesign.Spacing.sm) {
                    ForEach(Array(state.items.enumerated()), id: \.element) { index, itemID in
                        if let item = tabs.item(itemID) {
                            tile(item, selected: index == state.index)
                        }
                    }
                }
                hint
            }
            .padding(NookDesign.Spacing.md)
            .nookFloatingSurface(in: NookDesign.Radius.shape(NookDesign.Radius.xl))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity.combined(with: .scale(scale: 0.97)))
        }
    }

    /// Which key does what, so the card reads as a chooser rather than as part of the page.
    private var hint: some View {
        HStack(spacing: NookDesign.Spacing.lg) {
            hintPart("Tab", String(localized: "Switch"))
            hintPart("⌃", String(localized: "Release to open"))
            hintPart("Esc", String(localized: "Cancel"))
        }
    }

    private func hintPart(_ key: String, _ what: String) -> some View {
        HStack(spacing: NookDesign.Spacing.xs) {
            Text(key)
                .font(NookDesign.Font.captionStrong)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(NookDesign.Radius.shape(NookDesign.Radius.xs).fill(NookDesign.Surface.fill))
            Text(what)
                .font(NookDesign.Font.caption)
        }
        .foregroundStyle(.secondary)
    }

    private func tile(_ item: Item, selected: Bool) -> some View {
        let session = tabs.session(for: item.id)
        let shape = NookDesign.Radius.shape(NookDesign.Radius.lg)
        return VStack(alignment: .leading, spacing: NookDesign.Spacing.sm) {
            Group {
                if let picture = session?.switcherSnapshot {
                    Image(platformImage: picture)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    // A tab with no picture yet (never left while on screen) shows its icon large.
                    ItemFavicon(item: item, session: session)
                        .frame(width: NookDesign.Size.essentialsTile, height: NookDesign.Size.essentialsTile)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(NookDesign.Surface.fill)
                }
            }
            .frame(width: tileWidth - NookDesign.Spacing.md, height: pictureHeight)
            .clipShape(NookDesign.Radius.shape(NookDesign.Radius.md))
            .overlay(NookDesign.Radius.shape(NookDesign.Radius.md).strokeBorder(NookDesign.Surface.hairline))
            .opacity(selected ? 1 : restingOpacity)

            HStack(spacing: NookDesign.Spacing.sm) {
                ItemFavicon(item: item, session: session)
                    .frame(width: NookDesign.Size.favicon, height: NookDesign.Size.favicon)
                Text(tabs.title(for: item))
                    .font(NookDesign.Font.body)
                    .lineLimit(1)
            }
            .opacity(selected ? 1 : restingOpacity)
        }
        .padding(NookDesign.Spacing.sm)
        .frame(width: tileWidth)
        .background(shape.fill(selected ? accent.opacity(NookDesign.Surface.tintOpacity) : .clear))
        .overlay(shape.strokeBorder(selected ? accent : NookDesign.Surface.hairline,
                                    lineWidth: selected ? ringWidth : NookDesign.Size.hairlineWidth))
        .scaleEffect(selected || reduceMotion ? 1 : restingScale)
        .animation(reduceMotion ? nil : NookDesign.Motion.quick, value: selected)
        .contentShape(shape)
        .onTapGesture { TabSwitcher.commit(windowState, tabs: tabs, to: item.id) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
    }
}
