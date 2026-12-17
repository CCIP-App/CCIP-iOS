//
//  EventView.swift
//  OPass
//
//  Created by Brian Chang on 2023/8/8.
//  2026 OPass.
//

import SwiftUI

struct EventView: View {
    @EnvironmentObject private var store: OPassStore
    @EnvironmentObject private var event: EventStore
    @EnvironmentObject private var router: Router
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var wifiFeature: Feature?

    // MARK: - Views
    var body: some View {
        Form {
            eventLogo
                .frame(height: UIScreen.main.bounds.width * 0.3)
                .listRowBackground(Image(.appGradientBackground).resizable().brightness(0.1))

            Section { featureGrid }
                .listRowInsets(.init(top: 0, leading: 0, bottom: 0, trailing: 0))
                .listRowBackground(Color.sectionBackground)
        }
        .navigationDestination(for: FeatureDestinations.self) { $0.view }
        .navigationBarTitleDisplayMode(.inline)
        .scrollContentBackground(.hidden)
        .background(.sectionBackground)
        .toolbar { toolbar }
        .sheet(item: $wifiFeature) { feature in
            // A single network is joined right away, so its sheet only appears after that failed.
            WiFiView(feature: feature, didFailToJoin: feature.wifi?.count == 1)
        }
        .contentMargins(.top, 10)
        .trackScreen("EventView")
    }

    @ViewBuilder
    private var eventLogo: some View {
        HStack {
            Spacer()
            if let image = store.eventLogo {
                image
                    .renderingMode(.original)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else if let logo = event.logo {
                logo
                    .renderingMode(.original)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Text(event.config.title.localized())
                    .font(.system(.largeTitle, design: .rounded))
                    .fontWeight(.medium)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.white)
            }
            Spacer()
        }
    }

    /// Large text gets fewer columns, or a list, so that titles aren't broken in the middle of a word.
    @ViewBuilder
    private var featureGrid: some View {
        if dynamicTypeSize > .xLarge {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(event.availableFeatures, id: \.self) { feature in
                    Button { featureAction(of: feature) } label: {
                        HStack(spacing: 16) {
                            FeatureIcon(feature: feature).frame(width: 64)
                            Text(feature.title.localized())
                                .font(.headline)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(FeatureButtonStyle())
                }
            }
        } else {
            featureGrid(columns: dynamicTypeSize > .large ? 3 : 4)
        }
    }

    private func featureGrid(columns: Int) -> some View {
        let features = event.availableFeatures
        return VStack(spacing: 13) {
            ForEach(Array(stride(from: 0, to: features.count, by: columns)), id: \.self) { start in
                HStack(alignment: .top, spacing: UIApplication.size.width * 0.0545454) {
                    ForEach(features[start..<min(start + columns, features.count)], id: \.self) { feature in
                        Button { featureAction(of: feature) } label: {
                            VStack {
                                FeatureIcon(feature: feature)
                                Text(feature.title.localized())
                                    .font(.custom("RobotoCondensed-Regular", size: 11, relativeTo: .caption2))
                                    .multilineTextAlignment(.center)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(FeatureButtonStyle())
                    }
                    ForEach(min(features.count - start, columns)..<columns, id: \.self) { _ in
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                    }
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .principal) {
            VStack {
                Text(event.config.title.localized())
                    .font(.headline)
                if event.userId != "nil" {
                    Text(event.userId)
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }
        }
    }

    // MARK: - Private Functions
    private func featureAction(of feature: Feature) {
        switch feature.feature {
        case .fastpass:
            router.forward(FeatureDestinations.fastpass)
        case .schedule:
            router.forward(FeatureDestinations.schedule)
        case .ticket:
            router.forward(FeatureDestinations.ticket)
        case .announcement:
            router.forward(FeatureDestinations.announcement)
        case .wifi:
            if let wifi = feature.wifi, wifi.count == 1 {
                Task { if !(await NEHotspot.join(wifi[0])) { wifiFeature = feature } }
            } else {
                wifiFeature = feature
            }
        case .telegram:
            if let urlString = feature.url, let url = URL(string: urlString) {
                Constants.openInOS(forURL: url)
            }
        default:
            if let url = feature.url(token: event.token, role: event.attendee?.role) {
                Constants.openInAppSafari(forURL: url, style: colorScheme)  // TODO: Custom Webview
            }
        }
    }
}

private struct FeatureIcon: View {
    let feature: Feature
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { geometry in
                    let width = geometry.size.width
                    Group {
                        if let image = feature.iconImage {
                            image
                                .renderingMode(.template)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: width * 0.55, height: width * 0.55)
                        } else {
                            Image(systemName: feature.symbol)
                                .resizable()
                                .scaledToFit()
                                .frame(width: width * 0.52, height: width * 0.46)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .foregroundStyle(feature.color)
            .background(
                feature.color.opacity(colorScheme == .dark ? 0.25 : 0.18),
                in: .rect(cornerRadius: 26, style: .continuous)
            )
            .accessibilityHidden(true)
    }
}

private struct FeatureButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
