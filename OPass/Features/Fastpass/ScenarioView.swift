//
//  ScenarioView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/5.
//  2026 OPass.
//

import SwiftUI
import SwiftDate

struct ScenarioView: View {

    // MARK: - Variables
    @EnvironmentObject private var event: EventStore
    @State private var disableAlertString = ""
    @State private var isDisableAlertPresented = false
    @State private var isSignOutAlertPresented = false
    @State private var presentedScenario: Scenario?

    // MARK: - Views
    var body: some View {
        Form {
            FastPassLogoView()
                .frame(height: UIScreen.main.bounds.width * 0.3)
                .listRowBackground(Image(.appGradientBackground).resizable().brightness(0.1))

            ForEach(event.attendee?.scenarios.keys ?? [], id: \.self) { sectionID in
                Section(title(of: sectionID)) {
                    ForEach(event.attendee?.scenarios[sectionID] ?? []) { scenario in
                        Button {
                            open(scenario)
                        } label: {
                            // Sections of a day already show the date in their header.
                            ScenarioRow(scenario: scenario, isInDaySection: sectionID.contains("•"))
                        }
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { isSignOutAlertPresented = true } label: {
                    Text("Sign Out").foregroundColor(.red)
                }
            }
        }
        .alert("Not available", isPresented: $isDisableAlertPresented) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(disableAlertString)
        }
        .alert("Are you sure you want to sign out?", isPresented: $isSignOutAlertPresented) {
            Button("Sign Out", role: .destructive) { event.signOut() }
            Button("Cancel", role: .cancel) { }
        }
        .sheet(item: $presentedScenario) { UseScenarioView(scenario: $0) }
    }

    // MARK: - Functions
    private func title(of sectionID: String) -> String {
        if let day = sectionID.wholeMatch(of: #/day (\d+) • (.+)/#)?.output {
            return String(localized: "Day \(String(day.1))") + " • " + day.2
        }
        return sectionID == "kit" ? String(localized: "Kit") : sectionID.capitalizingFirstLetter()
    }

    private func open(_ scenario: Scenario) {
        guard scenario.used == nil || scenario.isCountingDown else { return }
        if let reason = scenario.disabled {
            disableAlertString = String(localized: .init(reason))
            isDisableAlertPresented = true
        } else if !scenario.isAvailable(at: .now) {
            disableAlertString = String(
                format: String(localized: "Only available at\n%d/%d/%d %d:%02d ~ %d/%d/%d %d:%02d"),
                scenario.available.year, scenario.available.month, scenario.available.day,
                scenario.available.hour, scenario.available.minute,
                scenario.expire.year, scenario.expire.month, scenario.expire.day,
                scenario.expire.hour, scenario.expire.minute
            )
            isDisableAlertPresented = true
        } else {
            presentedScenario = scenario
        }
    }
}

private struct ScenarioRow: View {
    let scenario: Scenario
    let isInDaySection: Bool

    private func color(isAvailable: Bool) -> Color {
        guard scenario.used == nil else { return .green }
        guard isAvailable else { return .gray }
        switch scenario.symbol {
        case "pencil": return Color(red: 88/255, green: 174/255, blue: 196/255)
        case "takeoutbag.and.cup.and.straw": return .purple
        case "bag": return Color(red: 89/255, green: 196/255, blue: 189/255)
        case "gift": return Color(red: 88/255, green: 172/255, blue: 225/255)
        default: return .orange
        }
    }

    /// Why the scenario is disabled, when it was used, or when it's available.
    private var status: String {
        if let reason = scenario.disabled { return String(localized: .init(reason)) }
        if let used = scenario.used {
            return String(format: String(localized: "Check at %d:%02d"), used.hour, used.minute)
        }
        let start = scenario.available, end = scenario.expire
        let startTime = String(format: "%d:%02d", start.hour, start.minute)
        let endTime = String(format: "%d:%02d", end.hour, end.minute)
        if start.month == end.month && start.day == end.day {
            return isInDaySection ? "\(startTime) ~ \(endTime)" : "\(start.month)/\(start.day) • \(startTime) ~ \(endTime)"
        }
        return "\(start.month)/\(start.day) • \(startTime) ~ \(end.month)/\(end.day) • \(endTime)"
    }

    var body: some View {
        TimelineView(.everyMinute) { _ in
            row(isAvailable: scenario.isAvailable(at: .now))
        }
    }

    private func row(isAvailable: Bool) -> some View {
        let iconSize = UIScreen.main.bounds.width * 0.09
        return HStack {
            Image(systemName: scenario.used == nil ? scenario.symbol : "checkmark.circle.fill")
                .font(.callout.bold())
                .foregroundColor(.white)
                .frame(width: iconSize, height: iconSize)
                .background(color(isAvailable: isAvailable))
                .cornerRadius(UIScreen.main.bounds.width * 0.028)

            VStack(alignment: .leading) {
                Text(scenario.title.localized())
                    .foregroundStyle(Color.primary)
                Text(status)
                    .font(.callout)
                    .foregroundColor(.gray)
            }
            Spacer()
            if scenario.used == nil {
                Image(systemName: isAvailable ? "chevron.right" : "lock.fill")
                    .foregroundColor(.gray)
                    .accessibilityHidden(isAvailable)
                    .accessibilityLabel(Text("Not available"))
            }
        }
    }
}

struct FastPassLogoView: View {

    @EnvironmentObject private var event: EventStore

    var body: some View {
        HStack {
            Spacer()
            if let logo = event.logo {
                logo
                    .renderingMode(.original)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Text(event.config.title.localized())
                    .font(.system(.largeTitle))
                    .fontWeight(.medium)
                    .foregroundStyle(.white)
            }
            Spacer()
        }
    }
}

#if DEBUG
struct ScenarioView_Previews: PreviewProvider {
    static var previews: some View {
        ScenarioView().environmentObject(OPassStore.mock().event!)
    }
}
#endif
