//
//  ScheduleFilter.swift
//  OPass
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import OrderedCollections

struct ScheduleFilter: Hashable {
    /// A property of the sessions to filter by. Sessions match if they have any of the selected values.
    enum Option: CaseIterable, Identifiable {
        case speaker
        case type
        case room
        case tag

        var id: Self { self }
    }

    var liked = false
    private var selections: [Option: Set<String>] = [:]

    var isEmpty: Bool {
        return !liked && selections.values.allSatisfy(\.isEmpty)
    }

    subscript(option: Option) -> Set<String> {
        get { selections[option] ?? [] }
        set { selections[option] = newValue }
    }

    mutating func toggle(_ id: String, of option: Option) {
        if self[option].contains(id) { self[option].remove(id) } else { self[option].insert(id) }
    }

    func matches(_ session: Session, isLiked: Bool) -> Bool {
        if liked && !isLiked { return false }
        return Option.allCases.allSatisfy { option in
            self[option].isEmpty || !self[option].isDisjoint(with: option.ids(of: session))
        }
    }
}

extension ScheduleFilter.Option {
    /// The speakers, type, room or tags of a session.
    fileprivate func ids(of session: Session) -> [String] {
        switch self {
        case .speaker: return session.speakers
        case .type: return session.type.map { [$0] } ?? []
        case .room: return [session.room]
        case .tag: return session.tags
        }
    }

    /// Everything that can be selected for this option, with its localized name.
    func choices(in schedule: Schedule) -> [(id: String, name: String)] {
        switch self {
        case .speaker: return schedule.speakers.map { ($0.key, $0.value.localized().name) }
        case .type: return schedule.types.map { ($0.key, $0.value.localized().name) }
        case .room: return schedule.rooms.map { ($0.key, $0.value.localized().name) }
        case .tag: return schedule.tags.map { ($0.key, $0.value.localized().name) }
        }
    }
}
