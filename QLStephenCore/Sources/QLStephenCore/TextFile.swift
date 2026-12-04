import Foundation

/// The leading part of a file, decoded as text.
///
/// This replaces the old plugin's use of file(1): extensions are sandboxed,
/// and a byte-level check is faster than launching a process per preview.
public struct TextFile: Sendable {
    public enum LoadError: Error, Equatable {
        /// The file is one QLStephen deliberately leaves alone.
        case ignored
        /// The file looks like binary data.
        case notText
    }

    public let text: String
    /// Whether the file is longer than the bytes that were read.
    public let isTruncated: Bool

    /// Reads at most `maxBytes` bytes of the file at `url` and decodes them.
    public static func load(contentsOf url: URL, maxBytes: Int) throws -> TextFile {
        if url.lastPathComponent == ".DS_Store" {
            throw LoadError.ignored
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: maxBytes + 1) ?? Data()
        return try decode(data, maxBytes: maxBytes)
    }

    /// Decodes `data`, which may hold one byte more than `maxBytes` to show
    /// that the file goes on.
    public static func decode(_ data: Data, maxBytes: Int) throws -> TextFile {
        let isTruncated = data.count > maxBytes
        let bytes = isTruncated ? data.prefix(maxBytes) : data
        guard let text = decodeText(Data(bytes), mayEndMidCharacter: isTruncated) else {
            throw LoadError.notText
        }
        return TextFile(text: text, isTruncated: isTruncated)
    }

    static func decodeText(_ data: Data, mayEndMidCharacter: Bool) -> String? {
        let bytes = [UInt8](data)

        // A byte-order mark settles the encoding.
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) {
            return decodeUTF8(Data(bytes.dropFirst(3)), mayEndMidCharacter: mayEndMidCharacter)
        }
        if bytes.starts(with: [0xFF, 0xFE, 0x00, 0x00]) {
            return String(data: trimmed(data.dropFirst(4), toMultipleOf: 4), encoding: .utf32LittleEndian)
        }
        if bytes.starts(with: [0x00, 0x00, 0xFE, 0xFF]) {
            return String(data: trimmed(data.dropFirst(4), toMultipleOf: 4), encoding: .utf32BigEndian)
        }
        if bytes.starts(with: [0xFF, 0xFE]) {
            return String(data: trimmed(data.dropFirst(2), toMultipleOf: 2), encoding: .utf16LittleEndian)
        }
        if bytes.starts(with: [0xFE, 0xFF]) {
            return String(data: trimmed(data.dropFirst(2), toMultipleOf: 2), encoding: .utf16BigEndian)
        }

        if looksBinary(bytes) {
            return nil
        }
        if let text = decodeUTF8(data, mayEndMidCharacter: mayEndMidCharacter) {
            return text
        }
        // Not UTF-8: most likely a legacy 8-bit encoding. Windows-1252 leaves
        // a few bytes undefined, and ISO Latin 1 accepts every byte.
        return String(data: data, encoding: .windowsCP1252)
            ?? String(data: data, encoding: .isoLatin1)
    }

    /// Text has no NUL bytes and few control characters other than
    /// tab, newline, vertical tab, form feed, carriage return and escape.
    static func looksBinary(_ bytes: [UInt8]) -> Bool {
        let sample = bytes.prefix(8192)
        var controls = 0
        for byte in sample {
            switch byte {
            case 0x00:
                return true
            case 0x09...0x0D, 0x1B:
                continue
            case 0x01...0x1F, 0x7F:
                controls += 1
            default:
                continue
            }
        }
        return controls * 100 > sample.count
    }

    /// Decodes UTF-8, dropping a sequence cut off by truncation.
    static func decodeUTF8(_ data: Data, mayEndMidCharacter: Bool) -> String? {
        if let text = String(data: data, encoding: .utf8) {
            return text
        }
        guard mayEndMidCharacter else { return nil }
        for cut in 1...3 where cut < data.count {
            if let text = String(data: data.dropLast(cut), encoding: .utf8) {
                return text
            }
        }
        return nil
    }

    private static func trimmed(_ data: Data, toMultipleOf width: Int) -> Data {
        Data(data.prefix(data.count - data.count % width))
    }
}
