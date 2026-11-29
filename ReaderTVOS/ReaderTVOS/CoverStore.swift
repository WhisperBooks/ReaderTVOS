// ReaderTVOS - epubunum's reader for the Apple TV.

import CryptoKit
import Foundation
import ImageIO
import Observation
import UIKit

/// What the library knows of a book from its package: kept between runs in
/// UserDefaults (small), so the titles show at once.
nonisolated struct BookMeta: Codable, Equatable, Sendable {
    /// dc:title ("" = none: the file name is shown).
    var title: String
    /// dc:creator ("" = none).
    var author: String
    /// dc:identifier ("" = none) - a book's identity, not its file name
    /// (the lending library's note in Epubunum's CLAUDE.md).
    var identifier: String
    /// The book cannot be read: why ("" = it can - copy-protected, not an
    /// EPUB ...).
    var problem: String
    /// The book's size when it was read (nil = read before zip 38): a book
    /// listed with another size was made again - read again (owner 12:21,
    /// the public books re-made under the same names).
    var size: Int64?
}

/// What reading one book's package gave (from the work off the main actor).
nonisolated struct CoverResult: Sendable {
    /// The book's name (bookmanager://ID/PATH).
    var name: String
    /// What was read (nil = nothing could be).
    var meta: BookMeta?
    /// The cover picture made small, as JPEG (nil = none).
    var cover: Data?
    /// Why not, when nothing could be read.
    var why: String
    /// For the log: the calls made and the time.
    var note: String
}

/// The library's covers, titles and authors: each book's package read once
/// (a few /book blocks: the ZIP's directory, container.xml, the OPF, the
/// picture), the cover made 600 pixels high and kept in
/// Caches/EpubUnum/Covers (the system may empty it: it is made again), the
/// title and author kept in UserDefaults "bookMeta". One book at a time,
/// available books only. Main thread only (the reading is off it).
@Observable
final class CoverStore {
    /// The app's one store.
    static let shared = CoverStore()
    /// UserDefaults' key of the titles and authors.
    private static let metaKey = "bookMeta"
    /// The covers' height, pixels.
    private static let coverPixels = 600

    /// Each book's title and author, by its name.
    private(set) var meta: [String: BookMeta] = [:]
    /// The covers read into memory, by the book's name.
    private(set) var images: [String: UIImage] = [:]

    /// The books still to be read, in the library's order.
    private var queue: [LibraryEntry] = []
    /// A book is being read now.
    private var busy = false
    /// Books tried this run (not tried again until the next run, unless
    /// their cover file went).
    private var tried: Set<String> = []
    /// Where the covers are kept.
    private let folder: URL?

    /// Made once, by `shared`: the titles of the last run read back.
    private init() {
        if let data = UserDefaults.standard.data(forKey: CoverStore.metaKey),
           let kept = try? JSONDecoder().decode([String: BookMeta].self, from: data) {
            meta = kept
        }
        folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("EpubUnum", isDirectory: true)
            .appendingPathComponent("Covers", isDirectory: true)
    }

    /// A book's title: the package's once read, else the file name's.
    /// - Parameter entry: the book.
    /// - Returns: the title.
    func title(of entry: LibraryEntry) -> String {
        if let known = meta[entry.id]?.title, !known.isEmpty {
            return known
        }
        return entry.book.title
    }

    /// A book's cover, from memory or its file (nil = none yet).
    /// - Parameter name: the book's name.
    /// - Returns: the picture.
    func image(_ name: String) -> UIImage? {
        if let image = images[name] {
            return image
        }
        guard let file = coverFile(name), let image = UIImage(contentsOfFile: file.path) else { return nil }
        // kept in memory from now on (outside a view's drawing: a change)
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                self?.images[name] = image
            }
        }
        return image
    }

    /// The library's books: the available ones with no title known, no
    /// cover file, or another size than when they were read (made again)
    /// are read, one at a time.
    /// - Parameter entries: the library's books, in its order.
    func want(_ entries: [LibraryEntry]) {
        for entry in entries where entry.available && !tried.contains(entry.id) {
            // known only as the book it is now: the same size as when read
            let known = meta[entry.id].map { $0.size == entry.book.size } ?? false
            let hasCover = coverFile(entry.id).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
            if known && (hasCover || meta[entry.id]?.problem.isEmpty == false) {
                continue
            }
            if !queue.contains(where: { $0.id == entry.id }) {
                queue.append(entry)
            }
        }
        next()
    }

    /// The cover's file of a book: its name hashed (never a path from a
    /// book or from BookManager). The Top Shelf copies it (TopShelf).
    /// - Parameter name: the book's name.
    /// - Returns: the file.
    func coverFile(_ name: String) -> URL? {
        let digest = SHA256.hash(data: Data(name.utf8)).map { String(format: "%02x", $0) }.joined()
        return folder?.appendingPathComponent(String(digest.prefix(32)) + ".jpg")
    }

    /// Reads the next book of the queue, off the main actor.
    private func next() {
        guard !busy, !queue.isEmpty else { return }
        let entry = queue.removeFirst()
        tried.insert(entry.id)
        guard let source = StreamLibrary.shared.source(for: entry) else {
            next()
            return
        }
        busy = true
        let name = entry.id
        let pixels = CoverStore.coverPixels
        Task.detached(priority: .utility) {
            let result = await CoverStore.read(name: name, source: source, pixels: pixels)
            await MainActor.run {
                CoverStore.shared.finished(result)
            }
        }
    }

    /// A book was read: its title kept, its cover saved.
    /// - Parameter result: what was read.
    private func finished(_ result: CoverResult) {
        busy = false
        if let found = result.meta {
            meta[result.name] = found
            save()
            if result.cover == nil, let file = coverFile(result.name) {
                // a book made again without a cover: the old one goes
                try? FileManager.default.removeItem(at: file)
                images[result.name] = nil
            }
            if let cover = result.cover, let file = coverFile(result.name) {
                do {
                    try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                            withIntermediateDirectories: true)
                    try cover.write(to: file)
                    images[result.name] = UIImage(data: cover)
                } catch {
                    debugLog("cover: not kept - \(error.localizedDescription)")
                }
            }
            var what = found.problem
            if what.isEmpty {
                what = "\"" + found.title + "\" by " + (found.author.isEmpty ? "?" : found.author)
                if let cover = result.cover {
                    what += ", cover \(cover.count / 1024) KB"
                } else {
                    what += ", no cover"
                }
            }
            debugLog("cover: " + StreamLibrary.fileName(of: result.name) + " - " + what + " (" + result.note + ")")
        } else {
            debugLog("cover: " + StreamLibrary.fileName(of: result.name) + " not read - " + result.why +
                " (" + result.note + ")")
        }
        next()
    }

    /// Keeps the titles for the next run.
    private func save() {
        if let data = try? JSONEncoder().encode(meta) {
            UserDefaults.standard.set(data, forKey: CoverStore.metaKey)
        }
    }

    /// Reads a book's package and cover (any thread).
    /// - Parameters:
    ///   - name: the book's name.
    ///   - source: its bytes.
    ///   - pixels: the cover's height.
    /// - Returns: what was read.
    nonisolated private static func read(name: String, source: RemoteFile, pixels: Int) async -> CoverResult {
        let start = Date()
        var result = CoverResult(name: name, meta: nil, cover: nil, why: "", note: "")
        do {
            let zip = try await ZipArchive(source: source)
            do {
                let package = try await EpubPackage.read(zip)
                result.meta = BookMeta(title: package.title, author: package.author, identifier: package.identifier,
                                       problem: "", size: source.size)
                if !package.coverPath.isEmpty {
                    let picture = try await zip.data(package.coverPath)
                    result.cover = smaller(picture, pixels: pixels)
                }
            } catch let error as BookError {
                // the book itself says it cannot be read (copy-protected, no
                // package): kept, so it is not tried again
                result.meta = BookMeta(title: "", author: "", identifier: "", problem: error.text,
                                       size: source.size)
            }
        } catch {
            result.why = "\(error)"
        }
        result.note = "\(source.callCount) call(s), " + String(format: "%.1f s", Date().timeIntervalSince(start))
        return result
    }

    /// A picture made `pixels` high at most, as JPEG.
    /// - Parameters:
    ///   - data: the picture.
    ///   - pixels: the most height (and width).
    /// - Returns: the JPEG, or nil when it is not a picture.
    nonisolated private static func smaller(_ data: Data, pixels: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: thumbnail).jpegData(compressionQuality: 0.85)
    }
}
