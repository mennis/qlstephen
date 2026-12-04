import Foundation

/// The label shown on a file's thumbnail, such as "GO" or "MAKE".
public enum Badge {
    /// Labels for the interpreters named in a `#!` line.
    private static let interpreters: [String: String] = [
        "sh": "shell", "bash": "shell", "zsh": "shell", "ksh": "shell",
        "dash": "shell", "fish": "shell", "csh": "shell", "tcsh": "shell",
        "python": "python", "ruby": "ruby", "perl": "perl", "php": "php",
        "node": "js", "deno": "js", "bun": "js",
        "osascript": "applescript", "swift": "swift", "lua": "lua",
        "awk": "awk", "tclsh": "tcl", "make": "make",
    ]

    /// Labels for files whose name, not extension, says what they are.
    private static let filenames: [String: String] = [
        "makefile": "make", "gnumakefile": "make",
        "dockerfile": "docker", "containerfile": "docker",
        "gemfile": "ruby", "rakefile": "ruby", "podfile": "ruby", "brewfile": "ruby",
        "jenkinsfile": "groovy", "vagrantfile": "ruby",
    ]

    /// - Parameters:
    ///   - fileName: the file's name, with any extension.
    ///   - text: the start of the file's text.
    ///   - isExecutable: whether the file has an execute permission bit set.
    public static func label(forFileNamed fileName: String, text: String, isExecutable: Bool) -> String {
        let pathExtension = (fileName as NSString).pathExtension
        if !pathExtension.isEmpty {
            // A long extension does not fit on a thumbnail.
            if pathExtension.count < 10 {
                return pathExtension.uppercased()
            }
        } else {
            if let label = filenames[fileName.lowercased()] {
                return label.uppercased()
            }
            if let label = labelFromContents(text) {
                return label.uppercased()
            }
        }
        // The system text previewer labels plain text "TXT"; match it.
        return isExecutable ? "SCRIPT" : "TXT"
    }

    static func labelFromContents(_ text: String) -> String? {
        if text.hasPrefix("<?xml") { return "xml" }
        if text.hasPrefix("<?php") { return "php" }
        guard text.hasPrefix("#!") else { return nil }

        let firstLine = text.dropFirst(2).prefix { $0 != "\n" && $0 != "\r" }
        var words = firstLine.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
        guard !words.isEmpty else { return nil }
        // "#!/usr/bin/env -S python3 -u" names its interpreter after env.
        if (words[0] as NSString).lastPathComponent == "env" {
            words = words.dropFirst().filter { !$0.hasPrefix("-") && !$0.contains("=") }
        }
        guard let command = words.first else { return nil }
        let name = (command as NSString).lastPathComponent
        // python3.12 -> python
        let base = String(name.prefix { !$0.isNumber && $0 != "." && $0 != "-" })
        if let label = interpreters[base] {
            return label
        }
        return base.isEmpty || base.count >= 10 ? nil : base
    }
}
