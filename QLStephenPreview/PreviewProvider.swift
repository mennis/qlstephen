import Foundation
import OSLog
import QLStephenCore
import QuickLookUI
import UniformTypeIdentifiers

/// Previews text files that have no previewer of their own. Go source is
/// rendered as highlighted HTML; everything else as plain text.
final class PreviewProvider: QLPreviewProvider, QLPreviewingController {
    private static let log = Logger(subsystem: "com.whomwah.quicklookstephen", category: "preview")
    private static let contentSize = CGSize(width: 800, height: 800)

    func providePreview(for request: QLFilePreviewRequest) async throws -> QLPreviewReply {
        let url = request.fileURL
        let settings = PreviewSettings.load()
        let file: TextFile
        do {
            file = try TextFile.load(contentsOf: url, maxBytes: settings.maxFileSize)
        } catch {
            Self.log.debug("Not previewing \(url.lastPathComponent, privacy: .private): \(String(describing: error), privacy: .public)")
            throw error
        }

        if GoHTML.handles(fileNamed: url.lastPathComponent) {
            Self.log.debug("Previewing Go source as HTML")
            let html = GoHTML.document(source: file.text, title: url.lastPathComponent, isTruncated: file.isTruncated)
            return QLPreviewReply(dataOfContentType: .html, contentSize: Self.contentSize) { reply in
                reply.stringEncoding = .utf8
                return html
            }
        }

        Self.log.debug("Previewing as plain text")
        let text = Data(file.text.utf8)
        return QLPreviewReply(dataOfContentType: .plainText, contentSize: Self.contentSize) { reply in
            reply.stringEncoding = .utf8
            return text
        }
    }
}
