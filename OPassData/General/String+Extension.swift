//
//  String+Extension.swift
//  OPass
//
//  Created by Brian Chang on 2023/7/31.
//

import Foundation

extension String {
    @inline(__always)
    func trimmed() -> String {
        return self.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)
    }

    /// The whitespace-separated words of a search query.
    var searchTerms: [String] {
        return self.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    @inline(__always)
    func capitalizingFirstLetter() -> String {
        return prefix(1).capitalized + dropFirst()
    }
}
