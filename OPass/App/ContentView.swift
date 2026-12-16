//
//  ContentView.swift
//  OPass
//
//  Created by 張智堯 on 2022/2/28.
//  2025 OPass.
//

import SwiftUI

struct ContentView: View {
    // MARK: - Variables
    @Binding var url: URL?
    @EnvironmentObject var store: OPassStore
    @EnvironmentObject private var appDelegate: AppDelegate
    @State private var error: Error?
    @State private var presentHttp403Alert = false
    @State private var presentInvalidUrlAlert = false

    // MARK: - Views
    var body: some View {
        Group {
            switch viewState {
            case .ready(let event):
                RootView()
                    .environmentObject(event)
                    .task { await store.refreshEvent() } // The event may be restored from the cache
            case .loading:
                ProgressView("Loading")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .task(id: store.eventId) { // Restarts when a notification selects another event while loading
                        do {
                            try await store.loadEvent(reload: true)
                        } catch { if !Task.isCancelled { self.error = error } }
                    }
            case .signin(let url):
                ProgressView("SIGNING IN")
                    .task { await openSignInLink(url) }
                    .alert("Invalid URL", isPresented: $presentInvalidUrlAlert) {
                        Button("OK", role: .cancel) { self.url = nil }
                    } message: {
                        Text("You have an invalid URL or the token is incorrect.")
                    }
                    .alert("Couldn't verify your identity", isPresented: $presentHttp403Alert) {
                        Button("OK", role: .cancel) { self.url = nil }
                    } message: {
                        Text("Please connect to the Wi-Fi provided by event")
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .empty:
                EventListView()
            case .error:
                ContentUnavailableView {
                    Label("Unable to Load Event", systemImage: "exclamationmark.triangle.fill")
                } description: {
                    Text("Check your network status or select a new event.")
                } actions: {
                    Button("Try Again") {
                        self.error = nil
                    }
                    .buttonStyle(.borderedProminent)

                    Button("Select Event") {
                        self.error = nil
                        self.store.eventId = nil
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .background(.sectionBackground)
        .task(id: appDelegate.announcementEventId) { selectNotificationEvent() }
    }
}

// MARK: ViewState
extension ContentView {
    private enum ViewState {
        case ready(EventStore)
        case empty
        case loading
        case signin(URL)
        case error
    }

    private var viewState: ViewState {
        if let url { return .signin(url) }
        guard error == nil else { return .error }
        guard let eventID = store.eventId else { return .empty }
        guard let event = store.event, eventID == event.id else { return .loading }
        return .ready(event)
    }

    /// Switches to the event of a tapped push notification; `RootView` then opens its announcements.
    private func selectNotificationEvent() {
        guard let eventId = appDelegate.announcementEventId else { return }
        UIApplication.currentUIWindow()?.rootViewController?.dismiss(animated: true)
        if eventId != store.eventId {
            error = nil
            store.eventLogo = nil
            store.eventId = eventId
        }
    }

    /// Selects the event of a sign-in link and signs in with its token.
    private func openSignInLink(_ url: URL) async {
        error = nil
        let link = SignInLink(url)

        // Select Event
        guard let eventId = link.eventId else {
            await present($presentInvalidUrlAlert)
            return
        }
        let originalEvent = store.eventId
        store.eventId = eventId

        // Load Event
        if eventId != store.event?.id {
            store.eventLogo = nil
            do { try await store.loadEvent() } catch {
                store.eventId = originalEvent
                await present($presentInvalidUrlAlert)
                return
            }
        }

        // Signin
        guard let token = link.token else {
            self.url = nil
            return
        }
        do {
            if try await store.signinCurrentEvent(with: token) {
                self.url = nil
            } else {
                await present($presentInvalidUrlAlert)
            }
        } catch {
            await present(LoadFailure(error) == .forbidden ? $presentHttp403Alert : $presentInvalidUrlAlert)
        }
    }

    /// Presents an alert once the sheets that were open when the link arrived are dismissed.
    private func present(_ alert: Binding<Bool>) async {
        try? await Task.sleep(for: .seconds(1))
        alert.wrappedValue = true
    }
}

#if DEBUG
    struct ContentView_Previews: PreviewProvider {
        static var previews: some View {
            ContentView(url: .constant(nil))
                .environmentObject(OPassStore.mock())
                .environmentObject(AppDelegate())
        }
    }
#endif
