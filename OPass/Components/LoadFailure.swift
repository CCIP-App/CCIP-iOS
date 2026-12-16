//
//  LoadFailure.swift
//  OPass
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import SwiftUI

/// Why the content of a screen couldn't be loaded.
enum LoadFailure {
    /// The event service only answers on the event's own Wi-Fi.
    case forbidden
    case unknown

    init(_ error: Error) {
        if case APIManager.LoadError.forbidden = error { self = .forbidden } else { self = .unknown }
    }

    var title: LocalizedStringKey {
        switch self {
        case .forbidden: "Network Error"
        case .unknown: "Something Went Wrong"
        }
    }

    var message: LocalizedStringKey {
        switch self {
        case .forbidden: "Please connect to the Wi-Fi provided by event"
        case .unknown: "Check your network status or select a new event."
        }
    }

    var symbol: String {
        switch self {
        case .forbidden: "wifi.exclamationmark"
        case .unknown: "exclamationmark.triangle.fill"
        }
    }
}
