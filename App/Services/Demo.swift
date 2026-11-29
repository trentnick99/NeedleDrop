import Foundation
import SwiftData

/// Screenshot mode: launched with `-demoScreen <listen|song|remember|history|settings>`, the app opens
/// straight onto that screen with fictional sample data and makes no network calls.
/// Used only by the Screenshots workflow; normal launches never pass the argument.
enum Demo {
    static let screen: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-demoScreen"), index + 1 < args.count else { return nil }
        return args[index + 1]
    }()

    static var isActive: Bool { screen != nil }

    static var initialTab: RootView.AppTab {
        switch screen {
        case "remember": .remember
        case "history": .history
        case "settings": .settings
        default: .listen
        }
    }

    // Fictional song, shows and scenes, so screenshots can't be mistaken for real results.
    static let song = SongInfo(title: "Midnight Static", artist: "The Paper Satellites")

    static let report = AppearanceReport(
        appearances: [
            Appearance(title: "Harbor Lights", kind: .tv, season: 2, episode: 5, episodeTitle: "Low Tide", year: 2023,
                       scene: "Mara drives the empty coast road at dawn after quitting the restaurant.", timestamp: "41:12",
                       sourceURL: URL(string: "https://example.com/harbor-lights")),
            Appearance(title: "The Long Weekend", kind: .movie, year: 2021,
                       scene: "Opening credits over a slow pan across the motel pool at night."),
            Appearance(title: "Neon Circuit", kind: .game, year: 2024,
                       scene: "Plays on the in-game radio during the final rooftop chase."),
            Appearance(title: "Brightline Phones", kind: .ad, year: 2022,
                       scene: "A teenager films her friends dancing on a pier as the sun sets."),
        ],
        note: "Sample data for screenshots.",
        sources: [SourceLink(url: URL(string: "https://example.com/sample")!, title: "Sample source page")])

    static let remember = RememberReport(
        query: "Song while a girl dances alone in a kitchen at night, some show from around 2019",
        candidates: [
            Candidate(song: SongInfo(title: "Paper Moons", artist: "Lena Okafor"), confidence: .high,
                      why: "A kitchen dance scene at night in a 2019 series, matching your description closely.",
                      appearance: Appearance(title: "Second Floor", kind: .tv, season: 1, episode: 3, year: 2019,
                                             scene: "Jules dances alone in the kitchen after the party ends.")),
            Candidate(song: SongInfo(title: "Glass Garden", artist: "Northbound Kids"), confidence: .medium,
                      why: "Similar scene, but in a movie from 2018.",
                      appearance: Appearance(title: "Summer Static", kind: .movie, year: 2018,
                                             scene: "Two friends dance around a kitchen island at 3am.")),
            Candidate(song: SongInfo(title: "Hum", artist: "Fenwick"), confidence: .low,
                      why: "Kitchen setting, but the scene is a breakup rather than a dance.", appearance: nil),
        ],
        note: "Remembering any line of dialogue would narrow it down.",
        sources: [])

    @MainActor
    static func seed(_ context: ModelContext) {
        context.insert(LookupRecord(date: .now.addingTimeInterval(-600), kind: .listen, title: song.title,
                                    subtitle: "\(song.artist) · 4 scenes", song: song,
                                    report: try? JSONEncoder().encode(report)))
        context.insert(LookupRecord(date: .now.addingTimeInterval(-86_400), kind: .remember, title: remember.query,
                                    subtitle: "Best guess: Paper Moons — Lena Okafor",
                                    report: try? JSONEncoder().encode(remember)))
    }
}
