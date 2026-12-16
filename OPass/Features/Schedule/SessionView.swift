//
//  SessionView.swift
//  OPass
//
//  Created by 張智堯 on 2022/3/27.
//  2026 OPass.
//

import SwiftDate
import SwiftUI
import Translation

struct SessionView: View {
    let session: Session

    @EnvironmentObject private var event: EventStore
    @State private var isEventEditViewPresented = false
    @State private var isNavigationTitlePresented = false
    @State private var presentNotifiedAlert = false
    @State private var navigationY_Coordinate: CGFloat = .zero
    @AppStorage("NotifiedAlert") private var notifiedAlert = true
    @AppStorage("HapticFeedback") private var hapticFeedback = true
    @Environment(\.scenePhase) private var scenePhase
    /// Whether the user went to Settings to allow notifications for this session.
    @State private var isReminderPending = false

    private var isLiked: Bool { event.isLiked(session) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    if session.tags.isNotEmpty {
                        TagsSection(tags: session.tags)
                            .padding(.bottom, 8)
                            .padding(.top, 3.9)
                    }

                    Text(session.localized().title)
                        .font(.largeTitle.bold())
                        .fixedSize(horizontal: false, vertical: true)
                        .background(GeometryReader { geo in
                            Color.clear
                                .preference(key: TitleY_CoordinatePreferenceKey.self, value: geo.frame(in: .global).maxY)
                        })
                        .onPreferenceChange(TitleY_CoordinatePreferenceKey.self) { y in
                            isNavigationTitlePresented = y < navigationY_Coordinate + 10
                        }

                    FeatureButtons(session: session)
                        .padding(.vertical)

                    VStack(spacing: 10) {
                        infoRows
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                if session.speakers.isNotEmpty {
                    SpeakersSections(session: session)
                        .padding(.vertical, 8)
                }

                if session.localized().description != "" {
                    DescriptionSection(description: session.localized().description)
                        .padding(.top, 8)
                        .padding(.bottom, 16)
                }
            }
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isNavigationTitlePresented {
                ToolbarItem(placement: .principal) {
                    Text(session.localized().title)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                }
            }

            ToolbarItem(placement: .navigationBarTrailing) {
                HStack {
                    SFButton("Favorite", systemName: isLiked ? "heart.fill" : "heart", action: toggleLiked)
                        .accessibilityAddTraits(isLiked ? .isSelected : [])
                    .alert("Get notified", isPresented: $presentNotifiedAlert) {
                        Button("Settings") {
                            Constants.openInOS(forURL: URL(string: UIApplication.openSettingsURLString)!)
                            isReminderPending = true
                        }
                        Button("Don't Ask Again", role: .destructive) { notifiedAlert = false }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("OPass can send you notification just before the session starts.\nWould you like to allow OPass notifications in Settings?")
                    }
                    .onChange(of: scenePhase) {
                        guard scenePhase == .active, isReminderPending else { return }
                        isReminderPending = false
                        Task { await event.scheduleReminder(for: session) }
                    }

                    Menu {
                        Button {
                            isEventEditViewPresented = true
                        } label: {
                            Label("Add to Calendar", systemImage: "calendar.badge.plus")
                        }

                        if let uri = session.uri, let url = URL(string: uri) {
                            ShareLink(item: url) {
                                Label("Share", systemImage: "square.and.arrow.up")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .accessibilityLabel(Text("More"))
                    }
                }
                .background(GeometryReader { geo in
                    Color.clear
                        .preference(key: navigationY_CoordinatePreferenceKey.self, value: geo.frame(in: .global).maxY)
                })
                .onPreferenceChange(navigationY_CoordinatePreferenceKey.self) { y in
                    self.navigationY_Coordinate = y
                }
            }
        }
        .sheet(isPresented: $isEventEditViewPresented) {
            EventEditView(session: session)
                .ignoresSafeArea()
                .trackScreen("EventEditView")
        }
        .trackScreen("SessionView")
    }

    @ViewBuilder
    private var infoRows: some View {
        let start = session.start, end = session.end
        if let type = session.type {
            InfoRow(
                systemImage: "signpost.right",
                color: Color(red: 1, green: 204/255, blue: 0),
                caption: Text("Type"),
                value: event.schedule?.types[type]?.localized().name ?? type
            )
        }
        InfoRow(
            systemImage: "map",
            color: .blue,
            caption: Text("Place"),
            value: event.schedule?.rooms[session.room]?.localized().name ?? session.room
        )
        InfoRow(
            systemImage: "clock",
            color: .red,
            caption: Text(verbatim: "\(start.year)/\(start.month)/\(start.day)"),
            value: String(
                format: String(localized: "%d:%02d ~ %d:%02d • %d minutes"),
                start.hour, start.minute, end.hour, end.minute, Int((end - start) / 60)
            )
        )
        if let broadcast = session.broadcast, broadcast.isNotEmpty {
            InfoRow(
                systemImage: "megaphone",
                color: .orange,
                caption: Text("Broadcast"),
                value: broadcast
                    .compactMap { event.schedule?.rooms[$0]?.localized().name }
                    .joined(separator: Bundle.main.preferredLocalizations.first == "zh-Hant" ? "、" : ", ")
            )
        }
    }

    private func toggleLiked() {
        let liked = !isLiked
        event.setLiked(liked, for: session)
        SoundManager.shared.play(sound: liked ? .din : .don)
        if hapticFeedback {
            UINotificationFeedbackGenerator().notificationOccurred(liked ? .success : .warning)
        }
        guard liked else { return }
        Task {
            let isAllowed = await event.scheduleReminder(for: session)
            if !isAllowed && notifiedAlert { presentNotifiedAlert = true }
        }
    }
}

private struct TagsSection: View {
    let tags: [String]

    @EnvironmentObject private var event: EventStore
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(tags, id: \.self) { key in
                    Text(event.schedule?.tags[key]?.localized().name ?? key)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 10)
                        .foregroundColor(colorScheme == .dark ? .white : .black)
                        .background(.sectionBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
        }
    }
}

//Feature button size need to be fixed not dynamic
private struct FeatureButtons: View {

    @Environment(\.colorScheme) var colorScheme
    private let features: [(url: URL, systemImage: String, title: String)]
    private let buttonSize = CGFloat(62)

    init(session: Session) {
        features = [
            (session.live, "video", "Live"),
            (session.co_write, "keyboard", "CoWriting"),
            (session.record, "play", "Record"),
            (session.slide, "paperclip", "Slide"),
            (session.qa, "questionmark", "QA")
        ].compactMap { (link, systemImage, title) in
            link.flatMap { URL(string: $0) }.map { ($0, systemImage, title) }
        }
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 12) {
                ForEach(features, id: \.title) { feature in
                    VStack {
                        Button {
                            open(feature.url)
                        } label: {
                            Image(systemName: feature.systemImage)
                                .font(.system(size: 23, weight: .semibold, design: .rounded))
                                .foregroundColor(colorScheme == .dark ? .gray : Color(red: 72/255, green: 72/255, blue: 74/255))
                                .frame(width: buttonSize, height: buttonSize)
                                .background(.sectionBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        Text(LocalizedStringKey(feature.title))
                            .font(.caption2)
                            .multilineTextAlignment(.center)
                    }
                }
            }
        }
    }

    private func open(_ url: URL) {
        if let youtubeURL = url.youtubeAppURL, UIApplication.shared.canOpenURL(youtubeURL) {
            Constants.openInOS(forURL: youtubeURL)
        } else {
            Constants.openInAppSafari(forURL: url, style: colorScheme)
        }
    }
}

/// A card with an icon, a caption and a value.
private struct InfoRow: View {
    let systemImage: String
    let color: Color
    let caption: Text
    let value: String

    var body: some View {
        HStack(spacing: 0) {
            Image(systemName: systemImage)
                .resizable().scaledToFit()
                .foregroundColor(color)
                .padding()
                .frame(width: 50, height: 50)
            VStack(alignment: .leading, spacing: 0) {
                caption
                    .font(.caption)
                    .foregroundColor(.gray)
                Text(value)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 7)
            Spacer()
        }
        .background(.sectionBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}

private struct SpeakersSections: View {

    let session: Session
    @EnvironmentObject var event: EventStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Speakers")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.leading, 26)

            VStack(spacing: 8) {
                ForEach(session.speakers, id: \.self) { speaker in
                    SpeakerBlock(
                        speaker: speaker,
                        speakerData: event.schedule?.speakers[speaker]
                    )
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}

private struct SpeakerBlock: View {

    let speaker: String
    let speakerData: Speaker?
    @State var avatarImage: Image? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                AsyncImage(url: URL(string: speakerData?.avatar ?? ""), transaction: .init(animation: .spring())) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .renderingMode(.original)
                            .resizable().scaledToFill()
                            .onAppear { avatarImage = image }
                    default:
                        Image(systemName: "person.crop.circle.fill")
                            .resizable().scaledToFit()
                            .foregroundColor(.gray)
                    }
                }
                .clipShape(Circle())
                .frame(width: 30, height: 30)

                Text(speakerData?.localized().name ?? speaker)
                    .font(.subheadline.bold())
                Spacer()
            }
            .padding(.vertical, 8)
            if let data = speakerData, data.localized().bio.isNotEmpty {
                Divider()
                SpeakerBio(
                    speaker: data.localized().name,
                    speakerBio: data.localized().bio,
                    avatarImage: avatarImage
                )
            }
        }
        .padding(.horizontal, 10)
        .background(.sectionBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

private struct SpeakerBio: View {
    let speaker: String
    let speakerBio: String
    let avatarImage: Image?
    @State private var isTruncated: Bool = false
    @State private var isShowingSpeakerDetail = false
    @State private var intrinsicSize: CGSize = .zero
    @State private var truncatedSize: CGSize = .zero
    @Environment(\.colorScheme) var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            Markdown(speakerBio, font: .footnote) { url in
                Constants.openInAppSafari(forURL: url, style: colorScheme)
            }
            .lineSpacing(4)
            .lineLimit(2)
            .readSize { size in
                truncatedSize = size
                isTruncated = truncatedSize != intrinsicSize
            }
            .background(
                Markdown(speakerBio, font: .footnote)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .hidden()
                    .readSize { size in
                        intrinsicSize = size
                        isTruncated = truncatedSize != intrinsicSize
                    }
            )

            if isTruncated {
                Button {
                    SOCManager.present(isPresented: $isShowingSpeakerDetail, style: colorScheme == .dark ? .dark : .light) {
                        VStack {
                            Group {
                                if let image = avatarImage {
                                    image
                                        .renderingMode(.original)
                                        .resizable().scaledToFill()
                                } else {
                                    Image(systemName: "person.crop.circle.fill")
                                        .resizable().scaledToFit()
                                        .foregroundColor(.gray)
                                }
                            }
                            .clipShape(Circle())
                            .frame(width: UIScreen.main.bounds.width * 0.25,
                                   height: UIScreen.main.bounds.width * 0.25)
                            .padding(.bottom, 2)

                            Text(speaker)
                                .font(.title.bold())

                            let maxHeight = UIScreen.main.bounds.height * 0.5
                            Group {
                                if intrinsicSize.height < maxHeight {
                                    fullBio
                                } else {
                                    ScrollView { fullBio }.frame(maxHeight: maxHeight)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .background(colorScheme == .light ? .white : .black.opacity(0.6))
                            .cornerRadius(20)
                        }
                    }
                } label: {
                    HStack {
                        Spacer()
                        Text("More").font(.footnote)
                    }
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var fullBio: some View {
        Markdown(speakerBio, font: .footnote) { url in
            SOCManager.dismiss(isPresented: $isShowingSpeakerDetail)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                Constants.openInAppSafari(forURL: url, style: colorScheme)
            }
        }
        .lineSpacing(4)
        .padding()
    }
}

private struct DescriptionSection: View {
    @Environment(\.colorScheme) var colorScheme
    @State var description: String
    @State private var translationPresented = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Session Introduction")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .padding(.leading, 26)

            VStack {
                Markdown(description, font: .footnote) { url in
                    Constants.openInAppSafari(forURL: url, style: colorScheme)
                }
                .lineSpacing(4)

                if #available(iOS 17.4, *) {
                    Divider()
                    Button("Translate", systemImage: "translate") {
                        translationPresented.toggle()
                    }
                    .font(.callout)
                    .padding(.top, 1)
                    .translationPresentation(
                        isPresented: $translationPresented,
                        text: description
                    ) { description = $0 }
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 11)
            .background(.sectionBackground)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 16)
        }
    }
}

private struct TitleY_CoordinatePreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = .zero
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {}
}

private struct navigationY_CoordinatePreferenceKey: PreferenceKey {
    static var defaultValue: CGFloat = .zero
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {}
}
