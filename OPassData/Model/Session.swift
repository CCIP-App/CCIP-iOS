//
//  Session.swift
//  OPass
//
//  Created by Brian Chang on 2023/7/29.
//  2025 OPass.
//

import Foundation
import OrderedCollections
import SwiftDate

struct Session: Hashable, Codable, Identifiable, Localizable {
    var id: String
    var type: String?
    var room: String
    var broadcast: [String]?
    @Transform<StringToDate> var start: DateInRegion
    @Transform<StringToDate> var end: DateInRegion
    var co_write: String?
    var qa: String?
    var slide: String?
    var live: String?
    var record: String?
    var language: String?
    var uri: String?
    var zh: SessionDetail
    var en: SessionDetail
    var speakers: [String]
    var tags: [String]
}

struct SessionDetail: Hashable, Codable {
    var title: String
    var description: String
}

extension Session: TransformFunction {
    static func transform(_ sessions: [Session]) -> [OrderedDictionary<DateInRegion, [Session]>] {
        return Dictionary(grouping: sessions) { $0.start.dateTruncated(from: .hour)! }
            .sorted { $0.key < $1.key }
            .map { $0.value.sorted { $0.start < $1.start } }
            .map { OrderedDictionary(grouping: $0, by: \.start) }
            .map { $0.mapValues { $0.sorted { $0.end < $1.end } } }
    }
}

extension Session {
    func isOngoing(at date: Date) -> Bool {
        return start.date <= date && date < end.date
    }

    func hasEnded(at date: Date) -> Bool {
        return end.date <= date
    }
}

extension OrderedDictionary<DateInRegion, [Session]> {
    /// The start of the sessions that started last, or nil before the first and after the last session of the day.
    func currentStart(at date: Date) -> DateInRegion? {
        guard values.contains(where: { $0.contains { !$0.hasEnded(at: date) } }) else { return nil }
        return keys.last { $0.date <= date }
    }
}
