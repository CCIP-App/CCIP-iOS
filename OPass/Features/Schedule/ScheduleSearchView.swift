//
//  ScheduleSearchView.swift
//  OPass
//
//  Created by Brian Chang on 2023/7/4.
//

import OrderedCollections
import SwiftDate
import SwiftUI

struct ScheduleSearchView: View {
    let schedule: Schedule
    @EnvironmentObject private var event: EventStore
    @EnvironmentObject private var router: Router

    @State private var searchText = ""
    @State private var searchActive = true

    private var searchResult: [OrderedDictionary<DateInRegion, [Session]>] {
        let terms = searchText.searchTerms
        if terms.isEmpty { return schedule.sessions }  //TODO: Tokens
        return schedule.sessions.compactMap { daySessions in
            let matches = daySessions.compactMapValues { sessions in
                let sessions = sessions.filter { session in
                    terms.allSatisfy { term in
                        session.en.title.range(of: term, options: .caseInsensitive) != nil
                            || session.zh.title.range(of: term, options: .caseInsensitive) != nil
                    }
                }
                return sessions.isEmpty ? nil : sessions
            }
            return matches.isEmpty ? nil : matches
        }
    }

    var body: some View {
        let searchResult = searchResult
        Group {
            //TODO: Tokens
            if !searchResult.isEmpty {
                Form {
                    ForEach(searchResult, id: \.self) { result in
                        ForEach(result.elements.indices, id: \.self) { index in
                            Section {
                                ForEach(result.values[index]) { session in
                                    Button {
                                        router.forward(ScheduleDestinations.session(session))
                                    } label: {
                                        SessionOverView(session: session)
                                    }
                                }
                            } header: {
                                if index == 0 {
                                    let date = result.keys[index]
                                    Text("\(date.month)/\(date.day) ") + Text(date.weekdayName)
                                }
                            }
                        }
                    }
                }
            } else {
                ContentUnavailableView.search(text: searchText)
            }
        }
        .searchable(
            text: $searchText,
            isPresented: $searchActive,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "Search title"
        )
        .navigationBarTitleDisplayMode(.inline)
        .navigationTitle("Search")
        .trackScreen("ScheduleSearchView")
    }
}
