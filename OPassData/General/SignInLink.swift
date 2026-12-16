//
//  SignInLink.swift
//  OPass
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import Foundation

/// A link that selects an event and signs in with a token, e.g. `https://opass.app/open/?event_id=…&token=…`.
struct SignInLink: Equatable {
    let eventId: String?
    let token: String?

    init(_ url: URL) {
        var items = Self.queryItems(of: url)
        // Dynamic links wrap the actual link in their `link` parameter.
        if let link = items["link"], let wrapped = URL(string: link.removingPercentEncoding ?? link) {
            items = Self.queryItems(of: wrapped)
        }
        eventId = items["event_id"]
        token = items["token"]
    }

    /// The token in a scanned QR code, which holds either a sign-in link or the bare token.
    static func token(fromQRCode content: String) -> String {
        return URL(string: content).flatMap { SignInLink($0).token } ?? content
    }

    private static func queryItems(of url: URL) -> [String: String] {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.compactMap { item in item.value.map { (item.name, $0) } }) { first, _ in first }
    }
}
