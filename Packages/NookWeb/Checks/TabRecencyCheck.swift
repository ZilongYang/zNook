// Licensed under GPL-3.0. See LICENSE.
//
//  TabRecencyCheck.swift
//
//    swiftc Packages/NookWeb/Sources/NookWeb/TabRecency.swift \
//           Packages/NookWeb/Checks/TabRecencyCheck.swift -o /tmp/tabrecency-check && /tmp/tabrecency-check
//

import Foundation

@main
struct TabRecencyCheck {
    static func main() {
        let a = UUID(), b = UUID(), c = UUID(), d = UUID()
        // A window's recent list is oldest first, the selected tab last.
        let recent = [a, b, c]

        // The open goes in front of the selection. `recentItems` reverses the list, so on the
        // Control-Tab card the new tab sits right behind the current one: the first press lands on it.
        var after = TabRecency.recording(d, openedFrom: c, selected: c, in: recent, limit: 30)
        precondition(after == [a, b, d, c])
        precondition(after.reversed().prefix(2) == [c, d], "Control-Tab opens on the new tab")

        // A run of background opens keeps its open order on the card: the current tab, then the
        // first open, the second, the third. (Each one used to go right in front of the selection,
        // so the card listed the newest open first.)
        let first = UUID(), second = UUID(), third = UUID()
        var pending = Set<UUID>()
        var list = TabRecency.recording(first, openedFrom: c, selected: c, pending: pending, in: recent, limit: 30)
        pending.formUnion([first]); pending.formIntersection(list)
        list = TabRecency.recording(second, openedFrom: c, selected: c, pending: pending, in: list, limit: 30)
        pending.formUnion([second]); pending.formIntersection(list)
        precondition(Array(list.reversed()) == [c, first, second, b, a], "background opens in open order")
        list = TabRecency.recording(third, openedFrom: c, selected: c, pending: pending, in: list, limit: 30)
        pending.formUnion([third]); pending.formIntersection(list)
        precondition(Array(list.reversed()) == [c, first, second, third, b, a])

        // Showing one of the waiting tabs takes it out of the run; a background open from it then
        // sits right behind it again, and the ones still waiting keep their order.
        pending.remove(first)
        list.removeAll { $0 == first }
        list.append(first)
        let fourth = UUID()
        list = TabRecency.recording(fourth, openedFrom: first, selected: first, pending: pending, in: list, limit: 30)
        let card = Array(list.reversed())
        precondition(card.prefix(3) == [first, fourth, c], "the new open is one Control-Tab away")
        precondition(Array(card.dropFirst(3).prefix(2)) == [second, third], "waiting opens keep their order")

        // Nothing selected (an empty space): it simply becomes the newest entry.
        after = TabRecency.recording(d, selected: nil, in: recent, limit: 30)
        precondition(after == [a, b, c, d])

        // A selection the list does not know yet falls back to the opener.
        after = TabRecency.recording(d, openedFrom: b, selected: c, in: [a, b], limit: 30)
        precondition(after == [a, d, b])

        // The opener fallback also keeps waiting opens in open order.
        after = TabRecency.recording(second, openedFrom: b, selected: c, pending: [first], in: [a, first, b], limit: 30)
        precondition(Array(after.reversed()) == [b, first, second, a])

        // A tab already listed moves; it is never recorded twice.
        after = TabRecency.recording(a, selected: c, in: recent, limit: 30)
        precondition(after == [b, a, c])

        // Only the newest entries survive the limit.
        let many = (0..<5).map { _ in UUID() }
        after = TabRecency.recording(d, selected: many[4], in: many, limit: 3)
        precondition(after == [many[3], d, many[4]], "trimmed to the newest 3")

        // With waiting background opens, trimming drops old history first, then the oldest open,
        // so the current tab and the most recently opened tabs stay on the card.
        var tight = [a, b, c]
        var tightPending = Set<UUID>()
        tight = TabRecency.recording(first, openedFrom: c, selected: c, pending: tightPending, in: tight, limit: 3)
        tightPending.formUnion([first]); tightPending.formIntersection(tight)
        precondition(Array(tight.reversed()) == [c, first, b])
        tight = TabRecency.recording(second, openedFrom: c, selected: c, pending: tightPending, in: tight, limit: 3)
        tightPending.formUnion([second]); tightPending.formIntersection(tight)
        precondition(Array(tight.reversed()) == [c, first, second])
        tight = TabRecency.recording(third, openedFrom: c, selected: c, pending: tightPending, in: tight, limit: 3)
        tightPending.formUnion([third]); tightPending.formIntersection(tight)
        precondition(Array(tight.reversed()) == [c, second, third], "oldest open goes first")

        // A zero limit still keeps the tab that was just opened.
        after = TabRecency.recording(d, selected: c, in: recent, limit: 0)
        precondition(after == [d])

        // Background opens keep their run: showing a tab marks it visited without losing its
        // place, and closing it hands selection to the next waiting open in open order.
        var opens = TabRecency.BackgroundOpens()
        let space = UUID()
        opens.record(first, anchoredAt: c)
        opens.record(second, anchoredAt: c)
        precondition(opens.pending(anchoredAt: c) == [first, second])
        precondition(opens.closing(c) == first, "closing the anchor lands on its first waiting open")
        precondition(opens.closing(first) == second, "closing the first open continues to the second")
        opens.visit(first)
        precondition(opens.pending(anchoredAt: c) == [second])
        precondition(opens.closing(first) == second, "a shown tab still continues its run")
        opens.visit(second)
        precondition(opens.closing(first) == nil, "no waiting open after both were shown")
        precondition(opens.closing(second) == nil)
        opens.remove([first, second])
        precondition(opens.isEmpty)

        // Excluding the tabs being closed in the same action skips them.
        opens.record(first, anchoredAt: c)
        opens.record(second, anchoredAt: c)
        precondition(opens.closing(first, excluding: [second]) == nil)
        // A tab's own waiting opens come before the next open in the run it came from.
        opens.visit(first)
        opens.record(fourth, anchoredAt: first)
        precondition(opens.closing(first) == fourth, "opens from the closed tab are next")
        precondition(opens.closing(fourth) == nil)

        // The whole flow with the recent list: T, middle-click L1 and L2, Control-Tab to L1,
        // close L1 lands on L2; closing L2 then returns to T.
        var simRecent = [c]
        var simOpens = TabRecency.BackgroundOpens()
        func recordOpen(_ id: UUID, selected: UUID?) {
            let pending = simOpens.pending(anchoredAt: selected ?? space)
            simRecent = TabRecency.recording(id, openedFrom: selected, selected: selected, pending: pending, in: simRecent, limit: 30)
            simOpens.record(id, anchoredAt: selected ?? space)
        }
        func show(_ id: UUID) {
            simRecent.removeAll { $0 == id }
            simRecent.append(id)
            simOpens.visit(id)
        }
        func closeShown() -> UUID? {
            guard let shown = simRecent.last else { return nil }
            let preferred = simOpens.closing(shown)
            simRecent.removeAll { $0 == shown }
            simOpens.remove(shown)
            if let preferred {
                show(preferred)
                return preferred
            }
            guard let fallback = simRecent.last else { return nil }
            show(fallback)
            return fallback
        }
        recordOpen(first, selected: c)
        recordOpen(second, selected: c)
        precondition(Array(simRecent.reversed()) == [c, first, second], "card: T, L1, L2")
        show(first)
        precondition(Array(simRecent.reversed()) == [first, c, second])
        precondition(closeShown() == second, "closing L1 lands on L2")
        precondition(Array(simRecent.reversed()) == [second, c])
        precondition(closeShown() == c, "closing L2 returns to T")
        precondition(Array(simRecent.reversed()) == [c])

        // An open from a shown tab sits right behind it and is taken when that tab closes.
        simRecent = [c]
        simOpens = TabRecency.BackgroundOpens()
        recordOpen(first, selected: c)
        recordOpen(second, selected: c)
        show(first)
        recordOpen(fourth, selected: first)
        precondition(Array(simRecent.reversed()) == [first, fourth, c, second])
        precondition(closeShown() == fourth, "closing L1 goes to its own new open")
        precondition(Array(simRecent.reversed()) == [fourth, c, second])
        precondition(closeShown() == c, "then back to T, with L2 still waiting behind it")

        // Closing several tabs at once never picks another tab in the same group.
        simRecent = [c]
        simOpens = TabRecency.BackgroundOpens()
        recordOpen(first, selected: c)
        recordOpen(second, selected: c)
        show(first)
        precondition(simOpens.closing(first, excluding: [first, second]) == nil)

        // Restored tabs: the saved selection leads the Control-Tab card and every other restored
        // tab follows in sidebar order, so Control-Tab reaches all of them (not only the tab the
        // window restored onto).
        let restored = (0..<4).map { _ in UUID() }
        var restoredRecent = TabRecency.restoring(selected: restored[2], tabs: restored, limit: 30)
        precondition(Array(restoredRecent.reversed()) == [restored[2], restored[0], restored[1], restored[3]],
                     "Control-Tab reaches every restored tab in sidebar order")
        precondition(restoredRecent.last == restored[2], "the restored selection stays newest")

        restoredRecent = TabRecency.restoring(selected: restored[3], tabs: restored, limit: 30)
        precondition(Array(restoredRecent.reversed()) == [restored[3], restored[0], restored[1], restored[2]])

        // The saved selection can also be a favorite or pinned tab outside the tabs-section list;
        // it still leads the card, with the restored tabs behind it.
        let favorite = UUID()
        restoredRecent = TabRecency.restoring(selected: favorite, tabs: restored, limit: 30)
        precondition(Array(restoredRecent.reversed()) == [favorite, restored[0], restored[1], restored[2], restored[3]])

        // A restored space with no saved selection lists its tabs in sidebar order.
        restoredRecent = TabRecency.restoring(selected: nil, tabs: restored, limit: 30)
        precondition(Array(restoredRecent.reversed()) == restored)

        // The limit keeps the restored selection and the first sidebar-order tabs.
        restoredRecent = TabRecency.restoring(selected: restored[2], tabs: restored, limit: 2)
        precondition(Array(restoredRecent.reversed()) == [restored[2], restored[0]])
        restoredRecent = TabRecency.restoring(selected: restored[2], tabs: restored, limit: 0)
        precondition(Array(restoredRecent.reversed()) == [restored[2]], "a tight limit still keeps the selection")

        // A new background open from a restored tab still sits one Control-Tab away, with the
        // restored tabs behind it (item 19's order is untouched).
        restoredRecent = TabRecency.restoring(selected: restored[1], tabs: restored, limit: 30)
        let newOpen = UUID()
        restoredRecent = TabRecency.recording(
            newOpen, openedFrom: restored[1], selected: restored[1], pending: [], in: restoredRecent, limit: 30)
        precondition(Array(restoredRecent.reversed()) == [restored[1], newOpen, restored[0], restored[2], restored[3]])

        print("TabRecencyCheck passed")
    }
}
