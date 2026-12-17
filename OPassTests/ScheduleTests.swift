//
//  ScheduleTests.swift
//  OPassTests
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import Foundation
import OrderedCollections
import Testing
import UserNotifications
@testable import OPass

private func makeSession(id: String = "a", start: Date = .now + 3600, type: String? = "talk") throws -> Session {
    let formatter = ISO8601DateFormatter()
    let json = """
        {"id": "\(id)", "room": "R0", \(type.map { "\"type\": \"\($0)\"," } ?? "")
         "start": "\(formatter.string(from: start))", "end": "\(formatter.string(from: start + 1800))",
         "zh": {"title": "議程", "description": ""}, "en": {"title": "Session", "description": ""},
         "speakers": ["alice", "bob"], "tags": ["swift"]}
        """
    let decoder = JSONDecoder()
    decoder.userInfo[.needTransform] = true
    return try decoder.decode(Session.self, from: Data(json.utf8))
}

struct ScheduleFilterTests {
    @Test func emptyFilterMatchesEverything() throws {
        let filter = ScheduleFilter()
        #expect(filter.isEmpty)
        #expect(filter.matches(try makeSession(type: nil), isLiked: false))
    }

    @Test func matchesAnyValueOfEveryOption() throws {
        var filter = ScheduleFilter()
        filter.toggle("bob", of: .speaker)
        filter.toggle("carol", of: .speaker)
        #expect(filter.matches(try makeSession(), isLiked: false))

        filter.toggle("R1", of: .room)
        #expect(!filter.matches(try makeSession(), isLiked: false))
    }

    @Test func togglingTwiceClearsTheFilter() {
        var filter = ScheduleFilter()
        filter.toggle("swift", of: .tag)
        #expect(!filter.isEmpty)
        filter.toggle("swift", of: .tag)
        #expect(filter.isEmpty)
    }

    @Test func sessionsWithoutTypeDoNotMatchATypeFilter() throws {
        var filter = ScheduleFilter()
        filter.toggle("talk", of: .type)
        #expect(filter.matches(try makeSession(), isLiked: false))
        #expect(!filter.matches(try makeSession(type: nil), isLiked: false))
    }

    @Test func likedFilterKeepsFavorites() throws {
        var filter = ScheduleFilter()
        filter.liked = true
        #expect(filter.matches(try makeSession(), isLiked: true))
        #expect(!filter.matches(try makeSession(), isLiked: false))
    }
}

struct ReminderTests {
    @Test func remindsFiveMinutesBeforeTheSession() throws {
        let start = Date(timeIntervalSince1970: (Date.now.timeIntervalSince1970 + 86400).rounded())
        let request = try #require(EventStore(.mock()).reminderRequest(for: makeSession(id: "abc", start: start)))
        let trigger = try #require(request.trigger as? UNCalendarNotificationTrigger)
        #expect(request.identifier == "abc")
        #expect(trigger.nextTriggerDate() == start - 300)
    }

    @Test func pastSessionsHaveNoReminder() throws {
        #expect(EventStore(.mock()).reminderRequest(for: try makeSession(start: .now - 3600)) == nil)
        #expect(EventStore(.mock()).reminderRequest(for: try makeSession(start: .now + 60)) == nil)
    }
}

struct SessionTimeTests {
    let start = Date(timeIntervalSince1970: 1_806_192_000)

    @Test func isOngoingFromStartToEnd() throws {
        let session = try makeSession(start: start)  // Lasts half an hour
        #expect(!session.isOngoing(at: start - 1))
        #expect(session.isOngoing(at: start))
        #expect(!session.hasEnded(at: start + 1799))
        #expect(session.hasEnded(at: start + 1800))
        #expect(!session.isOngoing(at: start + 1800))
    }

    @Test func findsTheSessionsThatStartedLast() throws {
        let sessions = try OrderedDictionary(grouping: [0, 3600, 7200].map {
            try makeSession(id: "\($0)", start: start + $0)
        }, by: \.start)
        #expect(sessions.currentStart(at: start - 1) == nil)
        #expect(sessions.currentStart(at: start + 60)?.date == start)
        #expect(sessions.currentStart(at: start + 2400)?.date == start)  // Between two sessions
        #expect(sessions.currentStart(at: start + 3600)?.date == start + 3600)
        #expect(sessions.currentStart(at: start + 7200 + 1800) == nil)  // The day is over
    }
}
