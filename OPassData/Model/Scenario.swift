//
//  Scenario.swift
//  OPass
//
//  Created by Brian Chang on 2023/7/30.
//

import Foundation
import SwiftDate
import OrderedCollections

struct Scenario: Hashable, Codable, Identifiable {
    var id: String
    var order: Int
    var title: LocalizedCodeString
    var disabled: String?
    @Transform<IntToDate> var available: DateInRegion
    @Transform<IntToDate> var expire: DateInRegion
    var countdown: Int
    var attributes: Dictionary<String, String>
    var used: DateInRegion?

    private enum CodingKeys: String, CodingKey {
        case id
        case order
        case title = "display_text"
        case disabled
        case available = "available_time"
        case expire = "expire_time"
        case countdown
        case attributes = "attr"
        case used
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.order = try container.decode(Int.self, forKey: .order)
        self.title = try container.decode(LocalizedCodeString.self, forKey: .title)
        self.disabled = try container.decodeIfPresent(String.self, forKey: .disabled)
        self._available = try container.decode(Transform<IntToDate>.self, forKey: .available)
        self._expire = try container.decode(Transform<IntToDate>.self, forKey: .expire)
        self.countdown = try container.decode(Int.self, forKey: .countdown)
        self.attributes = try container.decode([String : String].self, forKey: .attributes)
        if let used = try? container.decode(Int.self, forKey: .used) {
            self.used = .init(seconds: .init(used), region: .current)
        } else if let used = try? container.decode(DateInRegion.self, forKey: .used) {
            self.used = used
        } else { self.used = nil }
    }
}

extension Scenario {
    @inline(__always)
    var symbol: String {
        switch id {
        case _ where id.contains("breakfast") || id.contains("lunch") || id.contains("dinner"):
            return "takeoutbag.and.cup.and.straw"
        case _ where id.contains("checkin") || id.contains("checkout"):
            return "pencil"
        case _ where id.contains("vipkit"):
            return "gift"
        case _ where id.contains("kit"):
            return "bag"
        default:
            return "squareshape.squareshape.dashed"
        }
    }
}

extension Scenario {
    /// Whether the scenario was used moments ago and its countdown is still running.
    var isCountingDown: Bool {
        guard let used else { return false }
        return Date().timeIntervalSince(used.date) < Double(countdown)
    }

    func isAvailable(at date: Date) -> Bool {
        return disabled == nil && available.date < date && date < expire.date
    }

    /// The day number in IDs such as `day1checkin`.
    private var day: Substring? {
        return id.prefixMatch(of: #/day[ _-]?(\d+)/#)?.output.1
    }

    /// Scenarios of the same day, and all kinds of kits, are listed together.
    private var section: String {
        if let day { return "day \(day) • \(available.month)/\(available.day)" }
        return id.contains("kit") ? "kit" : id
    }
}

extension Scenario: TransformFunction {
    /// Groups the scenarios into sections, the days first and everything else after them.
    static func transform(_ scenarios: [Scenario]) -> OrderedDictionary<String, [Scenario]> {
        let scenarios = scenarios.sorted { $0.order < $1.order }
        return OrderedDictionary(
            grouping: scenarios.filter { $0.day != nil } + scenarios.filter { $0.day == nil },
            by: \.section
        )
    }
}
