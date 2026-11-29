import Foundation

/// Asks Claude (with web search) where a song was used, or which song matches a half-remembered scene.
struct SceneFinder: Sendable {
    struct NoAnswer: LocalizedError {
        var errorDescription: String? { "Claude's answer couldn't be read. Try again." }
    }

    var client: ClaudeClient

    static let system = """
    You research music used in movies, TV shows, video games, trailers and commercials ("syncs" or "needle drops").
    Use web search. Good sources include tunefind.com, whatsong.org, IMDb soundtrack pages, Wikipedia, \
    soundtrack listings and interviews with music supervisors.
    Only report uses you found evidence for. Never invent a use, an episode number or a scene. \
    If you are unsure of a detail, leave it null.
    Your final message must be a single JSON object matching the requested schema, with no prose before or after it.
    """

    static let appearanceSchema = """
    {"title": "movie or show title", "kind": "movie|tv|game|ad|trailer|other", "season": number or null, \
    "episode": number or null, "episode_title": string or null, "year": number or null, \
    "scene": "one sentence describing what happens on screen while the song plays", \
    "timestamp": "approximate time in the episode or film like 42:10, or null", "source_url": "page that lists this use, or null"}
    """

    static func appearancesPrompt(for song: SongInfo) -> String {
        var line = "Song: \"\(song.title)\" by \(song.artist)"
        if let isrc = song.isrc { line += " (ISRC \(isrc))" }
        return """
        \(line)

        Find the movies, TV episodes, video games, trailers and commercials that used this song. \
        List the most notable first, at most 15. Include covers or remixes only if clearly labelled as such in the scene text.

        Reply with exactly this JSON shape:
        {"appearances": [\(appearanceSchema)], "note": "optional one-sentence note, e.g. if few uses were found, else null"}
        """
    }

    static func rememberPrompt(for description: String) -> String {
        """
        Someone half-remembers a song from a scene in a movie, TV show, game or ad. Their description \
        (details may be vague or partly wrong):
        \"\"\"
        \(description)
        \"\"\"

        Work out which scene they mean and which song played. Give up to 5 candidates, most likely first. \
        Prefer candidates where both the scene and the song are confirmed by a source.

        Reply with exactly this JSON shape:
        {"candidates": [{"song": "song title", "artist": "artist", "confidence": "high|medium|low", \
        "why": "one sentence on why this matches their description", "appearance": \(appearanceSchema)}], \
        "note": "optional one-sentence tip, e.g. a detail that would narrow it down, else null"}
        """
    }

    func appearances(for song: SongInfo) async throws -> AppearanceReport {
        let reply = try await client.search(system: Self.system, prompt: Self.appearancesPrompt(for: song), maxSearches: 5)
        guard let json = JSONExtraction.object(in: reply.text),
              let report = AppearanceReport(json: json, sources: reply.sources) else { throw NoAnswer() }
        return report
    }

    func remember(_ description: String) async throws -> RememberReport {
        let reply = try await client.search(system: Self.system, prompt: Self.rememberPrompt(for: description), maxSearches: 6)
        guard let json = JSONExtraction.object(in: reply.text),
              let report = RememberReport(query: description, json: json, sources: reply.sources) else { throw NoAnswer() }
        return report
    }
}

/// Free song previews and artwork from Apple's public iTunes Search API (no key needed).
enum ITunesLookup {
    static func searchURL(title: String, artist: String) -> URL? {
        var components = URLComponents(string: "https://itunes.apple.com/search")
        components?.queryItems = [
            URLQueryItem(name: "term", value: "\(title) \(artist)"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "5"),
            URLQueryItem(name: "country", value: "US"),
        ]
        return components?.url
    }

    /// Picks the result whose title best matches, then fills in preview, artwork and Apple Music link.
    static func enrich(_ song: SongInfo, from data: Data) -> SongInfo {
        guard let results = (try? JSONValue.parse(data))?["results"]?.arrayValue, !results.isEmpty else { return song }
        let wanted = normalize(song.title)
        let best = results.first { normalize($0["trackName"]?.stringValue ?? "").hasPrefix(wanted) } ?? results[0]
        var enriched = song
        if enriched.previewURL == nil { enriched.previewURL = best["previewUrl"]?.stringValue.flatMap(URL.init(string:)) }
        if enriched.artworkURL == nil {
            enriched.artworkURL = best["artworkUrl100"]?.stringValue
                .map { $0.replacingOccurrences(of: "100x100bb", with: "600x600bb") }
                .flatMap(URL.init(string:))
        }
        if enriched.appleMusicURL == nil { enriched.appleMusicURL = best["trackViewUrl"]?.stringValue.flatMap(URL.init(string:)) }
        return enriched
    }

    static func enrich(_ song: SongInfo) async -> SongInfo {
        guard let url = searchURL(title: song.title, artist: song.artist),
              let result = try? await URLSession.shared.data(from: url) else { return song }
        return enrich(song, from: result.0)
    }

    static func normalize(_ text: String) -> String {
        text.lowercased().filter { $0.isLetter || $0.isNumber }
    }
}
