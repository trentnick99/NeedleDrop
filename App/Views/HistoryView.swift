import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: \LookupRecord.date, order: .reverse) private var records: [LookupRecord]
    @Environment(\.modelContext) private var context

    var body: some View {
        NavigationStack {
            Group {
                if records.isEmpty {
                    ContentUnavailableView("Nothing yet",
                                           systemImage: "clock",
                                           description: Text("Songs you identify and scenes you search for show up here."))
                } else {
                    List {
                        ForEach(records) { record in
                            NavigationLink {
                                HistoryDetail(record: record)
                            } label: {
                                HistoryRow(record: record)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets { context.delete(records[index]) }
                        }
                    }
                }
            }
            .navigationTitle("History")
        }
    }
}

struct HistoryRow: View {
    var record: LookupRecord

    var body: some View {
        HStack(spacing: 12) {
            if record.kind == .listen {
                ArtworkView(url: record.artworkURL, size: 48)
            } else {
                Image(systemName: "sparkle.magnifyingglass")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 48, height: 48)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(record.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                Text(record.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                Text(record.date, format: .relative(presentation: .named))
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }
    }
}

struct HistoryDetail: View {
    var record: LookupRecord
    @State private var otherScenesSong: SongInfo?

    var body: some View {
        switch record.kind {
        case .listen:
            if let song = record.song {
                SongDetailView(song: song, record: record)
            } else {
                ContentUnavailableView("Couldn't open this entry", systemImage: "exclamationmark.triangle")
            }
        case .remember:
            List {
                Section("You described") { Text(record.title) }
                if let report = record.rememberReport {
                    RememberResults(report: report) { otherScenesSong = $0 }
                }
            }
            .navigationTitle("Remember")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $otherScenesSong) { song in
                SongDetailView(song: song)
            }
        }
    }
}
