//
//  FavoriteButton.swift
//  OPass
//
//  Created by Brian Chang on 2026/12/17.
//  2026 OPass.
//

import SwiftUI

/// Adds a session to the favorites, or removes it, and offers to turn on reminders.
struct FavoriteButton: View {
    let session: Session
    /// The color of the heart while the session isn't a favorite.
    var idleTint: Color?

    @EnvironmentObject private var event: EventStore
    @State private var isNotificationAlertPresented = false
    /// Whether the user went to Settings to allow notifications for this session.
    @State private var isReminderPending = false
    @AppStorage("NotifiedAlert") private var showsNotificationAlert = true
    @AppStorage("HapticFeedback") private var hapticFeedback = true
    @Environment(\.scenePhase) private var scenePhase

    private var isLiked: Bool { event.isLiked(session) }

    var body: some View {
        Button(action: toggle) {
            Image(systemName: isLiked ? "heart.fill" : "heart")
                .contentTransition(.symbolEffect(.replace))
                .accessibilityLabel(Text("Favorite"))
        }
        .tint(isLiked ? .red : idleTint)  // Before the alert, whose buttons would turn red too
        .accessibilityAddTraits(isLiked ? .isSelected : [])
        .alert("Get notified", isPresented: $isNotificationAlertPresented) {
            Button("Settings") {
                Constants.openInOS(forURL: URL(string: UIApplication.openSettingsURLString)!)
                isReminderPending = true
            }
            Button("Don't Ask Again", role: .destructive) { showsNotificationAlert = false }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("OPass can send you notification just before the session starts.\nWould you like to allow OPass notifications in Settings?")
        }
        .onChange(of: scenePhase) {
            guard scenePhase == .active, isReminderPending else { return }
            isReminderPending = false
            Task { await event.scheduleReminder(for: session) }
        }
    }

    private func toggle() {
        let liked = !isLiked
        event.setLiked(liked, for: session)
        SoundManager.shared.play(sound: liked ? .din : .don)
        if hapticFeedback {
            UINotificationFeedbackGenerator().notificationOccurred(liked ? .success : .warning)
        }
        guard liked else { return }
        Task {
            let isAllowed = await event.scheduleReminder(for: session)
            if !isAllowed && showsNotificationAlert { isNotificationAlertPresented = true }
        }
    }
}
