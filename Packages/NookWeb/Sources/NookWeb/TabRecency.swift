// Licensed under GPL-3.0. See LICENSE.
//
//  TabRecency.swift
//  NookWeb
//
//  Where a tab opened in the background goes in a window's recent list. Control-Tab lists only
//  `recentItems`, and that list is filled by `select` — so a tab opened in the background would
//  stay unreachable from the card until someone visited it. Recording the open keeps the tab
//  one Control-Tab away, the way Arc's card reaches whatever a person just opened.
//  Foundation only, checked by `Checks/TabRecencyCheck.swift`.
//

import Foundation

public enum TabRecency {
    /// `recent` (oldest first, the selected tab last) with `id` added.
    ///
    /// The entry goes just in front of the selected tab, and in front of the background opens
    /// still waiting there (`pending`: tabs opened in the background from that tab and not
    /// visited yet):
    /// `TabsController.recentItems` reverses this list, so the current tab comes first and the
    /// waiting background opens follow in the order they were opened. A single new open still
    /// sits right behind the current tab, where the first Control-Tab lands. With no selected
    /// tab in the list (or none at all) the opener anchors it instead, else it simply becomes
    /// the newest entry. A tab already listed moves rather than appearing twice.
    ///
    /// The list keeps its newest `limit` entries and always keeps `id`. Trimming drops old
    /// history first, then the oldest background opens, so a tight limit cannot drop the tab
    /// just recorded.
    public static func recording(
        _ id: UUID,
        openedFrom opener: UUID? = nil,
        selected: UUID? = nil,
        pending: Set<UUID> = [],
        in recent: [UUID],
        limit: Int
    ) -> [UUID] {
        let base = recent.filter { $0 != id }
        let anchor = selected.flatMap { base.lastIndex(of: $0) }
            ?? opener.flatMap { base.lastIndex(of: $0) }

        // The background opens waiting before the anchor sit newest first in this list, so the
        // reversed card shows them oldest first. A new open goes in front of that run, not next
        // to the anchor, which keeps them in open order.
        var at = anchor ?? base.endIndex
        while at > 0, pending.contains(base[at - 1]) { at -= 1 }

        var order = base
        order.insert(id, at: at)

        let cap = max(limit, 1)
        guard order.count > cap else { return order }

        // Drop the least important entries first: old history before the run, then the oldest
        // background opens at the end of the run, then anything listed after the anchor. `id` is
        // never dropped; the anchor goes only when the limit leaves room for nothing else.
        let runEnd = (anchor ?? base.endIndex) + 1
        var drop = Set<Int>()
        var excess = order.count - cap
        var index = 0
        while excess > 0, index < at {
            drop.insert(index); index += 1; excess -= 1
        }
        index = runEnd - 1
        while excess > 0, index > at {
            drop.insert(index); index -= 1; excess -= 1
        }
        index = runEnd + 1
        while excess > 0, index < order.count {
            drop.insert(index); index += 1; excess -= 1
        }
        if excess > 0, anchor != nil {
            drop.insert(runEnd)
            excess -= 1
        }
        return order.enumerated().filter { !drop.contains($0.offset) }.map(\.element)
    }

    /// `recent` for a space whose tabs came back from disk: `selected` last (the newest), the
    /// other restored tabs in front of it in sidebar order (`tabs`).
    ///
    /// `TabsController.recentItems` reverses this list, so the Control-Tab card shows the tab
    /// the window restored onto first, then every other restored tab in sidebar order. Without
    /// this the list only held the one tab `select` ran for at launch, leaving every other
    /// restored tab unreachable from Control-Tab until shown in the sidebar. The card keeps
    /// `limit` entries, and `selected` (when there is one) is always kept.
    public static func restoring(selected: UUID?, tabs: [UUID], limit: Int) -> [UUID] {
        var card: [UUID] = []
        if let selected { card.append(selected) }
        card.append(contentsOf: tabs.filter { $0 != selected })
        return Array(card.prefix(max(limit, 1)).reversed())
    }
}

extension TabRecency {
    /// Tabs opened in the background in one space, grouped by the anchor they were opened from
    /// and kept in the order they were opened. A tab that has been shown stays in its run
    /// (marked visited) so closing it can hand selection to the next unvisited open from the
    /// same anchor. Foundation only, checked by `Checks/TabRecencyCheck.swift`.
    public struct BackgroundOpens: Equatable, Sendable {
        /// The anchor each open belongs to.
        private var anchorByTab: [UUID: UUID] = [:]
        /// Each anchor's opens in the order they were opened.
        private var runs: [UUID: [UUID]] = [:]
        /// Opens that have been shown since they were opened.
        private var visited: Set<UUID> = []

        public init() {}

        public var isEmpty: Bool { anchorByTab.isEmpty }

        /// Records `id` opened in the background from `anchor`. A tab recorded again moves to
        /// the end of its new run.
        public mutating func record(_ id: UUID, anchoredAt anchor: UUID) {
            remove(id)
            anchorByTab[id] = anchor
            runs[anchor, default: []].append(id)
        }

        /// The tabs opened from `anchor` that nobody has shown yet.
        public func pending(anchoredAt anchor: UUID) -> Set<UUID> {
            Set((runs[anchor] ?? []).filter { !visited.contains($0) })
        }

        /// Marks `id` as shown. It stays in its run so closing it can continue the run.
        public mutating func visit(_ id: UUID) {
            guard anchorByTab[id] != nil else { return }
            visited.insert(id)
        }

        /// Drops closed tabs from every run.
        public mutating func remove(_ ids: Set<UUID>) {
            guard !ids.isEmpty else { return }
            visited.subtract(ids)
            for id in ids {
                guard let anchor = anchorByTab.removeValue(forKey: id) else { continue }
                runs[anchor]?.removeAll { $0 == id }
                if runs[anchor]?.isEmpty == true { runs.removeValue(forKey: anchor) }
            }
        }

        public mutating func remove(_ id: UUID) { remove([id]) }

        /// Where selection goes when the shown tab `closed` is removed, before the usual recent
        /// list fallback: the oldest unvisited open from `closed` itself (the opens right behind
        /// it on the Control-Tab card), else the next unvisited open in the run `closed` came
        /// from, in the order they were opened. Nil when neither exists.
        public func closing(_ closed: UUID, excluding: Set<UUID> = []) -> UUID? {
            if let own = (runs[closed] ?? []).first(where: { !visited.contains($0) && !excluding.contains($0) }) {
                return own
            }
            guard let anchor = anchorByTab[closed], let run = runs[anchor],
                  let index = run.firstIndex(of: closed) else { return nil }
            return run[(index + 1)...].first { !visited.contains($0) && !excluding.contains($0) }
        }
    }
}
