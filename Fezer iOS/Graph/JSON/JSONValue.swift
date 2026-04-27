import Foundation

enum JSONValue: Codable, Hashable, Sendable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case null
    case array([JSONValue])
    case object([String: JSONValue])

    // MARK: - Codable

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil()                                { self = .null }
        else if let v = try? c.decode(Bool.self)        { self = .bool(v) }
        else if let v = try? c.decode(Double.self)      { self = .number(v) }
        else if let v = try? c.decode(String.self)      { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self)  { self = .array(v) }
        else if let v = try? c.decode([String: JSONValue].self) { self = .object(v) }
        else { self = .null }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .string(let v): try c.encode(v)
        case .number(let v): try c.encode(v)
        case .bool(let v):   try c.encode(v)
        case .null:          try c.encodeNil()
        case .array(let v):  try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }

    // MARK: - Factory

    static func from(_ v: String?) -> JSONValue   { v.map { .string($0) } ?? .null }
    static func from(_ v: UUID?) -> JSONValue     { v.map { .string($0.uuidString) } ?? .null }
    static func from(_ v: Double?) -> JSONValue   { v.map { .number($0) } ?? .null }
    static func from(_ v: Int?) -> JSONValue      { v.map { .number(Double($0)) } ?? .null }
    static func from(_ v: Bool?) -> JSONValue     { v.map { .bool($0) } ?? .null }
    static func from(_ v: Date?) -> JSONValue     { v.map { .string(Formatters.iso8601.string(from: $0)) } ?? .null }
    static func from(_ v: [String]?) -> JSONValue { v.map { .array($0.map { .string($0) }) } ?? .null }
    static func from(_ v: [Int]?) -> JSONValue    { v.map { .array($0.map { .number(Double($0)) }) } ?? .null }

    // MARK: - Accessors

    var stringValue: String?  { if case .string(let v) = self { return v }; return nil }
    var doubleValue: Double?  { if case .number(let v) = self { return v }; return nil }
    var intValue: Int?        { if case .number(let v) = self { return Int(exactly: v) }; return nil }
    var boolValue: Bool?      { if case .bool(let v) = self   { return v }; return nil }
    var uuidValue: UUID?      { stringValue.flatMap(UUID.init(uuidString:)) }
    var dateValue: Date?      { stringValue.flatMap(Formatters.parseISO8601Optional) }

    var arrayValue: [JSONValue]?          { if case .array(let v) = self  { return v }; return nil }
    var objectValue: [String: JSONValue]? { if case .object(let v) = self { return v }; return nil }

    var stringArray: [String] { arrayValue?.compactMap(\.stringValue) ?? [] }
    var intArray: [Int]       { arrayValue?.compactMap(\.intValue) ?? [] }

    var stringArrayOpt: [String]? {
        guard let a = arrayValue else { return nil }
        let r = a.compactMap(\.stringValue)
        return r.isEmpty ? nil : r
    }

    var intArrayOpt: [Int]? {
        guard let a = arrayValue else { return nil }
        let r = a.compactMap(\.intValue)
        return r.isEmpty ? nil : r
    }
}

// MARK: - Dictionary typed helpers

extension Dictionary where Key == String, Value == JSONValue {
    func string(_ k: String) -> String?   { self[k]?.stringValue }
    func double(_ k: String) -> Double?   { self[k]?.doubleValue }
    func int(_ k: String) -> Int?         { self[k]?.intValue }
    func bool(_ k: String) -> Bool?       { self[k]?.boolValue }
    func uuid(_ k: String) -> UUID?       { self[k]?.uuidValue }
    func date(_ k: String) -> Date?       { self[k]?.dateValue }
    func strings(_ k: String) -> [String] { self[k]?.stringArray ?? [] }
    func ints(_ k: String) -> [Int]       { self[k]?.intArray ?? [] }
    func stringsOpt(_ k: String) -> [String]? { self[k]?.stringArrayOpt }
    func intsOpt(_ k: String) -> [Int]?   { self[k]?.intArrayOpt }

    static func compact(_ raw: [String: JSONValue]) -> [String: JSONValue] {
        raw.filter { $0.value != .null }
    }

    var compact: [String: JSONValue] {
        filter { $0.value != .null }
    }
}

// MARK: - Literals

extension JSONValue: ExpressibleByStringLiteral {
    init(stringLiteral v: String) { self = .string(v) }
}
extension JSONValue: ExpressibleByFloatLiteral {
    init(floatLiteral v: Double) { self = .number(v) }
}
extension JSONValue: ExpressibleByIntegerLiteral {
    init(integerLiteral v: Int) { self = .number(Double(v)) }
}
extension JSONValue: ExpressibleByBooleanLiteral {
    init(booleanLiteral v: Bool) { self = .bool(v) }
}
extension JSONValue: ExpressibleByArrayLiteral {
    init(arrayLiteral elements: JSONValue...) { self = .array(elements) }
}
extension JSONValue: ExpressibleByDictionaryLiteral {
    init(dictionaryLiteral elements: (String, JSONValue)...) {
        self = .object(Dictionary(uniqueKeysWithValues: elements))
    }
}
