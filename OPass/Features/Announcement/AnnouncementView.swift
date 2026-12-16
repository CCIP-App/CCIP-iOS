//
//  AnnouncementView.swift
//  OPass
//
//  Created by Brian Chang on 2025/3/22.
//  2025 OPass.
//

import SwiftUI
import SwiftDate

struct AnnouncementView: View {
    @Environment(\.colorScheme) var colorScheme
    @EnvironmentObject var event: EventStore
    @State private var viewModel = ViewModel()

    // MARK: - Views
    var body: some View {
        VStack {
            if let failure = viewModel.failure {
                errorView(failure)
            } else if let announcements = event.announcements {
                if announcements.isEmpty { emptyView() } else { announcementListView(announcements) }
            } else { loadingView() }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarItems() }
        .http403Alert(isPresented: $viewModel.isHttp403AlertPresented)
        .trackScreen("AnnouncementView")
        .task { await UNUserNotificationCenter.current().removeAnnouncementNotifications(of: event.id) }
        .task {
            guard event.announcements != nil else { return }
            await viewModel.loadAnnouncements(event: event)
        }
    }

    private func announcementListView(_ announcements: [Announcement]) -> some View {
        Form {
            ForEach(announcements, id: \.self) { announcement in
                Section {
                    Button {
                        if let url = announcement.url {
                            Constants.openInAppSafari(forURL: url, style: colorScheme)
                        }
                    } label: {
                        HStack {
                            Rectangle()
                                .fill(Color.accentColor)
                                .frame(width: 3)
                                .cornerRadius(2)
                                .padding(.vertical, 5)

                            VStack(alignment: .leading, spacing: 8) {
                                Text(announcement.localized())
                                    .font(.headline)
                                    .foregroundStyle(Color.primary)
                                    .fixedSize(horizontal: false, vertical: true)

                                HStack {
                                    HStack(spacing: 4) {
                                        Image(systemName: "calendar")
                                            .font(.caption)
                                            .foregroundColor(.gray)

                                        Text(formatDate(announcement.datetime))
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                    }

                                    if announcement.url != nil {
                                        Spacer()

                                        Text("View Details")
                                            .font(.caption)
                                            .foregroundColor(.accentColor)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12)
                                                    .fill(Color.accentColor.opacity(0.15))
                                            )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .listRowInsets(.init(top: 10, leading: 10, bottom: 10, trailing: 10))
        }
        .listSectionSpacing(.compact)
        .contentMargins(.top, 15)
        .shadow(color: .gray.opacity(colorScheme == .dark ? 0 : 0.35), radius: 7, x: 3, y: 3)
        .scrollContentBackground(.hidden)
        .background(Color(.systemBackground))
        .refreshable {
            await viewModel.loadAnnouncements(event: event, reload: true)
        }
    }

    private func emptyView() -> some View {
        ContentUnavailableView {
            Label {
                Text("Empty Announcement")
            } icon: {
                Image(systemName: "bell.badge")
                    .foregroundStyle(.blue)
                    .symbolEffect(.pulse)
            }
        } description: {
            Text("Check back later for announcements")
        } actions: { refreshButton }
    }

    private func loadingView() -> some View {
        ProgressView("Loading Announcements...")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .task { await viewModel.loadAnnouncements(event: event) }
    }

    private func errorView(_ failure: LoadFailure) -> some View {
        ContentUnavailableView {
            Label {
                Text(failure.title)
            } icon: {
                Image(systemName: failure.symbol)
                    .foregroundStyle(.blue)
                    .symbolEffect(.pulse)
            }
        } description: {
            Text(failure.message)
        } actions: { refreshButton }
    }

    private var refreshButton: some View {
        Button {
            viewModel.reset()
            event.announcements = nil
        } label: {
            Label("Refresh", systemImage: "arrow.clockwise")
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
        }
        .buttonBorderShape(.roundedRectangle)
        .buttonStyle(.bordered)
        .tint(.blue)
    }

    private func formatDate(_ datetime: DateInRegion) -> String {
        return String(
            format: "%d/%d/%d - %d:%02d",
            datetime.year,
            datetime.month,
            datetime.day,
            datetime.hour,
            datetime.minute
        )
    }

    // MARK: - Toolbar
    @ToolbarContentBuilder
    private func toolbarItems() -> some ToolbarContent {
        if let displayText = event.config.feature(.announcement)?.title {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(displayText.localized())
                        .font(.headline)

                    if let announcementCount = event.announcements?.count, announcementCount > 0 {
                        Text(announcementCount == 1 ? "1 announcement" : "\(announcementCount) announcements")
                            .font(.footnote)
                            .foregroundStyle(.gray)
                    }
                }
            }
        }
    }
}

// MARK: - ViewModel
extension AnnouncementView {
    @Observable
    class ViewModel {
        private var isLoading = false
        private(set) var failure: LoadFailure?
        var isHttp403AlertPresented = false

        func loadAnnouncements(event: EventStore, reload: Bool = false) async {
            if isLoading { return }

            isLoading = true
            defer { isLoading = false }
            failure = nil

            do {
                try await event.loadAnnouncements(reload: reload)
            } catch {
                let failure = LoadFailure(error)
                if event.announcements == nil { self.failure = failure } // Cached announcements stay on screen
                isHttp403AlertPresented = failure == .forbidden
            }
        }

        func reset() {
            failure = nil
        }
    }
}

#Preview {
    AnnouncementView()
}
