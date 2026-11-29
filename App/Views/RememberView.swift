import SwiftData
import SwiftUI

/// "I remember a scene…": describe it, get the likely songs.
struct RememberView: View {
    var openSettings: () -> Void

    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var context
    @State private var text = Demo.screen == "remember" ? Demo.remember.query : ""
    @State private var phase: Phase = Demo.screen == "remember" ? .loaded(Demo.remember) : .idle
    @State private var otherScenesSong: SongInfo?
    @FocusState private var focused: Bool

    enum Phase: Equatable {
        case idle
        case searching
        case loaded(RememberReport)
        case failed(String)
    }

    static let examples = [
        "Upbeat song while a girl dances alone in a kitchen, some 2010s teen show",
        "Slow-motion fight scene in a hallway with an old soul song playing",
        "Sad piano song at the end of a medical drama episode, someone walking out in the rain",
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("What do you remember about the scene?", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                        .focused($focused)
                    Button {
                        focused = false
                        Task { await search() }
                    } label: {
                        Label("Find the song", systemImage: "sparkle.magnifyingglass")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).count < 8 || phase == .searching)
                    .listRowSeparator(.hidden)
                } footer: {
                    Text("Vague is fine: the show, the year, what happened, how the song felt. Wrong details are OK too.")
                }

                if !settings.hasAPIKey && !Demo.isActive {
                    Section { NeedsKeyView(openSettings: openSettings) }
                }

                switch phase {
                case .idle:
                    Section("Try something like") {
                        ForEach(Self.examples, id: \.self) { example in
                            Button(example) { text = example }
                                .font(.callout)
                        }
                    }
                case .searching:
                    Section { SearchingView(text: "Working out which scene you mean…") }
                case .failed(let message):
                    Section { ErrorRow(message: message) { Task { await search() } } }
                case .loaded(let report):
                    RememberResults(report: report) { otherScenesSong = $0 }
                }
            }
            .navigationTitle("Remember")
            .navigationDestination(item: $otherScenesSong) { song in
                SongDetailView(song: song, openSettings: openSettings)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private func search() async {
        guard let finder = settings.finder else { return }
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        phase = .searching
        do {
            let report = try await finder.remember(query)
            phase = .loaded(report)
            let top = report.candidates.first
            context.insert(LookupRecord(kind: .remember, title: query,
                                        subtitle: top.map { "Best guess: \($0.song.title) — \($0.song.artist)" } ?? "No match found",
                                        report: try? JSONEncoder().encode(report)))
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }
}

/// The candidate list, also used when reopening a saved search from History.
struct RememberResults: View {
    var report: RememberReport
    var onOtherScenes: (SongInfo) -> Void

    var body: some View {
        if report.candidates.isEmpty {
            Section { Text("No likely songs turned up. Add a detail or two and try again.").foregroundStyle(.secondary) }
        } else {
            Section("Most likely") {
                ForEach(report.candidates) { candidate in
                    CandidateRow(candidate: candidate, onOtherScenes: onOtherScenes)
                }
            }
        }
        if let note = report.note {
            Section { Label(note, systemImage: "lightbulb").font(.footnote) }
        }
        SourcesSection(sources: report.sources)
    }
}

struct CandidateRow: View {
    var candidate: Candidate
    var onOtherScenes: (SongInfo) -> Void

    @State private var song: SongInfo?
    @Environment(\.openURL) private var openURL

    private var current: SongInfo { song ?? candidate.song }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                ArtworkView(url: current.artworkURL, size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(current.title).font(.headline)
                    Text(current.artist).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                ConfidenceBadge(confidence: candidate.confidence)
            }
            if let why = candidate.why {
                Text(why).font(.callout).fixedSize(horizontal: false, vertical: true)
            }
            if let appearance = candidate.appearance {
                AppearanceRow(appearance: appearance)
                    .padding(10)
                    .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            HStack(spacing: 16) {
                PreviewButton(url: current.previewURL)
                if let music = current.appleMusicURL {
                    Button("Apple Music") { openURL(music) }
                }
                Button("Other scenes") { onOtherScenes(current) }
            }
            .font(.footnote.weight(.medium))
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 6)
        .task {
            if song == nil && !Demo.isActive { song = await ITunesLookup.enrich(candidate.song) }
        }
    }
}

struct ConfidenceBadge: View {
    var confidence: Candidate.Confidence

    var body: some View {
        Text(confidence.rawValue.capitalized)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }

    private var color: Color {
        switch confidence {
        case .high: .green
        case .medium: .orange
        case .low: .gray
        }
    }
}
