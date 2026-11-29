// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// The app's version, major.minor.build. Every zip sets `build` to its own
/// number (CLAUDE.md: "Last number used"); major and minor change only when
/// the owner says. The debug log's second line shows it.
nonisolated enum Version {
    /// The major version.
    static let major = 0
    /// The minor version.
    static let minor = 0
    /// The number of the zip that last changed the app.
    static let build = 43

    /// "0.0.N".
    static var text: String { "\(major).\(minor).\(build)" }
}
