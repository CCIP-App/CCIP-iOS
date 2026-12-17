//
//  EventListView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/1.
//  2026 OPass.
//

import OSLog
import SwiftUI

struct EventListView: View {

    // MARK: - Variables
    @EnvironmentObject private var store: OPassStore
    @StateObject private var viewModel = EventListViewModel()
    @Environment(\.dismiss) var dismiss

    // MARK: - Views
    var body: some View {
        NavigationStack {
            Group {
                switch viewModel.viewState {
                case .ready: list
                case .loading: loading
                case .error: error
                }
            }
            .navigationTitle("Select Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .interactiveDismissDisabled(store.eventId == nil)
        .trackScreen("EventListView")
    }

    var list: some View {
        Group {
            if !viewModel.listedEvents.isEmpty {
                List(viewModel.listedEvents) { event in
                    EventRow(event: event)
                }
                .contentMargins(.top, 8)
            } else {
                ContentUnavailableView.search(text: viewModel.searchQuery)
            }
        }
        .searchable(
            text: $viewModel.searchQuery, placement: .navigationBarDrawer(displayMode: .automatic))
    }

    var loading: some View {
        ProgressView("Loading")
            .task { await viewModel.loadEvents() }
    }

    var error: some View {
        ContentUnavailableView {
            Label("Faild to Load Event List", systemImage: "exclamationmark.triangle.fill")
        } description: {
            Text("Check your network status or try again")
        } actions: {
            Button("Try Again") {
                viewModel.reset()
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ToolbarContentBuilder
    var toolbar: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            if store.event != nil {
                Button("Close") {
                    dismiss()
                }
            }
        }

        ToolbarItem(placement: .navigationBarTrailing) {
            SFButton("Refresh", systemName: "arrow.clockwise") {
                viewModel.reset()
            }
        }
    }
}

private struct EventRow: View {
    let event: Event

    @EnvironmentObject var store: OPassStore
    @Environment(\.dismiss) var dismiss
    @State private var preloadLogoImage: Image? = nil

    private let logger = Logger(subsystem: "app.opass.ccip", category: "EventListView")
    private var isSelected: Bool { event.id == store.eventId }

    var body: some View {
        Button {
            store.eventId = event.id
            store.eventLogo = preloadLogoImage
            dismiss()
        } label: {
            HStack {
                AsyncImage(url: URL(string: event.logoUrl), transaction: .init(animation: .spring)) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFit()
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .onAppear { self.preloadLogoImage = image }
                    } else if let error = phase.error {
                        Image(systemName: "xmark.circle")
                            .foregroundStyle(.white)
                            .onAppear { logger.error("\(error)") }
                    } else { ProgressView() }
                }
                .frame(
                    width: UIScreen.main.bounds.width * 0.25,
                    height: UIScreen.main.bounds.width * 0.15
                )
                .background(Image(.appGradientBackground).resizable().brightness(0.1))
                .clipShape(.rect(cornerRadius: 15, style: .continuous))
                .padding(.trailing, 10)
                .padding(.leading, -4)

                Text(event.title.localized())
                    .foregroundStyle(Color.primary)
                    .fontWeight(.medium)

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark")
                        .fontWeight(.semibold)
                        .foregroundStyle(.blue)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

@MainActor
private class EventListViewModel: ObservableObject {
    @Published var events: [Event] = []
    @Published var searchQuery: String = ""
    @Published var error: Error? = nil
    /// The portal lets its list be cached for minutes, which an explicit refresh has to bypass.
    private var ignoresCache = false

    var listedEvents: [Event] {
        let terms = searchQuery.lowercased().searchTerms
        return events.filter { event in
            let name = event.title.localized().lowercased()
            return terms.allSatisfy(name.contains)
        }
    }

    enum ViewState {
        case ready
        case loading
        case error
    }

    var viewState: ViewState {
        if error != nil { return .error }
        if events.isNotEmpty { return .ready }
        return .loading
    }

    func loadEvents() async {
        do { events = try await APIManager.fetchEvents(reload: ignoresCache) } catch { self.error = error }
    }

    /// Returns to the loading state, whose view then loads the events again.
    func reset() {
        ignoresCache = true
        error = nil
        events = []
    }
}

#if DEBUG
    struct EventListView_Previews: PreviewProvider {
        static var previews: some View {
            EventListView()
                .environmentObject(OPassStore.mock())
        }
    }
#endif
