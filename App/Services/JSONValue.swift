import Foundation

/// A loosely typed JSON value. Used for Claude API messages, which must be sent back exactly as received
/// (including fields this app doesn't model, such as encrypted search content).
enum JSONValue: Codable, Equatable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: JSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value):
            if value.rounded() == value, abs(value) < 1e15 {
                try container.encode(Int64(value))
            } else {
                try container.encode(value)
            }
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }

    subscript(key: String) -> JSONValue? {
        if case .object(let object) = self { return object[key] }
        return nil
    }

    var stringValue: String? {
        switch self {
        case .string(let value):
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty || trimmed.lowercased() == "null" { return nil }
            return trimmed
        case .number(let value):
            return value.rounded() == value ? String(Int64(value)) : String(value)
        default:
            return nil
        }
    }

    /// Accepts numbers and numeric strings ("2", "S2" is rejected), since model output isn't always strict.
    var intValue: Int? {
        switch self {
        case .number(let value): return Int(value)
        case .string(let value): return Int(value.trimmingCharacters(in: .whitespacesAndNewlines))
        default: return nil
        }
    }

    var arrayValue: [JSONValue]? {
        if case .array(let value) = self { return value }
        return nil
    }

    var objectValue: [String: JSONValue]? {
        if case .object(let value) = self { return value }
        return nil
    }

    static func parse(_ data: Data) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: data)
    }

    static func parse(_ text: String) -> JSONValue? {
        guard let data = text.data(using: .utf8) else { return nil }
        return try? parse(data)
    }
}

enum JSONExtraction {
    /// Finds the JSON object in a model reply that may include prose or code fences around it.
    static func object(in text: String) -> JSONValue? {
        var candidates: [String] = []
        // 1. Fenced blocks, last one first (the answer usually comes last).
        let parts = text.components(separatedBy: "```")
        if parts.count >= 3 {
            for index in stride(from: parts.count - 2, through: 1, by: -2) {
                var block = parts[index]
                if block.hasPrefix("json") { block.removeFirst(4) }
                candidates.append(block)
            }
        }
        // 2. Widest span from the first "{" to the last "}".
        if let first = text.firstIndex(of: "{"), let last = text.lastIndex(of: "}"), first < last {
            candidates.append(String(text[first...last]))
        }
        // 3. Every "{" that starts a line, from the end, up to the last "}".
        if let last = text.lastIndex(of: "}") {
            var index = text.endIndex
            while let start = text[..<index].lastIndex(of: "{") {
                if start < last { candidates.append(String(text[start...last])) }
                index = start
                if candidates.count > 40 { break }
            }
        }
        for candidate in candidates {
            if let value = JSONValue.parse(candidate.trimmingCharacters(in: .whitespacesAndNewlines)),
               case .object = value {
                return value
            }
        }
        return nil
    }
}
