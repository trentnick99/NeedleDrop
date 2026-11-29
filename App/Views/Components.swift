import SwiftUI

struct ArtworkView: View {
    var url: URL?
    var size: CGFloat

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [.accentColor.opacity(0.7), .purple.opacity(0.6)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.4, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.12, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Play/stop button for a 30-second preview.
struct PreviewButton: View {
    var url: URL?
    @Environment(PreviewPlayer.self) private var player

    var body: some View {
        if let url {
            Button {
                player.toggle(url)
            } label: {
                Label(player.playing == url ? "Stop" : "Preview",
                      systemImage: player.playing == url ? "stop.fill" : "play.fill")
            }
        }
    }
}

struct AppearanceRow: View {
    var appearance: Appearance
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: appearance.kind.symbol)
                    .foregroundStyle(.tint)
                    .frame(width: 22)
                    .accessibilityLabel(appearance.kind.label)
                VStack(alignment: .leading, spacing: 2) {
                    Text(appearance.title).font(.headline)
                    if !appearance.detailLine.isEmpty {
                        Text(appearance.detailLine).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
            if let scene = appearance.scene {
                Text(scene)
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 30)
            }
            HStack(spacing: 16) {
                if let url = appearance.whereToWatchURL {
                    Button("Where to watch") { openURL(url) }
                }
                if let source = appearance.sourceURL {
                    Button("Source") { openURL(source) }
                }
            }
            .font(.footnote.weight(.medium))
            .buttonStyle(.borderless)
            .padding(.leading, 30)
        }
        .padding(.vertical, 4)
    }
}

struct SourcesSection: View {
    var sources: [SourceLink]

    var body: some View {
        if !sources.isEmpty {
            Section {
                ForEach(sources.prefix(8)) { source in
                    Link(destination: source.url) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(source.title).font(.footnote).lineLimit(2)
                            Text(source.host).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("Sources")
            } footer: {
                Text("Found by Claude with web search. Scene details can be wrong — check the source.")
            }
        }
    }
}

struct NeedsKeyView: View {
    var openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Add a Claude API key to search scenes", systemImage: "key.fill")
                .font(.headline)
            Text("Song recognition is free. Finding the movies and shows a song was in uses Claude with web search, which needs your own API key (about 4–10¢ per lookup).")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Open Settings", action: openSettings)
                .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 6)
    }
}

struct SearchingView: View {
    var text: String

    var body: some View {
        HStack(spacing: 12) {
            ProgressView()
            VStack(alignment: .leading, spacing: 2) {
                Text(text).font(.callout)
                Text("Usually 20–60 seconds").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
    }
}

struct ErrorRow: View {
    var message: String
    var retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.callout)
                .foregroundStyle(.orange)
            Button("Try again", action: retry)
        }
        .padding(.vertical, 4)
    }
}
