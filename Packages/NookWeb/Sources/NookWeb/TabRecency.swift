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
    /// The entry goes in front of the selected tab: `TabsController.recentItems` reverses this
    /// list, so that leaves the new tab right behind the current one on the card, which is where
    /// the first Control-Tab lands. With no selected tab in the list (or none at all) the opener
    /// anchors it instead, else it simply becomes the newest entry. A tab already listed moves
    /// rather than appearing twice. The list keeps its newest `limit` entries and always keeps
    /// `id`: trimming happens first, so a tight limit cannot drop the tab just recorded.
    public static func recording(
        _ id: UUID,
        openedFrom opener: UUID? = nil,
        selected: UUID? = nil,
        in recent: [UUID],
        limit: Int
    ) -> [UUID] {
        var order = Array(recent.filter { $0 != id }.suffix(max(limit - 1, 0)))
        let anchor = selected.flatMap { order.lastIndex(of: $0) }
            ?? opener.flatMap { order.lastIndex(of: $0) }
        order.insert(id, at: min(anchor ?? order.endIndex, order.endIndex))
        return order
    }
}
