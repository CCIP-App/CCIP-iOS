//
//  WiFiView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/5.
//  2026 OPass.
//

import SwiftUI

struct WiFiView: View {

    let feature: Feature
    @State private var didFailToJoin: Bool
    @State private var copiedNetwork: Wifi?
    @Environment(\.dismiss) private var dismiss

    init(feature: Feature, didFailToJoin: Bool = false) {
        self.feature = feature
        _didFailToJoin = State(initialValue: didFailToJoin)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(feature.wifi ?? [], id: \.self) { network in
                        row(network)
                    }
                } footer: {
                    if didFailToJoin {
                        Label(
                            "Couldn't join the network. Copy the password and join it in the Settings app.",
                            systemImage: "exclamationmark.triangle.fill"
                        )
                        .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(feature.title.localized())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.systemGroupedBackground))
        .trackScreen("WiFiView")
    }

    private func row(_ network: Wifi) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading) {
                Text(network.ssid)
                if network.password.isNotEmpty {
                    Text(network.password)
                        .foregroundStyle(.gray)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if network.password.isNotEmpty {
                SFButton("Copy Password", systemName: copiedNetwork == network ? "checkmark" : "square.on.square") {
                    UIPasteboard.general.string = network.password
                    copiedNetwork = network
                }
                .buttonStyle(.borderless)
            }

            Button("Join") {
                Task { didFailToJoin = !(await NEHotspot.join(network)) }
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
        }
    }
}
