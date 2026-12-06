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

        // Nothing selected (an empty space): it simply becomes the newest entry.
        after = TabRecency.recording(d, selected: nil, in: recent, limit: 30)
        precondition(after == [a, b, c, d])

        // A selection the list does not know yet falls back to the opener.
        after = TabRecency.recording(d, openedFrom: b, selected: c, in: [a, b], limit: 30)
        precondition(after == [a, d, b])

        // A tab already listed moves; it is never recorded twice.
        after = TabRecency.recording(a, selected: c, in: recent, limit: 30)
        precondition(after == [b, a, c])

        // Only the newest entries survive the limit.
        let many = (0..<5).map { _ in UUID() }
        after = TabRecency.recording(d, selected: many[4], in: many, limit: 3)
        precondition(after == [many[3], d, many[4]], "trimmed to the newest 3")

        // A zero limit still keeps the tab that was just opened.
        after = TabRecency.recording(d, selected: c, in: recent, limit: 0)
        precondition(after == [d])

        print("TabRecencyCheck passed")
    }
}
