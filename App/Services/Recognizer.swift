import AVFoundation
import Observation
import ShazamKit

/// Listens through the microphone and identifies the song with ShazamKit.
@MainActor
@Observable
final class Recognizer {
    enum State: Equatable {
        case idle
        case listening
        case matched(SongInfo)
        case noMatch
        case failed(String)
    }

    var state: State = .idle
    @ObservationIgnored private var session: SHManagedSession?

    var isListening: Bool { state == .listening }

    func listen() async {
        guard !isListening else { return }
        guard await AVAudioApplication.requestRecordPermission() else {
            state = .failed("Needle Drop needs the microphone to hear the song. Turn it on in Settings › Privacy & Security › Microphone.")
            return
        }
        let session = SHManagedSession()
        self.session = session
        state = .listening
        let result = await session.result()
        guard self.session === session else { return } // cancelled meanwhile
        self.session = nil

        switch result {
        case .match(let match):
            if let item = match.mediaItems.first, let song = SongInfo(item: item) {
                state = .matched(await ITunesLookup.enrich(song))
            } else {
                state = .noMatch
            }
        case .noMatch:
            state = .noMatch
        case .error(let error, _):
            state = .failed(Self.message(for: error))
        @unknown default:
            state = .noMatch
        }
    }

    func cancel() {
        session?.cancel()
        session = nil
        state = .idle
    }

    func reset() {
        if !isListening { state = .idle }
    }

    static func message(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == SHErrorDomain, nsError.code == 202 {
            return "Shazam couldn't run the match (error 202). If this keeps happening, ShazamKit may not be enabled for this app's App ID."
        }
        return "Listening failed: \(error.localizedDescription)"
    }
}

extension SongInfo {
    init?(item: SHMatchedMediaItem) {
        guard let title = item.title, !title.isEmpty else { return nil }
        self.init(title: title,
                  artist: item.artist ?? "Unknown artist",
                  artworkURL: item.artworkURL,
                  appleMusicURL: item.appleMusicURL,
                  isrc: item.isrc,
                  previewURL: nil)
    }
}

/// Plays 30-second previews, one at a time.
@MainActor
@Observable
final class PreviewPlayer {
    private(set) var playing: URL?
    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var endObserver: NSObjectProtocol?

    func toggle(_ url: URL) {
        if playing == url {
            stop()
            return
        }
        stop()
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item,
                                                             queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stop() }
        }
        self.player = player
        playing = url
        player.play()
    }

    func stop() {
        player?.pause()
        player = nil
        playing = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = nil
    }
}
