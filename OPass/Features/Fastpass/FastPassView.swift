//
//  FastPassView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/25.
//  2025 OPass.
//

import SwiftUI

struct FastPassView: View {

    // MARK: - Variables
    @EnvironmentObject private var event: EventStore
    @State private var isHttp403AlertPresented = false
    @State private var failure: LoadFailure?

    // MARK: - Views
    var body: some View {
        VStack {
            if event.token == nil {
                RedeemTokenView()
            } else if let failure {
                ContentUnavailableView {
                    Label(failure.title, systemImage: failure.symbol)
                } description: {
                    Text(failure.message)
                } actions: {
                    Button("Try Again") {
                        self.failure = nil
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else if event.attendee != nil {
                ScenarioView()
                    .task { await refresh() }
                    .refreshable { await refresh() }
            } else {
                ProgressView("Loading")
                    .task {
                        do { try await event.loadAttendee() } catch { failure = LoadFailure(error) }
                    }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack {
                    if let displayText = event.config.feature(.fastpass)?.title {
                        Text(displayText.localized()).font(.headline)
                    }
                    Text(event.config.title.localized())
                        .font(.caption).foregroundColor(.gray)
                }
            }
        }
        .http403Alert(isPresented: $isHttp403AlertPresented)
        .trackScreen("FastPassView")
    }

    /// Updates the attendee on screen, which stays there if that fails.
    private func refresh() async {
        do { try await event.loadAttendee() } catch {
            isHttp403AlertPresented = LoadFailure(error) == .forbidden
        }
    }
}

#if DEBUG
    struct FastPassView_Previews: PreviewProvider {
        static var previews: some View {
            FastPassView()
                .environmentObject(OPassStore.mock().event!)
        }
    }
#endif
