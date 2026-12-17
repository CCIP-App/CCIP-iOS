//
//  Array+Extension.swift
//  OPass
//
//  Created by secminhr on 2022/4/23.
//  2025 OPass.
//

import Foundation

extension Array: @retroactive RawRepresentable where Element == String {
    public init?(rawValue: String) {
        guard let json = rawValue.data(using: .utf8),
              let dictionary = try? JSONDecoder().decode([String].self, from: json)  else {
            return nil
        }
        self = dictionary
    }

    public var rawValue: String {
        guard let json = try? JSONEncoder().encode(self),
              let jsonString = String(data: json, encoding: .utf8) else {
            return "[]"
        }
        return jsonString
    }
}

extension [String] {
    /// The items joined by the separator of the app's language.
    var localizedList: String {
        return joined(separator: Bundle.main.preferredLocalizations.first == "zh-Hant" ? "、" : ", ")
    }
}
