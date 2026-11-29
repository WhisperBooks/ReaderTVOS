// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// A library the reader can show: BookManager's (the books of the
/// BookManagers this Apple TV is paired with), or one of the directory's -
/// a list of EPUBs on the web, read by HTTP byte ranges (StreamLibrary,
/// RemoteFile, RangeAudio).
nonisolated struct LibraryInfo: Equatable, Sendable {
    /// Its id: "bookmanager", "public" - kept in the settings and in its
    /// books' names (library://ID/PATH).
    var id: String
    /// Its name in Select Library and the library's title.
    var name: String
    /// What it is, under the rows of Select Library.
    var about: String
    /// Its list's address, library.json ("" = BookManager's: /books).
    var listURL: String
}

/// The libraries: BookManager's and the directory's. The directory has one
/// library now - Public; publishers may stream their own titles later, some
/// asking for protection (DRM), so it becomes a list read from the web
/// with each library's description (owner 2026-11-29 11:50: "we will
/// potentially end up with a directory of libraries in reader ... there's
/// only one ATM - no list just an option for now").
nonisolated enum Libraries {
    /// BookManager's library's id.
    static let bookManagerId = "bookmanager"
    /// The public library's id.
    static let publicId = "public"

    /// BookManager's library.
    static let bookManager = LibraryInfo(
        id: bookManagerId, name: "BookManager",
        about: "Your own books, streamed from BookManager on your computer (on the same network as this Apple TV).",
        listURL: "")

    /// The directory: the libraries on the web (one for now).
    static let directory: [LibraryInfo] = [
        LibraryInfo(
            id: publicId, name: "Public",
            about: "Free read-along books from epubunum's public library: texts out of copyright with " +
                "LibriVox's public domain recordings, streamed over the internet.",
            listURL: "https://public.libunum.com/library.json"),
    ]

    /// Every library, in Select Library's order: BookManager first.
    static var all: [LibraryInfo] { [bookManager] + directory }

    /// A library by its id.
    /// - Parameter id: "bookmanager", "public" ...
    /// - Returns: the library, or nil when there is none of that id.
    static func info(_ id: String) -> LibraryInfo? {
        all.first { $0.id == id }
    }

    /// A library's name.
    /// - Parameter id: its id.
    /// - Returns: its name ("Library" when not known).
    static func name(_ id: String) -> String {
        info(id)?.name ?? "Library"
    }
}
