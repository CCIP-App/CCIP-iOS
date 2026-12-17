//
//  SessionOverView.swift
//  OPass
//
//  Created by Brian Chang on 2023/8/10.
//  2026 OPass.
//

import SwiftUI

/// A row that opens a session, with a button to add it to the favorites.
struct SessionOverView: View {
    let session: Session

    @AppStorage("DimPastSession") private var dimPastSession = true
    @AppStorage("PastSessionOpacity") private var pastSessionOpacity: Double = 0.4
    @EnvironmentObject private var event: EventStore
    @EnvironmentObject private var router: Router
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        TimelineView(.everyMinute) { context in
            HStack(spacing: 0) {
                Button {
                    router.forward(ScheduleDestinations.session(session))
                } label: {
                    details(isOngoing: session.isOngoing(at: context.date))
                        .opacity(dimPastSession && session.hasEnded(at: context.date) ? pastSessionOpacity : 1)
                        .padding(.vertical, 10)
                        .padding(.leading, 15)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }

                FavoriteButton(session: session, idleTint: .gray)
                    .frame(minWidth: 50, maxHeight: .infinity)
            }
            .buttonStyle(.borderless)
        }
    }

    private func details(isOngoing: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ViewThatFits(in: .horizontal) {
                HStack { roomAndTime(isOngoing: isOngoing) }
                VStack(alignment: .leading, spacing: 3) { roomAndTime(isOngoing: isOngoing) }
            }

            Text(session.localized().title)
                .foregroundStyle(Color.primary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)

            if session.tags.isNotEmpty {
                Text(session.tags.map { event.schedule?.tags[$0]?.localized().name ?? $0 }.localizedList)
                    .font(.footnote)
                    .foregroundStyle(Color.secondary)
                    .lineLimit(1)
            }
        }
        .multilineTextAlignment(.leading)
    }

    @ViewBuilder
    private func roomAndTime(isOngoing: Bool) -> some View {
        Text(event.schedule?.rooms[session.room]?.localized().name ?? session.room)
            .modifier(TagStyle(color: .blue))

        Text(
            String(
                format: "%d:%02d ~ %d:%02d",
                session.start.hour,
                session.start.minute,
                session.end.hour,
                session.end.minute)
        )
        .foregroundStyle(.gray)
        .font(.footnote)

        if isOngoing {
            Text("Now")
                .modifier(TagStyle(color: .red))
        }
    }
}

private struct TagStyle: ViewModifier {
    let color: Color

    func body(content: Content) -> some View {
        content
            .font(.caption2)
            .padding(.vertical, 1)
            .padding(.horizontal, 8)
            .foregroundStyle(.white)
            .background(color)
            .clipShape(.rect(cornerRadius: 5))
    }
}
