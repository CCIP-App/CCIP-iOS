//
//  View+Extension.swift
//  OPass
//
//  Created by 張智堯 on 2022/5/3.
//  2025 OPass.
//

import SwiftUI
import SafariServices
import FirebaseAnalytics
import FirebaseCrashlytics

extension View {
    /// Logs an Analytics `screen_view` and tags Crashlytics reports with the screen.
    func trackScreen(_ name: String) -> some View {
        analyticsScreen(name: name)
            .onAppear { Crashlytics.crashlytics().setCustomValue(name, forKey: "current_screen") }
    }

    @ViewBuilder
    func alert(_ titleKey: LocalizedStringKey, message: LocalizedStringKey? = nil, isPresented: Binding<Bool>) -> some View {
        if let message = message {
            self.alert(titleKey, isPresented: isPresented) {
                Button("OK", role: .cancel) {}
            } message: { Text(message) }

        } else {
            self.alert(titleKey, isPresented: isPresented) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}
