//
//  ScheduleView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/2.
//  2025 OPass.
//

import OrderedCollections
import SwiftDate
import SwiftUI

struct ScheduleContainerView: View {
    @EnvironmentObject private var event: EventStore

    @State private var selectedDay: Int? = 0
    @State private var didAppear = false
    @State private var filters = ScheduleFilter()
    @State private var isError = false

    @AppStorage("AutoSelectScheduleDay") private var autoSelectScheduleDay = true

    var body: some View {
        ScheduleView(
            selectedDay: $selectedDay,
            filters: $filters,
            isError: $isError,
            filteredSessions: filteredSessions,
            initialize: initialize
        )
        .navigationDestination(for: ScheduleDestinations.self) { $0.view }
        .onAppear {
            guard !didAppear else { return }
            didAppear.toggle()
            if event.schedule != nil { Task { try? await event.loadSchedule() } }
            guard autoSelectScheduleDay else { return }
            selectedDay = event.schedule?.sessions.firstIndex { $0.keys[0].isToday } ?? 0
        }
        .trackScreen("ScheduleView")
    }

    private var filteredSessions: [OrderedDictionary<DateInRegion, [Session]>]? {
        guard let allSessions = event.schedule?.sessions else { return nil }
        guard !filters.isEmpty else { return allSessions }
        let likedSessions = Set(event.likedSessions)
        return allSessions.map { daySessions in
            daySessions.compactMapValues { sessions in
                let sessions = sessions.filter { filters.matches($0, isLiked: likedSessions.contains($0.id)) }
                return sessions.isEmpty ? nil : sessions
            }
        }
    }

    private func initialize() async {
        do {
            try await event.loadSchedule()
            if event.schedule?.sessions.count ?? 0 > 1, autoSelectScheduleDay {
                self.selectedDay = event.schedule?.sessions.firstIndex { $0.keys[0].isToday } ?? 0
            }
        } catch { isError = true }
    }
}

struct ScheduleView: View {
    @EnvironmentObject private var event: EventStore

    @State private var tabProgress: CGFloat = 0
    @State private var didScrollToCurrentSessions = false
    @AppStorage("AutoSelectScheduleDay") private var autoSelectScheduleDay = true
    @Binding var selectedDay: Int?
    @Binding var filters: ScheduleFilter
    @Binding var isError: Bool

    var filteredSessions: [OrderedDictionary<DateInRegion, [Session]>]?
    let initialize: () async -> Void

    var body: some View {
        Group {
            if !isError {
                if let schedule = event.schedule, let filteredSessions = filteredSessions {
                    VStack(spacing: 0) {
                        if schedule.sessions.isEmpty {
                            ContentUnavailableView(
                                "No Schedule",
                                systemImage: "calendar.badge.exclamationmark",
                                description: Text("The schedule for this event is not available yet.")
                            )
                        } else if schedule.sessions.count > 1 {
                            SelectDayView(
                                tabProgress: $tabProgress, selectedDay: $selectedDay,
                                sessions: schedule.sessions
                            )
                            .background(.sectionBackground)
                            .frame(maxWidth: .infinity)

                            scheduleList(
                                schedule: schedule,
                                filteredSessions: filteredSessions
                            )
                        } else {
                            sessionList(filteredSessions[0])
                                .background(.listBackground)
                        }
                    }
                } else {
                    ProgressView("Loading")
                        .task { await initialize() }
                }
            } else {
                ContentUnavailableView {
                    Label("Something Went Wrong", systemImage: "exclamationmark.triangle.fill")
                } description: {
                    Text("Check your network status or try again later.")
                } actions: {
                    Button("Try Again") {
                        self.isError = false
                        Task { await initialize() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .navigationTitle(event.config.feature(.schedule)?.title.localized() ?? "Schedule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
    }

    @ViewBuilder
    private func scheduleList(schedule: Schedule, filteredSessions: [OrderedDictionary<DateInRegion, [Session]>]) -> some View {
        GeometryReader {
            let size = $0.size
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<filteredSessions.count, id: \.self) { day in
                        sessionList(filteredSessions[day]).id(day)
                    }
                }
                .scrollTargetLayout()
                .overlay {
                    GeometryReader {
                        Color.clear
                            .preference(
                                key: OffsetKey.self,
                                value: $0.frame(in: .scrollView(axis: .horizontal))
                                    .minX
                            )
                            .onPreferenceChange(OffsetKey.self) { value in
                                tabProgress = max(min((-value / (size.width * CGFloat(filteredSessions.count - 1))), 1), 0)
                            }
                    }
                }
            }
            .scrollDisabled(schedule.sessions.count == 1)
            .scrollPosition(id: $selectedDay)
            .scrollTargetBehavior(.paging)
            .scrollIndicators(.never)
            .ignoresSafeArea(.all, edges: .bottom)
            .background(.listBackground)
        }
    }

    @ViewBuilder
    private func sessionList(_ sessions: OrderedDictionary<DateInRegion, [Session]>) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVStack {
                    ForEach(sessions.elements, id: \.key) { _, sessions in
                        LazyVStack(alignment: .leading, spacing: 0) {
                            ForEach(sessions) { session in
                                VStack(spacing: 0) {
                                    if session.id != sessions.first?.id { Divider() }
                                    SessionOverView(session: session)
                                }
                            }
                        }
                        .background(.sectionBackground)
                        .cornerRadius(10)
                        .padding(.top)
                    }
                }
                .padding([.horizontal, .bottom])
            }
            .onAppear {
                // Once, so that the list stays where the user left it.
                guard autoSelectScheduleDay, !didScrollToCurrentSessions,
                      let start = sessions.currentStart(at: .now)
                else { return }
                didScrollToCurrentSessions = true
                proxy.scrollTo(start, anchor: .top)
            }
        }
        .refreshable { try? await event.loadSchedule(reload: true) }
        .containerRelativeFrame(.horizontal)
        .scrollIndicators(.automatic)
        .overlay {
            if sessions.isEmpty {
                ContentUnavailableView {
                    Label("No Sessions Found", systemImage: "text.badge.xmark")
                } description: {
                    Text("Use fewer filters or reset all filters.")
                } actions: {
                    Button("Reset Filters") {
                        self.filters = .init()
                    }
                    .bold()
                }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if let schedule = event.schedule {
            ToolbarItem(placement: .navigationBarTrailing) {
                HStack {
                    NavigationLink(value: ScheduleDestinations.search(schedule)) {
                        Image(systemName: "magnifyingglass")
                            .accessibilityLabel(Text("Search"))
                    }

                    FilterMenuView(schedule: schedule, filters: $filters)
                }
            }
        }
    }
}

private struct SelectDayView: View {
    @Environment(\.colorScheme) var colorScheme
    @Binding var tabProgress: CGFloat
    @Binding var selectedDay: Int?
    let sessions: [OrderedDictionary<DateInRegion, [Session]>]
    private let colorGray = SIMD2<Float16>(0.55686, 0.57647)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(0..<sessions.count, id: \.self) { index in
                    Button {
                        withAnimation { self.selectedDay = index }
                    } label: {
                        (Text("\(sessions[index].keys[0].month)/\(sessions[index].keys[0].day)")
                            + Text(verbatim: " ")
                            + Text(sessions[index].keys[0].weekdayName))
                        .font(.system(.body, design: .monospaced))
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .padding(.horizontal, 6)
                        .foregroundColor(titleColor(index))
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 11)
                        .padding(.top, 3)
                        .contentShape(.rect)
                    }
                    .accessibilityAddTraits(index == selectedDay ? .isSelected : [])
                }
            }
            .background {
                GeometryReader {
                    let size = $0.size
                    let lineWidth = size.width / CGFloat(sessions.count)
                    VStack {
                        Spacer()
                        Rectangle()
                            .fill(.blue)
                            .frame(width: lineWidth, height: 2)
                    }
                    .offset(x: tabProgress * (size.width - lineWidth))
                }
            }
            Divider()
        }
        .frame(maxWidth: .infinity)
    }

    private func titleColor(_ index: Int) -> Color {
        let factor = Float16(
            min(abs(Float32(tabProgress) - (Float32(index) / Float32(sessions.count - 1))) / (1.0 / Float32(sessions.count - 1)), 1.0))
        let color = colorGray * factor + Float16(colorScheme == .dark ? 1 : 0) * (1.0 - factor)
        return .init(red: Double(color.x), green: Double(color.x), blue: Double(color.y))
    }
}

private struct OffsetKey: PreferenceKey {
    static var defaultValue: CGFloat = .zero
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct FilterMenuView: View {
    let schedule: Schedule
    @Binding var filters: ScheduleFilter
    @State private var presentedOption: ScheduleFilter.Option?

    var body: some View {
        Menu {
            Button {
                filters.liked.toggle()
            } label: {
                Label("Favorite", systemImage: "heart")
                    .symbolVariant(filters.liked ? .fill : .none)
            }
            ForEach(ScheduleFilter.Option.allCases.filter { !$0.choices(in: schedule).isEmpty }) { option in
                Button {
                    presentedOption = option
                } label: {
                    Label(String(localized: option.title), systemImage: option.symbol)
                        .symbolVariant(filters[option].isEmpty ? .none : .fill)
                }
            }
            if !filters.isEmpty {
                Section {
                    Button(role: .destructive) {
                        filters = .init()
                    } label: {
                        Label("Erase All Filters", systemImage: "eraser.fill")
                    }
                }
            }
        } label: {
            Image(systemName: "line.3.horizontal.decrease.circle")
                .symbolVariant(filters.isEmpty ? .none : .fill)
                .accessibilityLabel(Text("Filter"))
        }
        .sheet(item: $presentedOption) { FilterSheetView(option: $0, schedule: schedule, filters: $filters) }
    }
}

private struct FilterSheetView: View {
    let option: ScheduleFilter.Option
    let schedule: Schedule
    @Binding var filters: ScheduleFilter
    @State private var searchText = ""
    @Environment(\.dismiss) private var dismiss

    private var choices: [(id: String, name: String)] {
        let terms = searchText.searchTerms
        let choices = option.choices(in: schedule)
        if terms.isEmpty { return choices }
        return choices.filter { choice in
            terms.contains { choice.name.range(of: $0, options: .caseInsensitive) != nil }
        }
    }

    var body: some View {
        let title = String(localized: option.title)
        NavigationStack {
            List(choices, id: \.id) { choice in
                let isSelected = filters[option].contains(choice.id)
                Button {
                    filters.toggle(choice.id, of: option)
                } label: {
                    Label(choice.name, systemImage: isSelected ? "checkmark.circle.fill" : "circle")
                }
                .foregroundStyle(Color.primary)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            .navigationTitle("Filter by \(title)")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Filter \(title.localizedLowercase)"
            )
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}

extension ScheduleFilter.Option {
    fileprivate var title: String.LocalizationValue {
        switch self {
        case .speaker: "Speakers"
        case .type: "Types"
        case .room: "Places"
        case .tag: "Tags"
        }
    }

    fileprivate var symbol: String {
        switch self {
        case .speaker: "person"
        case .type: "signpost.right"
        case .room: "map"
        case .tag: "tag"
        }
    }
}
