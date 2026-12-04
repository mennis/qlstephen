import Foundation
import Testing
@testable import QLStephenCore

@Suite struct TextFileTests {
    @Test func utf8() throws {
        let file = try TextFile.decode(Data("héllo\n".utf8), maxBytes: 100)
        #expect(file.text == "héllo\n")
        #expect(!file.isTruncated)
    }

    @Test func truncationInsideAMultiByteCharacter() throws {
        // "aé" is 61 C3 A9; reading 2 bytes cuts é in half.
        let file = try TextFile.decode(Data("aé!".utf8), maxBytes: 2)
        #expect(file.text == "a")
        #expect(file.isTruncated)
    }

    @Test func byteOrderMarks() throws {
        #expect(try TextFile.decode(Data([0xEF, 0xBB, 0xBF]) + Data("hi".utf8), maxBytes: 100).text == "hi")
        let utf16 = Data([0xFF, 0xFE]) + "hi".data(using: .utf16LittleEndian)!
        #expect(try TextFile.decode(utf16, maxBytes: 100).text == "hi")
    }

    @Test func binaryIsRejected() {
        #expect(throws: TextFile.LoadError.notText) {
            try TextFile.decode(Data([0x7F, 0x45, 0x4C, 0x46, 0x02, 0x01, 0x00, 0x00]), maxBytes: 100)
        }
        // Many control characters but no NUL.
        #expect(throws: TextFile.LoadError.notText) {
            try TextFile.decode(Data([0x01, 0x02, 0x03, 0x41, 0x42]), maxBytes: 100)
        }
    }

    @Test func latin1Fallback() throws {
        let file = try TextFile.decode(Data([0x63, 0x61, 0x66, 0xE9]), maxBytes: 100)
        #expect(file.text == "café")
    }

    @Test func escapeSequencesAreText() throws {
        // Coloured terminal output has ESC bytes.
        let file = try TextFile.decode(Data("\u{1B}[31mred\u{1B}[0m\n".utf8), maxBytes: 100)
        #expect(file.text.contains("red"))
    }

    @Test func dsStoreIsIgnored() {
        #expect(throws: TextFile.LoadError.ignored) {
            try TextFile.load(contentsOf: URL(fileURLWithPath: "/tmp/.DS_Store"), maxBytes: 100)
        }
    }

    @Test func loadReadsAtMostMaxBytes() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("qlstephen-\(UUID().uuidString).txt")
        try Data(repeating: UInt8(ascii: "a"), count: 50).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        let cut = try TextFile.load(contentsOf: url, maxBytes: 10)
        #expect(cut.text.count == 10)
        #expect(cut.isTruncated)
        let whole = try TextFile.load(contentsOf: url, maxBytes: 50)
        #expect(whole.text.count == 50)
        #expect(!whole.isTruncated)
    }
}

@Suite struct BadgeTests {
    @Test(arguments: [
        ("main.go", "", false, "GO"),
        ("notes.verylongextension", "", false, "TXT"),
        ("Makefile", "all:\n", false, "MAKE"),
        ("Dockerfile", "FROM x\n", false, "DOCKER"),
        ("build", "#!/bin/bash\n", true, "SHELL"),
        ("tool", "#!/usr/bin/env python3\n", true, "PYTHON"),
        ("tool", "#!/usr/bin/env -S deno run\n", true, "JS"),
        ("tool", "#!/opt/bin/janet\n", true, "JANET"),
        ("config", "<?xml version=\"1.0\"?>", false, "XML"),
        ("run", "echo hi\n", true, "SCRIPT"),
        ("README", "Hello\n", false, "TXT"),
    ])
    func label(name: String, text: String, executable: Bool, expected: String) {
        #expect(Badge.label(forFileNamed: name, text: text, isExecutable: executable) == expected)
    }
}

@Suite struct PreviewSettingsTests {
    @Test func defaultsAndRoundTrip() throws {
        let suite = "qlstephen-tests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(PreviewSettings.load(from: defaults).maxFileSize == PreviewSettings.defaultMaxFileSize)
        PreviewSettings(maxFileSize: 4096).save(to: defaults)
        #expect(PreviewSettings.load(from: defaults).maxFileSize == 4096)
    }
}
