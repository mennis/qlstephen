import Testing
@testable import QLStephenCore

/// The tokens in `source` as (kind, text) pairs, for readable expectations.
private func lex(_ source: String) -> [(GoLexer.Kind, String)] {
    let bytes = Array(source.utf8)
    return GoLexer.tokens(in: source).map {
        ($0.kind, String(decoding: bytes[$0.range], as: UTF8.self))
    }
}

private func expectTokens(_ source: String, _ expected: [(GoLexer.Kind, String)],
                          sourceLocation: SourceLocation = #_sourceLocation) {
    let actual = lex(source)
    #expect(actual.map(\.0) == expected.map(\.0), sourceLocation: sourceLocation)
    #expect(actual.map(\.1) == expected.map(\.1), sourceLocation: sourceLocation)
}

@Suite struct GoLexerTests {
    @Test func functionDeclaration() {
        expectTokens("func main() {\n\tfmt.Println(\"hi\")\n}\n", [
            (.keyword, "func"), (.function, "main"), (.string, "\"hi\""),
        ])
    }

    @Test func methodDeclarationSkipsReceiver() {
        expectTokens("func (s *Server[K, V]) Serve(ctx context.Context) error {", [
            (.keyword, "func"), (.function, "Serve"), (.type, "error"),
        ])
    }

    @Test func funcLiteralIsNotADeclaration() {
        expectTokens("\tgo func(n int) {}(3)", [
            (.keyword, "go"), (.keyword, "func"), (.type, "int"), (.number, "3"),
        ])
    }

    @Test func funcTypeInColumnZeroWithoutName() {
        // A malformed or partial line must not mark a later identifier.
        expectTokens("func\nx := 1", [(.keyword, "func"), (.number, "1")])
    }

    @Test func typeDeclarations() {
        expectTokens("type List[T any] struct{}", [
            (.keyword, "type"), (.typeName, "List"), (.type, "any"), (.keyword, "struct"),
        ])
        // A type switch's (type) is not a declaration.
        expectTokens("switch v := x.(type) {\ncase int:", [
            (.keyword, "switch"), (.keyword, "type"), (.keyword, "case"), (.type, "int"),
        ])
    }

    @Test func builtinsOnlyWhenCalled() {
        expectTokens("n := len(xs)\nlen := 3", [
            (.builtin, "len"), (.number, "3"),
        ])
    }

    @Test func comments() {
        expectTokens("x // trailing \"not a string\"\n/* a\nb */ y", [
            (.comment, "// trailing \"not a string\""), (.comment, "/* a\nb */"),
        ])
    }

    @Test func unterminatedBlockCommentRunsToEnd() {
        expectTokens("/* open", [(.comment, "/* open")])
    }

    @Test func strings() {
        expectTokens(#"s := "a\"b" + `raw` + 'x' + '\''"#, [
            (.string, #""a\"b""#), (.string, "`raw`"), (.rune, "'x'"), (.rune, #"'\''"#),
        ])
        expectTokens("q := `line1\nline2`", [(.string, "`line1\nline2`")])
    }

    @Test func unterminatedStringStopsAtLineEnd() {
        expectTokens("s := \"oops\nnil", [(.string, "\"oops"), (.constant, "nil")])
    }

    @Test func numbers() {
        expectTokens("a, b, c, d, e, f, g := 1_000, 0x1F, 0b101, 1.5e-3, .25, 0x1p-2, 3i", [
            (.number, "1_000"), (.number, "0x1F"), (.number, "0b101"), (.number, "1.5e-3"),
            (.number, ".25"), (.number, "0x1p-2"), (.number, "3i"),
        ])
        // In hex, e is a digit: 0x1E+2 is an addition.
        expectTokens("0x1E+2", [(.number, "0x1E"), (.number, "2")])
    }

    @Test func variadicDotsAreNotNumbers() {
        expectTokens("f(xs...)", [])
    }

    @Test func unicodeIdentifiers() {
        expectTokens("var größe = nil", [(.keyword, "var"), (.constant, "nil")])
    }

    @Test func keywordsTypesConstants() {
        expectTokens("var ok bool = true", [
            (.keyword, "var"), (.type, "bool"), (.constant, "true"),
        ])
    }
}

@Suite struct GoHTMLTests {
    @Test func escapesAndNumbersLines() {
        let html = GoHTML.body(source: "a := b < c && d > \"&\"\nx")
        #expect(html == #"<span class="ln">a := b &lt; c &amp;&amp; d &gt; <span class="st">&quot;&amp;&quot;</span></span>"#
            + #"<span class="ln">x</span>"#)
    }

    @Test func multiLineTokensAreSplitPerLine() {
        let html = GoHTML.body(source: "/* a\nb */")
        #expect(html == #"<span class="ln"><span class="cm">/* a</span></span>"#
            + #"<span class="ln"><span class="cm">b */</span></span>"#)
    }

    @Test func crlfLineEndings() {
        let html = GoHTML.body(source: "a\r\nb\r\n")
        #expect(html == #"<span class="ln">a</span><span class="ln">b</span><span class="ln"></span>"#)
    }

    @Test func noNewlinesBetweenLineBlocks() {
        // Inside pre, a newline between block-level lines renders as an
        // extra blank line.
        #expect(!GoHTML.body(source: "a\nb\n\nc").contains("\n"))
        // A newline inside a token, such as a raw string, is split out too.
        #expect(!GoHTML.body(source: "x := `a\nb`").contains("\n"))
    }

    @Test func documentNotesTruncation() {
        let full = String(decoding: GoHTML.document(source: "x", title: "<t>", isTruncated: false), as: UTF8.self)
        let cut = String(decoding: GoHTML.document(source: "x", title: "<t>", isTruncated: true), as: UTF8.self)
        #expect(full.contains("<title>&lt;t&gt;</title>"))
        #expect(!full.contains("truncated"))
        #expect(cut.contains("Preview truncated"))
    }
}
