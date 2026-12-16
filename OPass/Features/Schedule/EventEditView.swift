//
//  EventEditView.swift
//  OPass
//
//  Created by 張智堯 on 2022/6/15.
//  2025 OPass.
//

import EventKitUI
import SwiftUI

/// The system editor for adding a session to the calendar.
/// It runs outside of the app, so it needs no permission to access the calendar.
struct EventEditView: UIViewControllerRepresentable {
    let session: Session
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator {
        return Coordinator { dismiss() }
    }

    func makeUIViewController(context: Context) -> EKEventEditViewController {
        let eventStore = EKEventStore()
        let controller = EKEventEditViewController()
        controller.eventStore = eventStore
        controller.event = eventStore.createEvent(
            title: session.localized().title,
            startDate: session.start.date,
            endDate: session.end.date,
            alertOffset: -300  // T minus 5 minutes
        )
        controller.editViewDelegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: EKEventEditViewController, context: Context) {}

    class Coordinator: NSObject, EKEventEditViewDelegate {
        private let onComplete: () -> Void

        init(onComplete: @escaping () -> Void) {
            self.onComplete = onComplete
        }

        func eventEditViewController(_ controller: EKEventEditViewController, didCompleteWith action: EKEventEditViewAction) {
            onComplete()
        }
    }
}
