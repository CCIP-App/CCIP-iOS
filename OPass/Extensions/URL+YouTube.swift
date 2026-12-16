//
//  URL+YouTube.swift
//  OPass
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import Foundation

extension URL {
    /// Opens the video of a YouTube link in the YouTube app, or nil for any other link.
    var youtubeAppURL: URL? {
        guard let host = host()?.lowercased() else { return nil }
        let videoId: String?
        if host == "youtu.be" {
            videoId = pathComponents.dropFirst().first
        } else if host == "youtube.com" || host.hasSuffix(".youtube.com") {
            let queryItems = URLComponents(url: self, resolvingAgainstBaseURL: false)?.queryItems
            videoId = queryItems?.first { $0.name == "v" }?.value
                ?? (pathComponents.dropFirst().first == "v" ? pathComponents.dropFirst(2).first : nil)
        } else {
            videoId = nil
        }
        return videoId.flatMap { URL(string: "youtube://\($0)") }
    }
}
