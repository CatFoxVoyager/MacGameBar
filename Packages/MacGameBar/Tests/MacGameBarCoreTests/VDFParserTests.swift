import Foundation
import Testing
import MacGameBarCore

@Suite("VDFParser KeyValues Tokenizer & Recursive-Descent Tests")
struct VDFParserTests {
    @Test("Parses nested sections, quoted and unquoted tokens, CRLF and LF, preserving order and case-insensitive lookup")
    func parsesNestedSectionsQuotedUnquotedAndLineEndings() throws {
        let input = """
        "libraryfolders"\r
        {\r
            // Unquoted numeric key and quoted object values\r
            0\r
            {\r
                path "/Users/player/Library/Application Support/Steam"\r
                "Label" "Internal SSD"\r
                mounted 1\r
            }\r
            "1"\n
            {\n
                "path" "/Volumes/GameSSD/SteamLibrary"\n
                "label" ""\n
                "mounted" "1"\n
            }\n
        }\n
        """

        let root = try VDFParser.parse(input)
        let folders = try #require(root.objectEntries(forKeyCaseInsensitive: "LibraryFolders"))
        #expect(folders.map(\.key) == ["0", "1"])

        #expect(folders[0].value.stringValue(forKeyCaseInsensitive: "PATH") == "/Users/player/Library/Application Support/Steam")
        #expect(folders[0].value.stringValue(forKeyCaseInsensitive: "label") == "Internal SSD")
        #expect(folders[0].value.stringValue(forKeyCaseInsensitive: "MOUNTED") == "1")

        #expect(folders[1].value.stringValue(forKeyCaseInsensitive: "path") == "/Volumes/GameSSD/SteamLibrary")
        #expect(folders[1].value.stringValue(forKeyCaseInsensitive: "label") == "")
        #expect(folders[1].value.stringValue(forKeyCaseInsensitive: "mounted") == "1")
    }

    @Test("Decodes escaped quotes, backslashes, newlines, and tabs cleanly inside quoted strings")
    func decodesQuotedEscapeSequences() throws {
        let input = #"""
        "AppState"
        {
            "name" "Portal \"2\": Test\\Edition"
            "notes" "Line1\n\tLine2\rDone"
            "windowsPath" "D:\\Games\\SteamLibrary"
        }
        """#

        let root = try VDFParser.parse(input)
        let appState = try #require(root.value(forKeyCaseInsensitive: "appstate"))
        #expect(appState.stringValue(forKeyCaseInsensitive: "name") == "Portal \"2\": Test\\Edition")
        #expect(appState.stringValue(forKeyCaseInsensitive: "notes") == "Line1\n\tLine2\rDone")
        #expect(appState.stringValue(forKeyCaseInsensitive: "windowsPath") == "D:\\Games\\SteamLibrary")
    }

    @Test("Ignores double-slash line comments outside strings while preserving URLs inside quotes")
    func preservesDoubleSlashesInsideQuotesAndStripsCommentsOutside() throws {
        let input = """
        // Leading comment
        "Links" // Section comment
        {
            "cdn" "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/620/header.jpg" // trailing comment
            "launch" "steam://rungameid/620"
            unquotedKey unquotedVal//inline-comment-no-space
        }
        // Final comment without trailing newline
        """

        let root = try VDFParser.parse(input)
        let links = try #require(root.value(forKeyCaseInsensitive: "links"))
        #expect(
            links.stringValue(forKeyCaseInsensitive: "cdn")
                == "https://shared.fastly.steamstatic.com/store_item_assets/steam/apps/620/header.jpg"
        )
        #expect(links.stringValue(forKeyCaseInsensitive: "launch") == "steam://rungameid/620")
        #expect(links.stringValue(forKeyCaseInsensitive: "unquotedKey") == "unquotedVal")
    }

    @Test("Strips UTF-8 BOM cleanly from raw Data and String and rejects invalid UTF-8 bytes")
    func handlesUTF8BOMAndInvalidUTF8Data() throws {
        let body = "\"AppState\" { \"appid\" \"620\" }"
        let bomString = "\u{FEFF}" + body
        let parsedFromString = try VDFParser.parse(bomString)
        #expect(
            parsedFromString
                .value(forKeyCaseInsensitive: "AppState")?
                .stringValue(forKeyCaseInsensitive: "appid") == "620"
        )

        var bomData = Data([0xEF, 0xBB, 0xBF])
        bomData.append(Data(body.utf8))
        let parsedFromData = try VDFParser.parse(data: bomData)
        #expect(
            parsedFromData
                .value(forKeyCaseInsensitive: "AppState")?
                .stringValue(forKeyCaseInsensitive: "appid") == "620"
        )

        let invalidUTF8 = Data([0xFF, 0xFE, 0xFD])
        #expect(throws: VDFParseError.invalidUTF8) {
            _ = try VDFParser.parse(data: invalidUTF8)
        }
    }

    @Test("Throws explicit VDFParseError on malformed inputs and enforces 64-level nesting depth cap")
    func throwsExplicitErrorsOnMalformedInputsAndMaxDepth() throws {
        #expect(throws: VDFParseError.unterminatedString) {
            _ = try VDFParser.parse("\"key\" \"unterminated")
        }

        #expect(throws: VDFParseError.unterminatedString) {
            _ = try VDFParser.parse("\"key\" \"trailingEscape\\")
        }

        #expect(throws: VDFParseError.unexpectedToken("}")) {
            _ = try VDFParser.parse("\"key\" \"value\" }")
        }

        #expect(throws: VDFParseError.unexpectedToken("{")) {
            _ = try VDFParser.parse("{ \"key\" \"value\" }")
        }

        #expect(throws: VDFParseError.unexpectedToken("}")) {
            _ = try VDFParser.parse("\"root\" { \"missingValue\" }")
        }

        #expect(throws: VDFParseError.unexpectedEndOfFile) {
            _ = try VDFParser.parse("\"root\" { \"a\" \"b\"")
        }

        #expect(throws: VDFParseError.unexpectedEndOfFile) {
            _ = try VDFParser.parse("\"orphanKey\"")
        }

        // Exact 64 nested levels succeeds
        let depth64 = makeNestedVDF(depth: VDFParser.maxNestingDepth)
        let parsed64 = try VDFParser.parse(depth64)
        #expect(parsed64.value(forKeyCaseInsensitive: "n0") != nil)

        // 65 nested levels exceeds cap and fails safely
        let depth65 = makeNestedVDF(depth: VDFParser.maxNestingDepth + 1)
        #expect(throws: VDFParseError.maxDepthExceeded) {
            _ = try VDFParser.parse(depth65)
        }
    }

    private func makeNestedVDF(depth: Int) -> String {
        var result = ""
        for level in 0..<depth {
            result += "\"n\(level)\" { "
        }
        result += "\"leaf\" \"ok\""
        for _ in 0..<depth {
            result += " }"
        }
        return result
    }
}
