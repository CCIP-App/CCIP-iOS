//
//  Feature.swift
//  OPass
//
//  Created by Brian Chang on 2023/7/30.
//

import SwiftUI

struct Feature: Hashable, Codable {
    let feature: FeatureType
    var icon: String?
    var iconData: Data?
    var title: LocalizedString
    var visibleRoles: [String]?
    var wifi: [Wifi]?
    var url: String?

    private enum CodingKeys: String, CodingKey {
        case feature
        case icon
        case iconData
        case title = "display_text"
        case visibleRoles = "visible_roles"
        case wifi
        case url
    }
}

enum FeatureType: String, Hashable, Codable {
    case fastpass, ticket, schedule, announcement, wifi, telegram, im, puzzle, venue, sponsors, staffs, webview
}

extension Feature: Identifiable {
    var id: Self { self }
}

extension Feature {
    @inline(__always)
    var isWeb: Bool {
        return feature == .im || feature == .puzzle || feature == .venue || feature == .sponsors || feature == .staffs || feature == .webview
    }

    @inline(__always)
    var color: Color {
        switch self.feature {
        case .fastpass: return .blue
        case .ticket: return .purple
        case .schedule: return .green
        case .announcement: return .orange
        case .wifi: return .brown
        case .telegram: return .init(red: 89/255, green: 196/255, blue: 189/255)
        case .im: return .init(red: 86/255, green: 89/255, blue: 207/255)
        case .puzzle: return .blue
        case .venue: return .init(red: 87/255, green: 172/255, blue: 225/255)
        case .sponsors: return .yellow
        case .staffs: return .gray
        case .webview: return .purple
        }
    }

    @inline(__always)
    var symbol: String {
        switch self.feature {
        case .fastpass: return "person"
        case .ticket: return "ticket"
        case .schedule: return "scroll"
        case .announcement: return "megaphone"
        case .wifi: return "wifi"
        case .telegram: return "paperplane"
        case .im: return "bubble.right"
        case .puzzle: return "puzzlepiece.extension"
        case .venue: return "map"
        case .sponsors: return "banknote"
        case .staffs: return "person.2"
        case .webview: return "shippingbox"
        }
    }

    @inline(__always)
    var iconImage: Image? {
        guard let iconData = iconData else { return nil }
        guard let uiImage = UIImage(data: iconData) else { return nil }
        return Image(uiImage: uiImage)
    }

    /// The feature's URL with its `{token}`, `{public_token}` and `{role}` placeholders filled in.
    func url(token: String?, role: String?) -> URL? {
        guard let url else { return nil }
        return URL(string: url.replacing(#/\{[^}]+\}/#) { match in
            switch match.output {
            case "{token}":
                return token ?? ""
            case "{public_token}":
                return token.map { Data($0.utf8).sha1() } ?? ""
            case "{role}":
                return role ?? ""
            default:
                return ""
            }
        })
    }
}
