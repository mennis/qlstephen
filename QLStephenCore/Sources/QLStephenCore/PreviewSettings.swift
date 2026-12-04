import Foundation

/// Settings shared by the host app, which edits them, and the extensions,
/// which read them. They live in the app group's defaults so that every
/// sandboxed process sees the same values.
public struct PreviewSettings: Sendable {
    public static let defaultMaxFileSize = 100 * 1024
    public static let maxFileSizeKey = "maxFileSize"

    /// The Info.plist key holding the app group identifier, which the build
    /// fills in with the signing team's prefix.
    public static let appGroupInfoKey = "QLSAppGroupIdentifier"

    /// The most bytes of a file to read for a preview.
    public var maxFileSize: Int

    public init(maxFileSize: Int = PreviewSettings.defaultMaxFileSize) {
        self.maxFileSize = maxFileSize
    }

    /// The shared defaults, or the process's own when the build has no app
    /// group (an ad hoc signed build, for example).
    public static func store(bundle: Bundle = .main) -> UserDefaults {
        if let group = bundle.object(forInfoDictionaryKey: appGroupInfoKey) as? String,
           !group.isEmpty, !group.hasPrefix("."), !group.contains("$("),
           let defaults = UserDefaults(suiteName: group) {
            return defaults
        }
        return .standard
    }

    public static func load(from defaults: UserDefaults = store()) -> PreviewSettings {
        let size = defaults.integer(forKey: maxFileSizeKey)
        return PreviewSettings(maxFileSize: size > 0 ? size : defaultMaxFileSize)
    }

    public func save(to defaults: UserDefaults = PreviewSettings.store()) {
        defaults.set(maxFileSize, forKey: Self.maxFileSizeKey)
    }
}
