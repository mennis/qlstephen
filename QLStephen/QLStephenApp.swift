import QLStephenCore
import SwiftUI

/// The host app. It exists to carry the Quick Look extensions, which macOS
/// registers when the app is installed, and to edit their settings.
@main
struct QLStephenApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("QLStephen", id: "main") {
            SettingsView()
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

struct SettingsView: View {
    /// The preview size limit, in KB.
    @State private var limitKB = PreviewSettings.load().maxFileSize / 1024

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("QLStephen")
                .font(.title.bold())
            Text("""
            Quick Look can now preview plain-text files that macOS doesn't \
            recognise, such as README, Makefile and LICENSE, and Go source \
            files, with syntax highlighting.
            """)
            .fixedSize(horizontal: false, vertical: true)

            Form {
                TextField("Preview up to", value: $limitKB, format: .number)
                    .frame(width: 220)
                Text("KB of each file. Larger files are cut off.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .onChange(of: limitKB) { newValue in
                let clamped = min(max(newValue, 1), 100 * 1024)
                PreviewSettings(maxFileSize: clamped * 1024).save()
            }

            Text("""
            If previews don't appear, check that both QLStephen extensions \
            are on in System Settings › General › Login Items & Extensions › \
            Quick Look.
            """)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(24)
        .frame(width: 440)
    }
}
