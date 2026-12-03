import Foundation

public enum VDFParseError: Error, Equatable, Sendable {
    case invalidUTF8
    case unexpectedEndOfFile
    case unterminatedString
    case unexpectedToken(String)
    case maxDepthExceeded
}

public struct VDFEntry: Equatable, Sendable {
    public let key: String
    public let value: VDFValue

    public init(key: String, value: VDFValue) {
        self.key = key
        self.value = value
    }
}

public enum VDFValue: Equatable, Sendable {
    case string(String)
    case object([VDFEntry])

    public var entries: [VDFEntry] {
        switch self {
        case .string:
            return []
        case .object(let entries):
            return entries
        }
    }

    public var stringValue: String? {
        switch self {
        case .string(let value):
            return value
        case .object:
            return nil
        }
    }

    public func value(forKeyCaseInsensitive key: String) -> VDFValue? {
        guard case .object(let entries) = self else {
            return nil
        }
        return entries.first {
            $0.key.compare(key, options: .caseInsensitive) == .orderedSame
        }?.value
    }

    public func stringValue(forKeyCaseInsensitive key: String) -> String? {
        value(forKeyCaseInsensitive: key)?.stringValue
    }

    public func objectEntries(forKeyCaseInsensitive key: String) -> [VDFEntry]? {
        guard case .object(let entries) = value(forKeyCaseInsensitive: key) else {
            return nil
        }
        return entries
    }
}

public struct VDFParser: Sendable {
    public static let maxNestingDepth: Int = 64

    public static func parse(_ text: String) throws -> VDFValue {
        var scanner = Scanner(text: text)
        let entries = try scanner.parseEntries(stopAtClosingBrace: false, depth: 0)
        return .object(entries)
    }

    public static func parse(data: Data) throws -> VDFValue {
        guard let text = String(data: data, encoding: .utf8) else {
            throw VDFParseError.invalidUTF8
        }
        return try parse(text)
    }

    private struct Scanner {
        private let scalars: [UnicodeScalar]
        private var index: Int

        init(text: String) {
            let view = Array(text.unicodeScalars)
            if view.first == "\u{FEFF}" {
                self.scalars = view
                self.index = 1
            } else {
                self.scalars = view
                self.index = 0
            }
        }

        private var isAtEnd: Bool {
            index >= scalars.count
        }

        private var current: UnicodeScalar? {
            isAtEnd ? nil : scalars[index]
        }

        private var next: UnicodeScalar? {
            let nextIndex = index + 1
            return nextIndex < scalars.count ? scalars[nextIndex] : nil
        }

        mutating func parseEntries(
            stopAtClosingBrace: Bool,
            depth: Int
        ) throws -> [VDFEntry] {
            var entries: [VDFEntry] = []

            while true {
                skipWhitespaceAndComments()

                guard let scalar = current else {
                    if stopAtClosingBrace {
                        throw VDFParseError.unexpectedEndOfFile
                    }
                    return entries
                }

                if scalar == "}" {
                    if stopAtClosingBrace {
                        index += 1
                        return entries
                    }
                    throw VDFParseError.unexpectedToken("}")
                }

                if scalar == "{" {
                    throw VDFParseError.unexpectedToken("{")
                }

                let key = try readStringToken()

                skipWhitespaceAndComments()

                guard let valueScalar = current else {
                    throw VDFParseError.unexpectedEndOfFile
                }

                if valueScalar == "{" {
                    index += 1
                    let nextDepth = depth + 1
                    guard nextDepth <= VDFParser.maxNestingDepth else {
                        throw VDFParseError.maxDepthExceeded
                    }
                    let nested = try parseEntries(stopAtClosingBrace: true, depth: nextDepth)
                    entries.append(VDFEntry(key: key, value: .object(nested)))
                } else if valueScalar == "}" {
                    throw VDFParseError.unexpectedToken("}")
                } else {
                    let value = try readStringToken()
                    entries.append(VDFEntry(key: key, value: .string(value)))
                }
            }
        }

        private mutating func skipWhitespaceAndComments() {
            while let scalar = current {
                if isWhitespace(scalar) {
                    index += 1
                    continue
                }

                if scalar == "/" && next == "/" {
                    index += 2
                    while let commentScalar = current {
                        index += 1
                        if commentScalar == "\n" {
                            break
                        }
                    }
                    continue
                }

                break
            }
        }

        private mutating func readStringToken() throws -> String {
            guard let scalar = current else {
                throw VDFParseError.unexpectedEndOfFile
            }
            if scalar == "\"" {
                return try readQuotedString()
            }
            return readUnquotedString()
        }

        private mutating func readQuotedString() throws -> String {
            // Consume opening quote
            index += 1
            var buffer = String.UnicodeScalarView()

            while let scalar = current {
                if scalar == "\"" {
                    index += 1
                    return String(buffer)
                }

                if scalar == "\\" {
                    index += 1
                    guard let escaped = current else {
                        throw VDFParseError.unterminatedString
                    }
                    index += 1
                    switch escaped {
                    case "\"":
                        buffer.append("\"")
                    case "\\":
                        buffer.append("\\")
                    case "n":
                        buffer.append("\n")
                    case "t":
                        buffer.append("\t")
                    case "r":
                        buffer.append("\r")
                    default:
                        buffer.append("\\")
                        buffer.append(escaped)
                    }
                    continue
                }

                buffer.append(scalar)
                index += 1
            }

            throw VDFParseError.unterminatedString
        }

        private mutating func readUnquotedString() -> String {
            var buffer = String.UnicodeScalarView()

            while let scalar = current {
                if isWhitespace(scalar) || scalar == "{" || scalar == "}" || scalar == "\"" {
                    break
                }
                if scalar == "/" && next == "/" {
                    break
                }
                buffer.append(scalar)
                index += 1
            }

            return String(buffer)
        }

        private func isWhitespace(_ scalar: UnicodeScalar) -> Bool {
            switch scalar.value {
            case 0x09, 0x0A, 0x0B, 0x0C, 0x0D, 0x20:
                return true
            default:
                return false
            }
        }
    }
}
