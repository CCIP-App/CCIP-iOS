//
//  APIManager.swift
//  OPass
//
//  Created by secminhr on 2022/3/4.
//  2025 OPass.
//

import Foundation
import OSLog
import FirebaseAppCheck

private let logger = Logger(subsystem: "OPassData", category: "APIManager")

final class APIManager {
    public enum CCIPEndpoint {
        case events
        case config(String)
        case announcement(String, String?)
        case status(String, String)
        case use(String, String, String)
        case walletPass
        case any(String)

        var string: String {
            switch self {
            case .events:
                return "https://portal.opass.app/events/"
            case .config(let id):
                return "https://portal.opass.app/events/\(id)"
            case .announcement(let baseUrl, let token):
                return "\(baseUrl)/announcement?token=\(token ?? "")"
            case .status(let baseUrl, let token):
                return "\(baseUrl)/status?token=\(token)"
            case .use(let baseUrl, let scenario, let token):
                return "\(baseUrl)/use/\(scenario)?token=\(token)"
            case .walletPass:
                return "https://opass-wallet.brianchang928.workers.dev/pass"
            case .any(let url):
                return url
            }
        }

        var url: URL? { return URL(string: self.string) }
    }

    public enum LoadError: Error, LocalizedError {
        case invalidURL(CCIPEndpoint)
        case fetchFailed(Error)
        case decodeFailed(Error)
        case missingURL(Feature)
        case incorrectFeature(FeatureType)
        case forbidden
        case invalidToken

        public var errorDescription: String? {
            switch self {
            case .invalidURL(let url):
                return "Invalid URL with \(url.string)"
            case .fetchFailed(let error):
                return "Fetch failed with \(error.localizedDescription)"
            case .decodeFailed(let error):
                return "Decode failed with \(error.localizedDescription)"
            case .missingURL(let feature):
                return "Missing URL in: \(feature.feature.rawValue)"
            case .incorrectFeature(let feature):
                return "Incorrect Feature for: \(feature)"
            case .forbidden:
                return "Http 403 Forbidden"
            case .invalidToken:
                return "Invalid token"
            }
        }
    }
}

extension APIManager {
    // MARK: - OPass
    public static func fetchEvents(reload: Bool = false) async throws -> [Event] {
        return try await fetch(from: .events, reload: reload)
    }

    public static func fetchConfig(for event: String, reload: Bool = false) async throws -> EventConfig {
        return try await fetch(from: .config(event), reload: reload)
    }

    // MARK: - Event
    public static func fetchAttendee(
        from feature: Feature,
        token: String,
        scenario: String? = nil,
        reload: Bool = false
    ) async throws -> Attendee {
        guard feature.feature == .fastpass else {
            logger.critical("Can't find correct fastpass feature")
            throw LoadError.incorrectFeature(.fastpass)
        }
        guard let url = feature.url else {
            logger.error("Missing URL in feature: \(feature.feature.rawValue)")
            throw LoadError.missingURL(feature)
        }
        return try await fetch(from: scenario == nil ? .status(url, token) : .use(url, scenario!, token), reload: reload)
    }

    public static func fetchSchedule(
        from feature: Feature,
        reload: Bool = false
    ) async throws -> Schedule {
        guard feature.feature == .schedule else {
            logger.critical("Can't find correct schedule feature")
            throw LoadError.incorrectFeature(.schedule)
        }
        guard let url = feature.url else {
            logger.error("Missing URL in feature: \(feature.feature.rawValue)")
            throw LoadError.missingURL(feature)
        }
        return try await fetch(from: .any(url), reload: reload)
    }

    public static func fetchAnnouncements(
        from feature: Feature,
        token: String? = nil,
        reload: Bool = false
    ) async throws -> [Announcement] {
        guard feature.feature == .announcement else {
            logger.critical("Can't find correct announcement feature")
            throw LoadError.incorrectFeature(.announcement)
        }
        guard let url = feature.url?.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else {
            logger.error("Missing URL in feature: \(feature.feature.rawValue)")
            throw LoadError.missingURL(feature)
        }
        return try await fetch(from: .announcement(url, token), reload: reload)
    }

    // MARK: - Wallet
    /// Asks the OPass wallet service to sign the attendee's ticket as an Apple Wallet pass.
    /// The App Check token proves the request comes from this app and build by OPass.
    public static func fetchWalletPass(eventId: String, token: String) async throws -> Data {
        let endpoint = CCIPEndpoint.walletPass
        guard let url = endpoint.url else {
            logger.error("Invalid URL: \(endpoint.string)")
            throw LoadError.invalidURL(endpoint)
        }
        do {
            let appCheckToken = try await AppCheck.appCheck().token(forcingRefresh: false).token
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(appCheckToken, forHTTPHeaderField: "X-Firebase-AppCheck")
            request.httpBody = try JSONEncoder().encode(["eventId": eventId, "token": token])
            let (data, response) = try await URLSession.shared.data(for: request)
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard statusCode == 200 else {
                logger.warning("Wallet pass request failed with \(statusCode): \(String(decoding: data, as: UTF8.self))")
                throw LoadError.fetchFailed(URLError(.badServerResponse))
            }
            return data
        } catch let error as LoadError {
            throw error
        } catch {
            logger.error("Fetch wallet pass failed with: \(error.localizedDescription)")
            throw LoadError.fetchFailed(error)
        }
    }

    // MARK: - Data
    public static func fetchData(from endpoint: String) async throws -> Data {
        guard
            let endpoint = endpoint.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
            let url = URL(string: endpoint)
        else {
            logger.error("Invalid URL: \(endpoint)")
            throw LoadError.invalidURL(.any(endpoint))
        }
        let (data, response) = try await URLSession.shared.data(from: url)
        if let response = response as? HTTPURLResponse, !(200..<300).contains(response.statusCode) {
            logger.warning("Http \(response.statusCode) with url: \(endpoint)")
            throw LoadError.fetchFailed(URLError(.badServerResponse)) // An error page must not replace a cached image
        }
        return data
    }

    // MARK: - Private
    private static func fetch<T: Decodable>(from endpoint: CCIPEndpoint, reload: Bool = false) async throws -> T {
        guard let url = endpoint.url else {
            logger.error("Invalid URL: \(endpoint.string)")
            throw LoadError.invalidURL(endpoint)
        }
        do {
            let urlRequest = URLRequest(
                url: url,
                cachePolicy: reload ? .reloadIgnoringLocalCacheData : .useProtocolCachePolicy)
            let (data, response) = try await URLSession.shared.data(for: urlRequest)
            if let response = response as? HTTPURLResponse {
                switch response.statusCode {
                case 400 where (try? JSONDecoder().decode([String: String].self, from: data))?["message"] == "invalid token":
                    logger.warning("Invalid token")
                    throw LoadError.invalidToken
                case 403:
                    logger.warning("Http 403 Forbidden with url: \(endpoint.string)")
                    throw LoadError.forbidden
                default:
                    break
                }
            }
            let decoder = JSONDecoder()
            decoder.userInfo[.needTransform] = true
            return try decoder.decode(T.self, from: data)
        } catch let error as LoadError {
            throw error
        } catch where error is DecodingError {
            logger.error("Decode failed with: \(error.localizedDescription), url: \(endpoint.string)")
            throw LoadError.decodeFailed(error)
        } catch {
            logger.error("Fetch failed with: \(error.localizedDescription), url: \(endpoint.string)")
            throw LoadError.fetchFailed(error)
        }
    }
}
