import Foundation

/// Renders Go source as a self-contained HTML page with syntax highlighting,
/// line numbers, and colours for both light and dark appearance.
public enum GoHTML {
    /// Whether QLStephen highlights the file with this name as Go.
    public static func handles(fileNamed name: String) -> Bool {
        (name as NSString).pathExtension.lowercased() == "go"
    }

    public static func document(source: String, title: String, isTruncated: Bool) -> Data {
        var html = """
        <!DOCTYPE html>
        <html><head><meta charset="utf-8">
        <meta name="color-scheme" content="light dark">
        <title>\(escaped(title))</title>
        <style>\(css)</style>
        </head>
        <body><pre>
        """
        html += body(source: source)
        html += "</pre>"
        if isTruncated {
            html += #"<p class="note">Preview truncated. Raise the limit in the QLStephen app to see more.</p>"#
        }
        html += "</body></html>\n"
        return Data(html.utf8)
    }

    /// The highlighted source: one block `span.ln` per line, so CSS can number
    /// the lines, with tokens that span lines split at each line's end. The
    /// blocks break the lines, so no newline goes between them: inside `pre`
    /// it would add a blank line after each one.
    public static func body(source: String) -> String {
        let source = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let bytes = Array(source.utf8)
        var out = #"<span class="ln">"#
        out.reserveCapacity(bytes.count * 2)

        func emit(_ range: Range<Int>, cssClass: String?) {
            let text = String(decoding: bytes[range], as: UTF8.self)
            var first = true
            for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
                if !first {
                    out += "</span><span class=\"ln\">"
                }
                first = false
                guard !line.isEmpty else { continue }
                if let cssClass {
                    out += "<span class=\"\(cssClass)\">\(escaped(line))</span>"
                } else {
                    out += escaped(line)
                }
            }
        }

        var position = 0
        for token in GoLexer.tokens(in: source) {
            if position < token.range.lowerBound {
                emit(position..<token.range.lowerBound, cssClass: nil)
            }
            emit(token.range, cssClass: cssClass(for: token.kind))
            position = token.range.upperBound
        }
        if position < bytes.count {
            emit(position..<bytes.count, cssClass: nil)
        }
        out += "</span>"
        return out
    }

    static func cssClass(for kind: GoLexer.Kind) -> String {
        switch kind {
        case .comment: "cm"
        case .string, .rune: "st"
        case .number: "nu"
        case .keyword: "kw"
        case .type: "ty"
        case .builtin: "bi"
        case .constant: "co"
        case .function: "fn"
        case .typeName: "tn"
        }
    }

    static func escaped(_ text: some StringProtocol) -> String {
        var out = ""
        out.reserveCapacity(text.utf8.count)
        for character in text.unicodeScalars {
            switch character {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\"": out += "&quot;"
            default: out.unicodeScalars.append(character)
            }
        }
        return out
    }

    // Colours follow GitHub's light and dark themes.
    static let css = """
    :root { --bg:#ffffff; --fg:#1f2328; --gutter:#8c959f; --cm:#59636e; --st:#0a3069;
      --nu:#0550ae; --kw:#cf222e; --ty:#953800; --bi:#8250df; --co:#0550ae; --fn:#6639ba; }
    @media (prefers-color-scheme: dark) { :root { --bg:#0d1117; --fg:#e6edf3; --gutter:#6e7681;
      --cm:#8b949e; --st:#a5d6ff; --nu:#79c0ff; --kw:#ff7b72; --ty:#ffa657; --bi:#d2a8ff;
      --co:#79c0ff; --fn:#d2a8ff; } }
    html, body { margin:0; background:var(--bg); color:var(--fg); }
    pre { margin:0; padding:8px 0; font:12px/1.5 ui-monospace, SFMono-Regular, Menlo, monospace;
      tab-size:4; counter-reset:line; }
    .ln { display:block; padding-right:16px; white-space:pre; }
    .ln::before { counter-increment:line; content:counter(line); display:inline-block;
      width:4ch; margin-right:16px; text-align:right; color:var(--gutter); user-select:none; }
    .cm { color:var(--cm); font-style:italic; } .st { color:var(--st); } .nu { color:var(--nu); }
    .kw { color:var(--kw); } .ty, .tn { color:var(--ty); } .bi { color:var(--bi); }
    .co { color:var(--co); } .fn { color:var(--fn); font-weight:600; }
    .note { margin:0; padding:8px 16px; font:italic 12px -apple-system, sans-serif; color:var(--gutter); }
    """
}
