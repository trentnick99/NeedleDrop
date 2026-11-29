import Foundation

/// Minimal Claude Messages API client with the server-side web search tool.
/// Docs: https://platform.claude.com/docs/en/agents-and-tools/tool-use/web-search-tool
struct ClaudeClient: Sendable {
    struct APIError: LocalizedError, Equatable {
        let message: String
        var errorDescription: String? { message }
    }

    struct Reply: Equatable {
        var text: String
        var sources: [SourceLink]
    }

    var apiKey: String
    var model: String
    var endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    func search(system: String, prompt: String, maxSearches: Int = 5) async throws -> Reply {
        var messages: [JSONValue] = [.object(["role": .string("user"), "content": .string(prompt)])]
        var text = ""
        var sources: [SourceLink] = []

        // A long search turn can pause; the paused assistant message is sent back unchanged to continue.
        for _ in 0..<6 {
            let body = Self.requestBody(model: model, system: system, messages: messages, maxSearches: maxSearches)
            var request = URLRequest(url: endpoint)
            request.httpMethod = "POST"
            request.timeoutInterval = 180
            request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.httpBody = try JSONEncoder().encode(body)

            let result: (Data, URLResponse)
            do {
                result = try await URLSession.shared.data(for: request)
            } catch {
                throw APIError(message: "Couldn't reach Claude. Check your connection and try again.")
            }
            let (data, response) = result
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let json = (try? JSONValue.parse(data)) ?? .null
            guard status == 200 else { throw APIError(message: Self.describe(status: status, body: json)) }

            let content = json["content"]?.arrayValue ?? []
            let collected = Self.collect(content: content)
            text += collected.text
            for source in collected.sources where !sources.contains(where: { $0.url == source.url }) {
                sources.append(source)
            }

            if json["stop_reason"]?.stringValue == "pause_turn" {
                messages.append(.object(["role": .string("assistant"), "content": .array(content)]))
                continue
            }
            return Reply(text: text, sources: sources)
        }
        throw APIError(message: "The search took too long. Try again in a moment.")
    }

    static func requestBody(model: String, system: String, messages: [JSONValue], maxSearches: Int) -> JSONValue {
        .object([
            "model": .string(model),
            "max_tokens": .number(4096),
            "system": .string(system),
            "messages": .array(messages),
            "tools": .array([
                .object([
                    "type": .string("web_search_20250305"),
                    "name": .string("web_search"),
                    "max_uses": .number(Double(maxSearches)),
                ]),
            ]),
        ])
    }

    /// Joins the reply's text blocks (citations split text into several) and gathers the searched pages.
    static func collect(content: [JSONValue]) -> Reply {
        var text = ""
        var sources: [SourceLink] = []
        func add(_ urlString: String?, _ title: String?) {
            guard let urlString, let url = URL(string: urlString), url.scheme?.hasPrefix("http") == true,
                  !sources.contains(where: { $0.url == url }) else { return }
            sources.append(SourceLink(url: url, title: title ?? url.absoluteString))
        }
        for block in content {
            switch block["type"]?.stringValue {
            case "text":
                if case .string(let piece) = block["text"] ?? .null { text += piece }
                for citation in block["citations"]?.arrayValue ?? [] {
                    add(citation["url"]?.stringValue, citation["title"]?.stringValue)
                }
            case "web_search_tool_result":
                for result in block["content"]?.arrayValue ?? [] {
                    add(result["url"]?.stringValue, result["title"]?.stringValue)
                }
            default:
                break
            }
        }
        return Reply(text: text, sources: sources)
    }

    static func describe(status: Int, body: JSONValue) -> String {
        let detail = body["error"]?["message"]?.stringValue
        switch status {
        case 401: return "Claude didn't accept that API key. Check it in Settings."
        case 403: return "This API key isn't allowed to do that. \(detail ?? "")"
        case 429: return "Too many requests right now. Wait a moment and try again."
        case 529, 503: return "Claude is busy right now. Try again in a minute."
        case 400:
            if let detail, detail.lowercased().contains("credit") {
                return "Your Claude API account is out of credit. Add credit at console.anthropic.com."
            }
            return "Claude couldn't handle the request: \(detail ?? "unknown error")"
        default:
            return "Claude returned an error (\(status))\(detail.map { ": \($0)" } ?? ".")"
        }
    }
}
