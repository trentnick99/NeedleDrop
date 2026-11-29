import XCTest
@testable import NeedleDrop

final class JSONExtractionTests: XCTestCase {
    func testFencedBlockAfterProse() throws {
        let text = """
        I'll search for that.Here is what I found:
        ```json
        {"appearances": [{"title": "Euphoria", "kind": "tv", "season": 1, "episode": 2}], "note": null}
        ```
        """
        let json = try XCTUnwrap(JSONExtraction.object(in: text))
        XCTAssertEqual(json["appearances"]?.arrayValue?.count, 1)
    }

    func testBareObjectWithLeadingText() throws {
        let text = "Searching… {\"candidates\": []} "
        let json = try XCTUnwrap(JSONExtraction.object(in: text))
        XCTAssertEqual(json["candidates"]?.arrayValue?.count, 0)
    }

    func testReturnsNilWithoutJSON() {
        XCTAssertNil(JSONExtraction.object(in: "Sorry, I couldn't find anything."))
    }

    func testObjectAfterBracesInProse() throws {
        let text = "Note {this} is not JSON. {\"appearances\": [], \"note\": \"few results\"}"
        let json = try XCTUnwrap(JSONExtraction.object(in: text))
        XCTAssertEqual(json["note"]?.stringValue, "few results")
    }
}

final class MappingTests: XCTestCase {
    func testAppearanceIsTolerantOfLooseTypes() throws {
        let json = try XCTUnwrap(JSONValue.parse("""
        {"title": "Stranger Things", "kind": "TV series", "season": "4", "episode": 4,
         "episode_title": "Dear Billy", "year": 2022, "scene": "Max runs from Vecna.",
         "timestamp": "null", "source_url": "https://www.tunefind.com/show/stranger-things"}
        """))
        let appearance = try XCTUnwrap(Appearance(json: json))
        XCTAssertEqual(appearance.kind, .tv)
        XCTAssertEqual(appearance.season, 4)
        XCTAssertEqual(appearance.episode, 4)
        XCTAssertNil(appearance.timestamp)
        XCTAssertEqual(appearance.detailLine, "S4 · E4 · “Dear Billy” · 2022")
        XCTAssertEqual(appearance.sourceURL?.host(), "www.tunefind.com")
    }

    func testAppearanceWithoutTitleIsDropped() throws {
        let json = try XCTUnwrap(JSONValue.parse(#"{"appearances": [{"kind": "movie"}, {"title": "Drive", "kind": "film"}]}"#))
        let report = try XCTUnwrap(AppearanceReport(json: json, sources: []))
        XCTAssertEqual(report.appearances.map(\.title), ["Drive"])
        XCTAssertEqual(report.appearances.first?.kind, .movie)
    }

    func testRejectsNonWebSourceURL() throws {
        let json = try XCTUnwrap(JSONValue.parse(#"{"title": "X", "source_url": "javascript:alert(1)"}"#))
        XCTAssertNil(Appearance(json: json)?.sourceURL)
    }

    func testCandidates() throws {
        let json = try XCTUnwrap(JSONValue.parse("""
        {"candidates": [{"song": "Dancing On My Own", "artist": "Robyn", "confidence": "High",
          "why": "Kitchen dance scene.", "appearance": {"title": "Girls", "kind": "tv", "season": 2, "episode": 3}}],
         "note": "Add the year to narrow it down."}
        """))
        let report = try XCTUnwrap(RememberReport(query: "kitchen dance", json: json, sources: []))
        XCTAssertEqual(report.candidates.count, 1)
        XCTAssertEqual(report.candidates[0].confidence, .high)
        XCTAssertEqual(report.candidates[0].appearance?.title, "Girls")
        XCTAssertEqual(report.note, "Add the year to narrow it down.")
    }

    func testReportsSurviveSavingToHistory() throws {
        let report = AppearanceReport(appearances: [Appearance(title: "Drive", kind: .movie, year: 2011)],
                                      note: nil,
                                      sources: [SourceLink(url: URL(string: "https://example.com")!, title: "Example")])
        let data = try JSONEncoder().encode(report)
        XCTAssertEqual(try JSONDecoder().decode(AppearanceReport.self, from: data), report)
    }
}

final class ClaudeClientTests: XCTestCase {
    func testCollectJoinsTextAndGathersSources() throws {
        let response = try XCTUnwrap(JSONValue.parse("""
        {"content": [
          {"type": "text", "text": "Let me search."},
          {"type": "server_tool_use", "id": "srvtoolu_1", "name": "web_search", "input": {"query": "song tunefind"}},
          {"type": "web_search_tool_result", "tool_use_id": "srvtoolu_1", "content": [
             {"type": "web_search_result", "url": "https://www.tunefind.com/song/1", "title": "Tunefind", "encrypted_content": "abc", "page_age": null}
          ]},
          {"type": "text", "text": "{\\"appearances\\": ["},
          {"type": "text", "text": "{\\"title\\": \\"Drive\\", \\"kind\\": \\"movie\\"}", "citations": [
             {"type": "web_search_result_location", "url": "https://www.imdb.com/title/tt0780504/soundtrack", "title": "IMDb", "encrypted_index": "x", "cited_text": "Drive"}
          ]},
          {"type": "text", "text": "], \\"note\\": null}"}
        ], "stop_reason": "end_turn"}
        """))
        let reply = ClaudeClient.collect(content: response["content"]?.arrayValue ?? [])
        XCTAssertEqual(reply.sources.map(\.host), ["tunefind.com", "imdb.com"])
        let json = try XCTUnwrap(JSONExtraction.object(in: reply.text))
        XCTAssertEqual(AppearanceReport(json: json, sources: [])?.appearances.first?.title, "Drive")
    }

    func testRequestBodyUsesWebSearchTool() throws {
        let body = ClaudeClient.requestBody(model: "claude-sonnet-5-5", system: "s", messages: [], maxSearches: 5)
        let encoded = try XCTUnwrap(String(data: JSONEncoder().encode(body), encoding: .utf8))
        XCTAssertTrue(encoded.contains("\"web_search_20250305\""))
        XCTAssertTrue(encoded.contains("\"max_uses\":5"))
        XCTAssertTrue(encoded.contains("\"max_tokens\":4096"))
    }

    func testPausedContentRoundTripsUnchanged() throws {
        let original = #"{"type":"web_search_tool_result","content":[{"encrypted_content":"Eqg==","page_age":null,"rank":3}]}"#
        let value = try XCTUnwrap(JSONValue.parse(original))
        let again = try JSONValue.parse(JSONEncoder().encode(value))
        XCTAssertEqual(value, again)
    }

    func testErrorMessages() {
        XCTAssertTrue(ClaudeClient.describe(status: 401, body: .null).contains("API key"))
        let credit = JSONValue.object(["error": .object(["message": .string("Your credit balance is too low")])])
        XCTAssertTrue(ClaudeClient.describe(status: 400, body: credit).contains("out of credit"))
    }
}

final class ITunesLookupTests: XCTestCase {
    func testEnrichPicksMatchingTrack() throws {
        let data = Data("""
        {"resultCount": 2, "results": [
          {"trackName": "Something Else", "previewUrl": "https://audio.example/wrong.m4a"},
          {"trackName": "Dancing On My Own (Radio Edit)", "previewUrl": "https://audio.example/right.m4a",
           "artworkUrl100": "https://art.example/100x100bb.jpg", "trackViewUrl": "https://music.apple.com/x"}
        ]}
        """.utf8)
        let song = ITunesLookup.enrich(SongInfo(title: "Dancing On My Own", artist: "Robyn"), from: data)
        XCTAssertEqual(song.previewURL?.lastPathComponent, "right.m4a")
        XCTAssertEqual(song.artworkURL?.absoluteString, "https://art.example/600x600bb.jpg")
        XCTAssertNotNil(song.appleMusicURL)
    }

    func testEnrichKeepsShazamValues() {
        let shazamArt = URL(string: "https://shazam.example/art.jpg")!
        let data = Data(#"{"results": [{"trackName": "A", "artworkUrl100": "https://art.example/100x100bb.jpg"}]}"#.utf8)
        let song = ITunesLookup.enrich(SongInfo(title: "A", artist: "B", artworkURL: shazamArt), from: data)
        XCTAssertEqual(song.artworkURL, shazamArt)
    }
}
