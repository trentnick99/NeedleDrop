import SwiftData
import SwiftUI

/// A song and every scene it's been used in.
struct SongDetailView: View {
    var song: SongInfo
    var openSettings: () -> Void = {}
    /// When opened from History, the saved result is shown without a new (paid) search.
    var record: LookupRecord?
    /// Screenshot mode only.
    var preloaded: AppearanceReport?

    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @Environment(\.openURL) private var openURL

    @State private var phase = Phase.idle
    @State private var savedRecord: LookupRecord?
    @State private var displayedSong: SongInfo?

    enum Phase: Equatable {
        case idle
        case searching
        case loaded(AppearanceReport)
        case failed(String)
    }

    private var current: SongInfo { displayedSong ?? song }

    var body: some View {
        List {
            Section {
                header
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())

            Section {
                appearancesContent
            } header: {
                Text("Where it's been used")
            }

            if case .loaded(let report) = phase {
                if let note = report.note {
                    Section { Text(note).font(.footnote).foregroundStyle(.secondary) }
                }
                SourcesSection(sources: report.sources)
            }
        }
        .navigationTitle(current.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if case .loaded = phase {
                    Button {
                        Task { await search() }
                    } label: {
                        Label("Search again", systemImage: "arrow.clockwise")
                    }
                }
            }
        }
        .task {
            guard phase == .idle else { return }
            if let preloaded {
                phase = .loaded(preloaded)
                return
            }
            if displayedSong == nil, current.previewURL == nil || current.artworkURL == nil {
                displayedSong = await ITunesLookup.enrich(song)
            }
            if let record {
                savedRecord = record
                if let report = record.appearanceReport {
                    phase = .loaded(report)
                    return
                }
            } else if savedRecord == nil {
                let new = LookupRecord(kind: .listen, title: current.title, subtitle: current.artist,
                                       artworkURL: current.artworkURL, song: current)
                context.insert(new)
                savedRecord = new
            }
            if settings.hasAPIKey { await search() }
        }
    }

    private var header: some View {
        VStack(spacing: 14) {
            ArtworkView(url: current.artworkURL, size: 200)
                .shadow(radius: 12, y: 6)
            VStack(spacing: 4) {
                Text(current.title).font(.title2.weight(.bold)).multilineTextAlignment(.center)
                Text(current.artist).font(.title3).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            HStack(spacing: 12) {
                PreviewButton(url: current.previewURL)
                    .buttonStyle(.borderedProminent)
                if let music = current.appleMusicURL {
                    Button {
                        openURL(music)
                    } label: {
                        Label("Apple Music", systemImage: "music.note")
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    @ViewBuilder
    private var appearancesContent: some View {
        switch phase {
        case .idle:
            if settings.hasAPIKey {
                SearchingView(text: "Getting ready…")
            } else {
                NeedsKeyView(openSettings: openSettings)
                if let web = webSearchURL {
                    Link("Or search the web yourself", destination: web).font(.callout)
                }
            }
        case .searching:
            SearchingView(text: "Searching movies, shows and games…")
        case .failed(let message):
            ErrorRow(message: message) { Task { await search() } }
        case .loaded(let report):
            if report.appearances.isEmpty {
                Text("No uses in movies, TV or games turned up for this song.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(report.appearances) { appearance in
                    AppearanceRow(appearance: appearance)
                }
            }
        }
    }

    private var webSearchURL: URL? {
        var components = URLComponents(string: "https://www.google.com/search")
        components?.queryItems = [URLQueryItem(name: "q", value: "\"\(current.title)\" \(current.artist) tunefind")]
        return components?.url
    }

    private func search() async {
        guard let finder = settings.finder else {
            phase = .idle
            return
        }
        phase = .searching
        do {
            let report = try await finder.appearances(for: current)
            phase = .loaded(report)
            if let savedRecord {
                savedRecord.reportData = try? JSONEncoder().encode(report)
                savedRecord.artworkURLString = current.artworkURL?.absoluteString ?? savedRecord.artworkURLString
                savedRecord.subtitle = "\(current.artist) · \(report.appearances.count) scene\(report.appearances.count == 1 ? "" : "s")"
            }
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}
