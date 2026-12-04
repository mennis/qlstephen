/// A small Go lexer for syntax highlighting.
///
/// It does not parse. It finds comments, strings, runes, numbers, keywords
/// and predeclared identifiers, plus the names declared by top-level `func`
/// declarations and by `type` declarations. Everything else, which is
/// operators, punctuation and ordinary identifiers, is left plain.
public enum GoLexer {
    public enum Kind: String, Sendable {
        case comment, string, rune, number, keyword, type, builtin, constant
        /// The name in a top-level func or method declaration.
        case function
        /// The name in a type declaration.
        case typeName
    }

    public struct Token: Equatable, Sendable {
        public var kind: Kind
        /// Byte offsets into the source's UTF-8.
        public var range: Range<Int>
    }

    static let keywords: Set<String> = [
        "break", "case", "chan", "const", "continue", "default", "defer",
        "else", "fallthrough", "for", "func", "go", "goto", "if", "import",
        "interface", "map", "package", "range", "return", "select", "struct",
        "switch", "type", "var",
    ]

    static let types: Set<String> = [
        "any", "bool", "byte", "comparable", "complex64", "complex128",
        "error", "float32", "float64", "int", "int8", "int16", "int32",
        "int64", "rune", "string", "uint", "uint8", "uint16", "uint32",
        "uint64", "uintptr",
    ]

    static let builtins: Set<String> = [
        "append", "cap", "clear", "close", "complex", "copy", "delete",
        "imag", "len", "make", "max", "min", "new", "panic", "print",
        "println", "real", "recover",
    ]

    static let constants: Set<String> = ["true", "false", "iota", "nil"]

    /// What the lexer expects next while reading a declaration's header.
    private enum Declaration {
        case none
        /// After `func` in column 0: a name, or a receiver in parentheses.
        case funcName
        /// Inside a method receiver, at the given parenthesis depth.
        case receiver(depth: Int)
        /// After the `type` keyword: a name.
        case typeName
    }

    /// The tokens in `source`, in order. Bytes not covered are plain.
    public static func tokens(in source: String) -> [Token] {
        let s = Array(source.utf8)
        let n = s.count
        func at(_ i: Int) -> UInt8 { i < n ? s[i] : 0 }

        var tokens: [Token] = []
        var i = 0
        var atLineStart = true
        var declaration = Declaration.none

        while i < n {
            let c = s[i]
            let start = i

            if c == UInt8(ascii: "\n") {
                atLineStart = true
                declaration = .none
                i += 1
                continue
            }
            if c == UInt8(ascii: " ") || c == UInt8(ascii: "\t") || c == UInt8(ascii: "\r") {
                i += 1
                continue
            }
            let wasAtLineStart = atLineStart
            atLineStart = false

            // Comments do not interrupt a declaration header.
            if c == UInt8(ascii: "/") && at(i + 1) == UInt8(ascii: "/") {
                while i < n && s[i] != UInt8(ascii: "\n") { i += 1 }
                tokens.append(Token(kind: .comment, range: start..<i))
                continue
            }
            if c == UInt8(ascii: "/") && at(i + 1) == UInt8(ascii: "*") {
                i += 2
                while i < n && !(s[i] == UInt8(ascii: "*") && at(i + 1) == UInt8(ascii: "/")) { i += 1 }
                i = min(i + 2, n)
                tokens.append(Token(kind: .comment, range: start..<i))
                continue
            }

            // Interpreted strings and runes end at their quote or the line's end.
            if c == UInt8(ascii: "\"") || c == UInt8(ascii: "'") {
                i += 1
                while i < n && s[i] != c && s[i] != UInt8(ascii: "\n") {
                    if s[i] == UInt8(ascii: "\\") && at(i + 1) != UInt8(ascii: "\n") { i += 1 }
                    i += 1
                }
                if i < n && s[i] == c { i += 1 }
                tokens.append(Token(kind: c == UInt8(ascii: "\"") ? .string : .rune, range: min(start, n)..<min(i, n)))
                declaration = .none
                continue
            }

            // Raw strings may span lines.
            if c == UInt8(ascii: "`") {
                i += 1
                while i < n && s[i] != UInt8(ascii: "`") { i += 1 }
                i = min(i + 1, n)
                tokens.append(Token(kind: .string, range: start..<i))
                declaration = .none
                continue
            }

            // Numbers: decimal, 0x, 0o and 0b forms, '_' separators,
            // exponents and the imaginary suffix. A '.' starts a number
            // only when a digit follows it.
            if isDigit(c) || (c == UInt8(ascii: ".") && isDigit(at(i + 1))) {
                let hex = c == UInt8(ascii: "0") && (at(i + 1) | 0x20) == UInt8(ascii: "x")
                while i < n {
                    let d = s[i]
                    if isDigit(d) || isASCIILetter(d) || d == UInt8(ascii: "_") || d == UInt8(ascii: ".") {
                        i += 1
                        continue
                    }
                    let previous = s[i - 1] | 0x20
                    let afterExponent = hex ? previous == UInt8(ascii: "p") : previous == UInt8(ascii: "e")
                    if afterExponent && (d == UInt8(ascii: "+") || d == UInt8(ascii: "-")) {
                        i += 1
                        continue
                    }
                    break
                }
                tokens.append(Token(kind: .number, range: start..<i))
                declaration = .none
                continue
            }

            if isIdentifierStart(c) {
                while i < n && isIdentifierPart(s[i]) { i += 1 }
                let word = String(decoding: s[start..<i], as: UTF8.self)

                var kind: Kind?
                switch declaration {
                case .funcName:
                    kind = .function
                    declaration = .none
                case .typeName:
                    kind = .typeName
                    declaration = .none
                case .none, .receiver:
                    kind = classify(word, followedByCall: nextNonBlank(s, from: i) == UInt8(ascii: "("))
                }
                if let kind {
                    tokens.append(Token(kind: kind, range: start..<i))
                }

                // Func literals are never in column 0, so only declarations
                // reach this.
                if kind == .keyword && word == "func" && wasAtLineStart {
                    declaration = .funcName
                } else if kind == .keyword && word == "type" {
                    declaration = .typeName
                }
                continue
            }

            // Punctuation. Only parentheses inside a receiver keep a
            // declaration header going.
            switch declaration {
            case .funcName where c == UInt8(ascii: "("):
                declaration = .receiver(depth: 1)
            case .receiver(let depth):
                if c == UInt8(ascii: "(") {
                    declaration = .receiver(depth: depth + 1)
                } else if c == UInt8(ascii: ")") {
                    declaration = depth == 1 ? .funcName : .receiver(depth: depth - 1)
                }
            default:
                declaration = .none
            }
            i += 1
        }
        return tokens
    }

    static func classify(_ word: String, followedByCall: Bool) -> Kind? {
        if keywords.contains(word) { return .keyword }
        if types.contains(word) { return .type }
        if constants.contains(word) { return .constant }
        // A variable named len or max stays plain; only calls are builtins.
        if followedByCall && builtins.contains(word) { return .builtin }
        return nil
    }

    private static func nextNonBlank(_ s: [UInt8], from index: Int) -> UInt8 {
        var i = index
        while i < s.count && (s[i] == UInt8(ascii: " ") || s[i] == UInt8(ascii: "\t")) { i += 1 }
        return i < s.count ? s[i] : 0
    }

    private static func isDigit(_ c: UInt8) -> Bool {
        c >= UInt8(ascii: "0") && c <= UInt8(ascii: "9")
    }

    private static func isASCIILetter(_ c: UInt8) -> Bool {
        (c | 0x20) >= UInt8(ascii: "a") && (c | 0x20) <= UInt8(ascii: "z")
    }

    /// Bytes of a multi-byte UTF-8 sequence count as letters: outside strings
    /// and comments, Go allows non-ASCII only in identifiers.
    private static func isIdentifierStart(_ c: UInt8) -> Bool {
        isASCIILetter(c) || c == UInt8(ascii: "_") || c >= 0x80
    }

    private static func isIdentifierPart(_ c: UInt8) -> Bool {
        isIdentifierStart(c) || isDigit(c)
    }
}
