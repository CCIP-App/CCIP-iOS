//
//  NEHotspot.swift
//  OPass
//
//  Created by 張智堯 on 2022/5/10.
//  2026 OPass.
//

import Foundation
import NetworkExtension
import OSLog

class NEHotspot {
    private static let logger = Logger(subsystem: "app.opass.ccip", category: "NEHotspot")

    /// Asks the system to join a network. Returns false if that isn't possible, so the user has to join it in Settings.
    static func join(_ wifi: Wifi) async -> Bool {
#if targetEnvironment(simulator)
        logger.debug("In Simulator, NEHotspot not working")
        return false
#else
        guard wifi.ssid.isNotEmpty else {
            logger.info("No SSID was set, bypass for NEHotspot association.")
            return false
        }
        logger.info("NEHotspot association with SSID: \(wifi.ssid).")
        let configuration = wifi.password.isEmpty
            ? NEHotspotConfiguration(ssid: wifi.ssid)
            : NEHotspotConfiguration(ssid: wifi.ssid, passphrase: wifi.password, isWEP: false)
        configuration.joinOnce = false
        configuration.lifeTimeInDays = 3
        do {
            try await NEHotspotConfigurationManager.shared.apply(configuration)
            return true
        } catch {
            logger.error("Error: \(error as NSError)")
            switch NEHotspotConfigurationError(rawValue: (error as NSError).code) {
            case .alreadyAssociated, .userDenied, .pending: return true  // Nothing the user has to fix
            default: return false
            }
        }
#endif
    }
}
