//
//  UseScenarioView.swift
//  OPass
//
//  Created by 張智堯 on 2022/4/11.
//  2025 OPass.
//

import Combine
import SwiftUI

struct UseScenarioView: View {

    private enum ViewState {
        case confirm
        case loading
        case used(at: Date)
        case failed
    }

    let scenario: Scenario
    @EnvironmentObject private var event: EventStore
    @State private var viewState: ViewState
    @State private var isHttp403AlertPresented = false
    @AppStorage("HapticFeedback") private var hapticFeedback = true
    @Environment(\.dismiss) private var dismiss

    private var isLoading: Bool {
        if case .loading = viewState { return true }
        return false
    }

    init(scenario: Scenario) {
        self.scenario = scenario
        if let used = scenario.used, scenario.isCountingDown {
            _viewState = State(initialValue: .used(at: used.date))
        } else {
            _viewState = State(initialValue: .confirm)
        }
    }

    var body: some View {
        NavigationStack {
            VStack {
                switch viewState {
                case .confirm:
                    confirmView
                case .loading:
                    ActivityIndicator()
                        .frame(
                            width: UIScreen.main.bounds.width * 0.25,
                            height: UIScreen.main.bounds.width * 0.25)
                case .used(let date):
                    SuccessScenarioView(scenario: scenario, usedDate: date)
                case .failed:
                    ContentUnavailableView {
                        Label("Faild to confirm \(scenario.title.localized())", systemImage: "exclamationmark.triangle.fill")
                    } description: {
                        Text("Check your network status or try again")
                    } actions: {
                        Button("Try Again") { useScenario() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .navigationTitle(scenario.title.localized())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
            .http403Alert(isPresented: $isHttp403AlertPresented, action: { dismiss() })
        }
        .interactiveDismissDisabled(isLoading)
        .trackScreen("UseScenarioView")
    }

    private var confirmView: some View {
        VStack {
            Spacer()

            VStack(spacing: 10) {
                Image(systemName: scenario.symbol)
                    .resizable()
                    .scaledToFit()
                    .foregroundColor(.white)
                    .padding()
                    .frame(
                        width: UIScreen.main.bounds.width * 0.2,
                        height: UIScreen.main.bounds.width * 0.2
                    )
                    .background(.blue)
                    .cornerRadius(UIScreen.main.bounds.width * 0.05)
                Text(scenario.title.localized())
                    .font(.largeTitle.bold())

                Text("This item can only be used once, please follow the instructions of the staff to use.")
                    .multilineTextAlignment(.center)
            }

            Group {
                Spacer()
                Spacer()
                Spacer()
            }

            Button {
                useScenario()
            } label: {
                Text("Confirm Use")
                    .foregroundColor(.white)
                    .padding(.vertical, 11)
                    .frame(maxWidth: .infinity)
                    .background(.blue)
                    .cornerRadius(10)
            }

            Button {
                dismiss()
            } label: {
                Text("Cancel")
                    .foregroundColor(.blue)
                    .padding(.vertical, 10)
            }
        }
        .frame(width: UIScreen.main.bounds.width * 0.85)
        .onAppear { if scenario.countdown == 0 { useScenario() } }
    }

    private func useScenario() {
        viewState = .loading
        Task {
            do {
                let isUsed = try await event.use(scenario: scenario.id)
                viewState = isUsed ? .used(at: .now) : .failed
                if hapticFeedback {
                    UINotificationFeedbackGenerator().notificationOccurred(isUsed ? .success : .error)
                }
            } catch {
                switch LoadFailure(error) {
                case .forbidden: isHttp403AlertPresented = true
                case .unknown: viewState = .failed
                }
            }
        }
    }
}

private struct SuccessScenarioView: View {

    let scenario: Scenario
    let usedDate: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            if scenario.countdown != 0 {
                TimerView(scenario: scenario, usedDate: usedDate) { dismiss() }
                    .padding()
            } else {
                VStack {
                    Spacer()
                    Image(systemName: "checkmark.square.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: UIScreen.main.bounds.width * 0.2)
                        .foregroundColor(.green)
                    Text(scenario.title.localized() + " " + String(localized: "Complete"))
                        .font(.title.bold())
                    Group {
                        Spacer()
                        Spacer()
                    }
                }
            }

            Spacer()

            Button(action: { dismiss() }) {
                Text("Complete")
                    .foregroundColor(.white)
                    .padding(.vertical, 11)
                    .frame(width: UIScreen.main.bounds.width * 0.85)
                    .background(.blue)
                    .cornerRadius(10)
            }
            .padding(.bottom)
        }
    }
}

private struct TimerView: View {

    let scenario: Scenario
    let usedDate: Date
    let onFinish: () -> Void

    @State private var time: Double = 0
    private let timer = Timer.publish(every: 0.1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack {
            HStack {
                VStack(alignment: .leading) {
                    Text(String(format: "%d:%02d", Int(time) / 60, Int(time) % 60))
                        .font(.system(size: 70, weight: .light))  //TODO: Dynamic size
                }
                Spacer()
            }
            .foregroundColor(.white)
            .padding(.horizontal)

            ForEach(scenario.attributes.keys.sorted(), id: \.self) { key in
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(key.capitalizingFirstLetter())
                            .foregroundColor(.white.opacity(0.5))
                        Text(scenario.attributes[key]?.capitalizingFirstLetter() ?? "")
                            .foregroundColor(.white)
                            .fontWeight(.light)
                            .font(.largeTitle)
                            .multilineTextAlignment(.leading)
                            .offset(x: 0, y: -10)
                    }
                    Spacer()
                }
                .padding(.horizontal)
            }
        }
        .frame(maxWidth: .infinity, minHeight: UIScreen.main.bounds.width * 0.5)
        .background(content: {
            VStack {
                Spacer()
                HStack(alignment: .bottom) {
                    Spacer()
                    Image(systemName: scenario.symbol)
                        .font(.system(size: UIScreen.main.bounds.width * 0.18, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(0.2))
                }
                .frame(maxWidth: .infinity)
            }
            .offset(x: 0, y: 30)
        })
        .background(backgroundColor)
        .cornerRadius(10)
        // The staff has to see the remaining time.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(timer) { _ in
            let remaining = Double(scenario.countdown) - Date().timeIntervalSince(usedDate)
            if remaining <= 0 { onFinish() } else { time = remaining }
        }
    }

    private var backgroundColor: Color {
        switch scenario.attributes["diet"] {
        case "meat": return Color(red: 1, green: 160 / 255, blue: 0)
        case "vegetarian": return Color(red: 41 / 255, green: 138 / 255, blue: 8 / 255)
        default: return Color.blue
        }
    }
}
