import AppKit
import OSLog
import QLStephenCore
import QuickLookThumbnailing

/// Draws the start of a text file on a page and badges it with the file's
/// kind, such as "GO" or "MAKE".
final class ThumbnailProvider: QLThumbnailProvider {
    private static let log = Logger(subsystem: "com.whomwah.quicklookstephen", category: "thumbnail")

    /// A thumbnail shows only the first lines, so there is no need to read more.
    private static let bytesToRead = 4096
    /// Width over height of a US Letter page, as the system's text thumbnails use.
    private static let pageAspect: CGFloat = 8.5 / 11

    override func provideThumbnail(for request: QLFileThumbnailRequest,
                                   _ handler: @escaping (QLThumbnailReply?, (any Error)?) -> Void) {
        let url = request.fileURL
        let file: TextFile
        do {
            file = try TextFile.load(contentsOf: url, maxBytes: Self.bytesToRead)
        } catch {
            Self.log.debug("No thumbnail for \(url.lastPathComponent, privacy: .private): \(String(describing: error), privacy: .public)")
            handler(nil, error)
            return
        }

        let isExecutable = FileManager.default.isExecutableFile(atPath: url.path)
        let badge = Badge.label(forFileNamed: url.lastPathComponent, text: file.text, isExecutable: isExecutable)

        let maximum = request.maximumSize
        let height = min(maximum.height, maximum.width / Self.pageAspect)
        let size = CGSize(width: (height * Self.pageAspect).rounded(), height: height.rounded())
        let text = file.text

        let reply = QLThumbnailReply(contextSize: size) {
            Self.drawPage(of: text, in: CGRect(origin: .zero, size: size))
            return true
        }
        reply.extensionBadge = badge
        handler(reply, nil)
    }

    /// Draws into the current AppKit graphics context.
    private static func drawPage(of text: String, in rect: CGRect) {
        NSColor.white.setFill()
        rect.fill()

        let margin = rect.width * 0.08
        let fontSize = max(rect.width / 45, 2)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineBreakMode = .byClipping
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular),
            .foregroundColor: NSColor.black,
            .paragraphStyle: paragraph,
        ]
        // Draw only what can fit: a line per line height.
        let lines = Int(rect.height / (fontSize * 1.2)) + 1
        let visible = text.split(separator: "\n", maxSplits: lines, omittingEmptySubsequences: false)
            .prefix(lines)
            .joined(separator: "\n")
            .replacingOccurrences(of: "\t", with: "    ")
        NSAttributedString(string: visible, attributes: attributes)
            .draw(in: rect.insetBy(dx: margin, dy: margin))
    }
}
