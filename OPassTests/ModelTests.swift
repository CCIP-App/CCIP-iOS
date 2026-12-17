//
//  ModelTests.swift
//  OPassTests
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import Foundation
import Testing
@testable import OPass

private func decode<T: Decodable>(_ json: String) throws -> T {
    let decoder = JSONDecoder()
    decoder.userInfo[.needTransform] = true
    return try decoder.decode(T.self, from: Data(json.utf8))
}

struct ScenarioTests {
    /// Section titles and the scenarios in them, for scenarios in the given order.
    func sections(_ ids: [String]) throws -> [(title: Substring, ids: [String])] {
        let scenarios: [Scenario] = try ids.enumerated().map { order, id in
            try decode("""
                {"id": "\(id)", "order": \(order), "display_text": {"zh-TW": "", "en-US": ""},
                 "available_time": 1806192000, "expire_time": 1806195600, "countdown": 0, "attr": {}}
                """)
        }
        return Scenario.transform(scenarios).map { ($0.key.prefix { $0 != "•" }, $0.value.map(\.id)) }
    }

    @Test func groupsDaysAndKits() throws {
        let sections = try sections(["day1checkin", "kit", "vipkit", "day1lunch", "day2checkin", "party"])
        #expect(sections.map(\.title) == ["day 1 ", "day 2 ", "kit", "party"])
        #expect(sections.map(\.ids) == [["day1checkin", "day1lunch"], ["day2checkin"], ["kit", "vipkit"], ["party"]])
    }

    @Test func daysStayInOrderBeforeOtherSections() throws {
        let sections = try sections(["kit", "party", "day1lunch", "day2lunch", "day10lunch"])
        #expect(sections.map(\.title) == ["day 1 ", "day 2 ", "day 10 ", "kit", "party"])
    }

    /// These IDs used to read past the end of the string.
    @Test(arguments: ["day", "day1", "day10", "today"])
    func shortDayIdsDoNotCrash(id: String) throws {
        #expect(try sections([id]).map(\.ids) == [[id]])
    }
}

struct ScenarioAvailabilityTests {
    func scenario(disabled: String? = nil) throws -> Scenario {
        try decode("""
            {"id": "kit", "order": 0, "display_text": {"zh-TW": "", "en-US": ""}, "disabled": \(disabled.map { "\"\($0)\"" } ?? "null"),
             "available_time": 1000, "expire_time": 2000, "countdown": 0, "attr": {}}
            """)
    }

    @Test(arguments: [(999, false), (1001, true), (1999, true), (2000, false)])
    func isAvailableBetweenItsTimes(time: Double, isAvailable: Bool) throws {
        #expect(try scenario().isAvailable(at: Date(timeIntervalSince1970: time)) == isAvailable)
    }

    @Test func disabledScenarioIsNeverAvailable() throws {
        #expect(!(try scenario(disabled: "reason").isAvailable(at: Date(timeIntervalSince1970: 1500))))
    }
}

struct AttendeeTests {
    @Test func missingObjectIdIsADecodingError() {
        #expect(throws: DecodingError.self) { try Oid.transform([:]) }
        #expect(throws: Never.self) { try Oid.transform(["$oid": "abc"]) }
    }
}

struct FeatureURLTests {
    func url(_ template: String, token: String? = "token", role: String? = "audience") throws -> String? {
        let feature: Feature = try decode("""
            {"feature": "webview", "display_text": {"en": "", "zh": ""}, "url": "\(template)"}
            """)
        return feature.url(token: token, role: role)?.absoluteString
    }

    @Test func fillsPlaceholders() throws {
        #expect(try url("https://a.b/?t={token}&p={public_token}&r={role}&x={unknown}")
            == "https://a.b/?t=token&p=ee977806d7286510da8b9a7492ba58e2484c0ecc&r=audience&x=")
        #expect(try url("https://a.b/?t={token}&r={role}", token: nil, role: nil) == "https://a.b/?t=&r=")
    }

    /// Replacing every occurrence at once used to invalidate the ranges of the remaining ones.
    @Test func fillsRepeatedPlaceholders() throws {
        #expect(try url("https://a.b/{token}?t={token}&u={token}", token: "x") == "https://a.b/x?t=x&u=x")
    }
}

struct LinkTests {
    @Test func parsesSignInLinks() throws {
        let link = SignInLink(try #require(URL(string: "https://opass.app/open/?event_id=SITCON_2027&token=abc")))
        #expect(link.eventId == "SITCON_2027")
        #expect(link.token == "abc")

        let wrapped = SignInLink(try #require(URL(
            string: "https://opass.page.link/?link=https%3A%2F%2Fopass.app%2Fopen%2F%3Fevent_id%3DSITCON_2027%26token%3Dabc&isi=1")))
        #expect(wrapped == link)

        #expect(SignInLink(try #require(URL(string: "https://opass.app"))).eventId == nil)
    }

    @Test func readsTokenFromQRCode() {
        #expect(SignInLink.token(fromQRCode: "0123abcd") == "0123abcd")
        #expect(SignInLink.token(fromQRCode: "https://opass.app/open/?event_id=SITCON_2027&token=0123abcd") == "0123abcd")
    }

    @Test(arguments: [
        ("https://www.youtube.com/watch?v=aB3-_x", "youtube://aB3-_x"),
        ("https://www.youtube.com/watch?t=5&v=aB3-_x", "youtube://aB3-_x"),
        ("https://www.youtube.com/v/aB3-_x", "youtube://aB3-_x"),
        ("https://youtu.be/aB3-_x?t=5", "youtube://aB3-_x"),
    ])
    func opensYouTubeVideosInApp(link: String, appURL: String) {
        #expect(URL(string: link)?.youtubeAppURL?.absoluteString == appURL)
    }

    @Test(arguments: ["https://slides.pages.dev/talk", "https://example.com/?v=1", "https://www.youtube.com/@sitcontw"])
    func leavesOtherLinksAlone(link: String) {
        #expect(URL(string: link)?.youtubeAppURL == nil)
    }
}
