//
//  WiFiView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/6.
//  2025 OPass.
//

import SwiftUI

struct WiFiView: View {

    let feature: Feature
    @Environment(\.dismiss) var dismiss

    var body: some View {
        NavigationStack {
            VStack {
                if let wifi = feature.wifi {
                    Form {
                        ForEach(wifi, id: \.self) { wifiDetail in
                            Button {
                                NEHotspot.ConnectWiFi(SSID: wifiDetail.ssid, withPass: wifiDetail.password)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(wifiDetail.ssid)
                                            .foregroundStyle(Color.primary)
                                        Text(wifiDetail.password)
                                            .foregroundColor(.gray)
                                            .font(.footnote)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").foregroundColor(.gray)
                                }
                            }
                        }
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
        .trackScreen("WiFiView")
    }
}
