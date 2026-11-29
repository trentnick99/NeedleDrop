import Foundation
import SwiftData

/// A recognized (or suggested) song.
struct SongInfo: Codable, Hashable, Identifiable {
    var title: String
    var artist: String
    var artworkURL: URL?
    var appleMusicURL: URL?
    var isrc: String?
    var previewURL: URL?

    var id: String { "\(title.lowercased())|\(artist.lowercased())" }
}

/// A web page the answer was based on.
struct SourceLink: Codable, Hashable, Identifiable {
    var url: URL
    var title: String
    var id: URL { url }

    var host: String {
        let host = url.host() ?? url.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }
}

/// One place a song was used: a movie, an episode, a game, an ad.
struct Appearance: Codable, Hashable, Identifiable {
    enum Kind: String, Codable, CaseIterable {
        case movie, tv, game, ad, trailer, other

        init(loose: String?) {
            let value = (loose ?? "").lowercased()
            if value.contains("movie") || value.contains("film") { self = .movie }
            else if value.contains("tv") || value.contains("series") || value.contains("show") || value.contains("episode") { self = .tv }
            else if value.contains("game") { self = .game }
            else if value.contains("trailer") { self = .trailer }
            else if value.contains("ad") || value.contains("commercial") { self = .ad }
            else { self = .other }
        }

        var symbol: String {
            switch self {
            case .movie: "film"
            case .tv: "tv"
            case .game: "gamecontroller"
            case .ad: "megaphone"
            case .trailer: "play.rectangle"
            case .other: "music.note.tv"
            }
        }

        var label: String {
            switch self {
            case .movie: "Movie"
            case .tv: "TV"
            case .game: "Game"
            case .ad: "Ad"
            case .trailer: "Trailer"
            case .other: "Other"
            }
        }
    }

    var title: String
    var kind: Kind
    var season: Int?
    var episode: Int?
    var episodeTitle: String?
    var year: Int?
    var scene: String?
    var timestamp: String?
    var sourceURL: URL?

    var id: String { "\(title)|\(season ?? -1)|\(episode ?? -1)|\(scene ?? "")" }

    /// "S2 · E5 · “Pilot” · 2019"
    var detailLine: String {
        var parts: [String] = []
        if let season { parts.append("S\(season)") }
        if let episode { parts.append("E\(episode)") }
        if let episodeTitle { parts.append("“\(episodeTitle)”") }
        if let year { parts.append(String(year)) }
        if let timestamp { parts.append("at \(timestamp)") }
        return parts.joined(separator: " · ")
    }

    /// A search for where to stream it.
    var whereToWatchURL: URL? {
        var components = URLComponents(string: "https://www.justwatch.com/us/search")
        components?.queryItems = [URLQueryItem(name: "q", value: title)]
        return components?.url
    }

    init(title: String, kind: Kind, season: Int? = nil, episode: Int? = nil, episodeTitle: String? = nil,
         year: Int? = nil, scene: String? = nil, timestamp: String? = nil, sourceURL: URL? = nil) {
        self.title = title
        self.kind = kind
        self.season = season
        self.episode = episode
        self.episodeTitle = episodeTitle
        self.year = year
        self.scene = scene
        self.timestamp = timestamp
        self.sourceURL = sourceURL
    }

    /// Tolerant mapping from model output.
    init?(json: JSONValue) {
        guard let title = json["title"]?.stringValue else { return nil }
        self.title = title
        kind = Kind(loose: json["kind"]?.stringValue)
        season = json["season"]?.intValue
        episode = json["episode"]?.intValue
        episodeTitle = json["episode_title"]?.stringValue
        year = json["year"]?.intValue
        scene = json["scene"]?.stringValue
        timestamp = json["timestamp"]?.stringValue
        sourceURL = json["source_url"]?.stringValue.flatMap(URL.init(string:)).flatMap { $0.scheme?.hasPrefix("http") == true ? $0 : nil }
    }
}

/// The answer to "where has this song been used?"
struct AppearanceReport: Codable, Hashable {
    var appearances: [Appearance]
    var note: String?
    var sources: [SourceLink]

    init(appearances: [Appearance], note: String?, sources: [SourceLink]) {
        self.appearances = appearances
        self.note = note
        self.sources = sources
    }

    init?(json: JSONValue, sources: [SourceLink]) {
        guard let list = json["appearances"]?.arrayValue else { return nil }
        appearances = list.compactMap(Appearance.init(json:))
        note = json["note"]?.stringValue
        self.sources = sources
    }
}

/// One guess for "I remember a scene…".
struct Candidate: Codable, Hashable, Identifiable {
    enum Confidence: String, Codable {
        case high, medium, low

        init(loose: String?) {
            switch (loose ?? "").lowercased() {
            case let value where value.hasPrefix("h"): self = .high
            case let value where value.hasPrefix("m"): self = .medium
            default: self = .low
            }
        }
    }

    var song: SongInfo
    var confidence: Confidence
    var why: String?
    var appearance: Appearance?

    var id: String { song.id + (appearance?.id ?? "") }

    init(song: SongInfo, confidence: Confidence, why: String?, appearance: Appearance?) {
        self.song = song
        self.confidence = confidence
        self.why = why
        self.appearance = appearance
    }

    init?(json: JSONValue) {
        guard let title = json["song"]?.stringValue else { return nil }
        song = SongInfo(title: title, artist: json["artist"]?.stringValue ?? "Unknown artist")
        confidence = Confidence(loose: json["confidence"]?.stringValue)
        why = json["why"]?.stringValue
        appearance = json["appearance"].flatMap(Appearance.init(json:))
    }
}

struct RememberReport: Codable, Hashable {
    var query: String
    var candidates: [Candidate]
    var note: String?
    var sources: [SourceLink]

    init(query: String, candidates: [Candidate], note: String?, sources: [SourceLink]) {
        self.query = query
        self.candidates = candidates
        self.note = note
        self.sources = sources
    }

    init?(query: String, json: JSONValue, sources: [SourceLink]) {
        guard let list = json["candidates"]?.arrayValue else { return nil }
        self.query = query
        candidates = list.compactMap(Candidate.init(json:))
        note = json["note"]?.stringValue
        self.sources = sources
    }
}

/// A saved lookup, so past results reopen without paying for another search.
@Model
final class LookupRecord {
    enum Kind: String { case listen, remember }

    var date: Date
    var kindRaw: String
    var title: String
    var subtitle: String
    var artworkURLString: String?
    var songData: Data?
    var reportData: Data?

    init(date: Date = .now, kind: Kind, title: String, subtitle: String, artworkURL: URL? = nil,
         song: SongInfo? = nil, report: Data? = nil) {
        self.date = date
        kindRaw = kind.rawValue
        self.title = title
        self.subtitle = subtitle
        artworkURLString = artworkURL?.absoluteString
        songData = song.flatMap { try? JSONEncoder().encode($0) }
        reportData = report
    }

    var kind: Kind { Kind(rawValue: kindRaw) ?? .listen }
    var artworkURL: URL? { artworkURLString.flatMap(URL.init(string:)) }
    var song: SongInfo? { songData.flatMap { try? JSONDecoder().decode(SongInfo.self, from: $0) } }
    var appearanceReport: AppearanceReport? { reportData.flatMap { try? JSONDecoder().decode(AppearanceReport.self, from: $0) } }
    var rememberReport: RememberReport? { reportData.flatMap { try? JSONDecoder().decode(RememberReport.self, from: $0) } }
}
