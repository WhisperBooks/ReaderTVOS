// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// The link's constants, as Epubunum's demos/common/uLink.pas and
/// uBonjour.pas have them (notes/Link-protocol.md, section 1).
nonisolated enum Link {
    /// The link's version ("link" in /info and the announcements).
    static let version = 1
    /// The first HTTP port tried; a server takes the next free one up to +9.
    static let httpPorts = 47821...47830
    /// The UDP port the announcements go to (BookManager listens there).
    static let discoveryPort = 47820
    /// A BookManager not heard for this long is gone, seconds.
    static let goneSeconds: TimeInterval = 10
    /// A watched address is asked /info this often, seconds.
    static let watchEvery: TimeInterval = 2
    /// How long one /info may take, seconds.
    static let watchTimeout: TimeInterval = 3
    /// The Bonjour service type BookManager is advertised as.
    static let bonjourType = "_epubunum._tcp"
    /// The Bonjour domain.
    static let bonjourDomain = "local."
    /// While no BookManager has an address the browse starts again this
    /// often, seconds (tvOS's own queries back off - zip 437 on the iPad).
    static let bonjourAgain: TimeInterval = 10
    /// How long finding a service's address may take, seconds.
    static let resolveTimeout: TimeInterval = 5
    /// BookManager's app name.
    static let appManager = "BookManager"
    /// A reader's app name.
    static let appReader = "EpubReader"
}

/// A BookManager heard: it answered /info at an address.
nonisolated struct LinkPeer: Equatable, Sendable {
    /// Its id (it stays when its address changes).
    var id: String
    /// Its name: "BookManager on MONSTER".
    var name: String
    /// Its address.
    var host: String
    /// Its HTTP port.
    var port: Int
    /// When it last answered.
    var seen: Date
}
