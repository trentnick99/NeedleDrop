import SwiftUI

struct ListenView: View {
    var openSettings: () -> Void

    @Environment(Recognizer.self) private var recognizer
    @State private var shownSong: SongInfo? = Demo.screen == "song" ? Demo.song : nil
    @State private var lastSong: SongInfo? = Demo.isActive ? Demo.song : nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()
                ListenButton(isListening: recognizer.isListening) {
                    if recognizer.isListening {
                        recognizer.cancel()
                    } else {
                        Task { await recognizer.listen() }
                    }
                }
                status
                    .frame(minHeight: 90, alignment: .top)
                    .padding(.horizontal, 32)
                Spacer()
                if let lastSong, !recognizer.isListening {
                    Button {
                        shownSong = lastSong
                    } label: {
                        HStack(spacing: 12) {
                            ArtworkView(url: lastSong.artworkURL, size: 44)
                            VStack(alignment: .leading) {
                                Text(lastSong.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(lastSong.artist).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle("Needle Drop")
            .navigationDestination(item: $shownSong) { song in
                SongDetailView(song: song, openSettings: openSettings, preloaded: Demo.isActive ? Demo.report : nil)
            }
            .onChange(of: recognizer.state) { _, state in
                if case .matched(let song) = state {
                    lastSong = song
                    shownSong = song
                }
            }
        }
    }

    @ViewBuilder
    private var status: some View {
        switch recognizer.state {
        case .idle, .matched:
            VStack(spacing: 6) {
                Text("Tap to identify a song").font(.title3.weight(.semibold))
                Text("Then see every movie and show it's been in.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        case .listening:
            VStack(spacing: 6) {
                Text("Listening…").font(.title3.weight(.semibold))
                Text("Hold your phone near the sound. Tap again to stop.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        case .noMatch:
            VStack(spacing: 6) {
                Text("No match").font(.title3.weight(.semibold))
                Text("Try again closer to the speaker, or describe the scene in the Remember tab.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        case .failed(let message):
            Text(message)
                .font(.callout)
                .foregroundStyle(.orange)
                .multilineTextAlignment(.center)
        }
    }
}

struct ListenButton: View {
    var isListening: Bool
    var action: () -> Void
    @State private var pulse = false

    var body: some View {
        Button(action: action) {
            ZStack {
                ForEach(0..<3) { ring in
                    Circle()
                        .stroke(Color.accentColor.opacity(0.35), lineWidth: 2)
                        .scaleEffect(isListening && pulse ? 1.0 + CGFloat(ring + 1) * 0.22 : 1.0)
                        .opacity(isListening && pulse ? 0 : (isListening ? 0.8 : 0))
                        .animation(isListening
                                   ? .easeOut(duration: 1.6).repeatForever(autoreverses: false).delay(Double(ring) * 0.4)
                                   : .default,
                                   value: pulse)
                }
                Circle()
                    .fill(LinearGradient(colors: [.accentColor, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: .accentColor.opacity(0.4), radius: isListening ? 24 : 12)
                Image(systemName: isListening ? "waveform" : "music.note")
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, isActive: isListening)
            }
            .frame(width: 180, height: 180)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isListening ? "Stop listening" : "Identify song")
        .onChange(of: isListening) { _, listening in pulse = listening }
        .sensoryFeedback(.impact, trigger: isListening)
    }
}
