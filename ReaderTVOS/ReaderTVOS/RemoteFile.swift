// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation

/// Bytes that can be read anywhere in them: a book streamed from BookManager
/// (RemoteFile) now, a copy in Caches later.
nonisolated protocol RandomAccessSource: Sendable {
    /// The whole length, bytes.
    var size: Int64 { get }

    /// Reads `length` bytes at `offset` (fewer only at the end).
    /// - Parameters:
    ///   - offset: the first byte.
    ///   - length: how many.
    /// - Returns: the bytes.
    func read(at offset: Int64, length: Int) async throws -> Data
}

/// What went wrong reading a book.
nonisolated struct BookError: Error, CustomStringConvertible {
    /// What happened, for the log and the screen.
    let text: String

    /// The text.
    var description: String { text }
}

/// A book on BookManager's computer, read by blocks of 512 KiB with GET
/// /book?path=P&offset=N&length=L (notes/Link-protocol.md, section 7; the
/// other readers' TStreamBookStream): the last 32 blocks are kept, so the
/// ZIP's directory and the parts read again cost no call. Any thread.
nonisolated final class RemoteFile: RandomAccessSource, @unchecked Sendable {
    /// One block's size, bytes (STREAM_BLOCK).
    static let blockSize: Int64 = 512 * 1024
    /// Blocks kept (STREAM_BLOCKS_KEPT: 16 MB).
    static let blocksKept = 32

    /// The whole length, bytes.
    let size: Int64
    /// BookManager's address.
    private let host: String
    /// Its port.
    private let port: Int
    /// The token to call it with.
    private let token: String
    /// The book's path there.
    private let path: String
    /// The calls (30 s each: a block on a slow network).
    private let session: URLSession
    /// Guards `blocks` and `calls`.
    private let lock = NSLock()
    /// The blocks kept, the newest last.
    private var blocks: [(index: Int64, data: Data)] = []
    /// Calls made, for the log.
    private var calls = 0

    /// A book of a BookManager.
    /// - Parameters:
    ///   - host: BookManager's address.
    ///   - port: its port.
    ///   - token: the token.
    ///   - path: the book's path there.
    ///   - size: its size (from /books).
    init(host: String, port: Int, token: String, path: String, size: Int64) {
        self.host = host
        self.port = port
        self.token = token
        self.path = path
        self.size = size
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    /// The address a player streams part of the book from: BookManager's
    /// /slice, the token in the query (a player sets no headers; HTTP
    /// ranges answered within the part).
    /// - Parameters:
    ///   - offset: the part's first byte (an entry's data: the audio).
    ///   - length: its length.
    ///   - type: its media type ("audio/mp4").
    /// - Returns: the address.
    func sliceURL(offset: Int64, length: Int64, type: String) -> String {
        "http://\(host):\(port)/slice?path=" + RemoteFile.encode(path) + "&offset=\(offset)&length=\(length)" +
            "&type=" + RemoteFile.encode(type) + "&token=" + RemoteFile.encode(token)
    }

    /// The calls made so far.
    var callCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return calls
    }

    /// Reads `length` bytes at `offset`, block by block.
    /// - Parameters:
    ///   - offset: the first byte.
    ///   - length: how many.
    /// - Returns: the bytes (fewer only at the end of the book).
    func read(at offset: Int64, length: Int) async throws -> Data {
        guard offset >= 0, length > 0, offset < size else { return Data() }
        let end = min(offset + Int64(length), size)
        var result = Data(capacity: Int(end - offset))
        var index = offset / RemoteFile.blockSize
        while index * RemoteFile.blockSize < end {
            let data = try await block(index)
            let start = index * RemoteFile.blockSize
            let from = max(offset, start) - start
            let to = min(end, start + Int64(data.count)) - start
            if from < to {
                result.append(data.subdata(in: Int(from)..<Int(to)))
            }
            if data.count < Int(RemoteFile.blockSize) { break }
            index += 1
        }
        return result
    }

    /// One block: kept, or asked for. (The lock is taken only in the
    /// non-async helpers below: never across an await - Swift 6 refuses
    /// NSLock's lock / unlock in an async function.)
    /// - Parameter index: the block's number.
    /// - Returns: its bytes.
    private func block(_ index: Int64) async throws -> Data {
        if let kept = kept(index) {
            return kept
        }
        let offset = index * RemoteFile.blockSize
        let length = min(RemoteFile.blockSize, size - offset)
        let data = try await fetch(offset, length)
        keep(index, data)
        return data
    }

    /// A block kept, made the newest; when it is not kept, a call is
    /// counted (the caller makes it).
    /// - Parameter index: the block's number.
    /// - Returns: its bytes, or nil.
    private func kept(_ index: Int64) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        if let at = blocks.firstIndex(where: { $0.index == index }) {
            let found = blocks.remove(at: at)
            blocks.append(found)
            return found.data
        }
        calls += 1
        return nil
    }

    /// Keeps a block (the oldest goes past 32).
    /// - Parameters:
    ///   - index: the block's number.
    ///   - data: its bytes.
    private func keep(_ index: Int64, _ data: Data) {
        lock.lock()
        defer { lock.unlock() }
        blocks.append((index, data))
        if blocks.count > RemoteFile.blocksKept {
            blocks.removeFirst()
        }
    }

    /// GET /book with a length: exactly those bytes.
    /// - Parameters:
    ///   - offset: the first byte.
    ///   - length: how many.
    /// - Returns: the bytes.
    private func fetch(_ offset: Int64, _ length: Int64) async throws -> Data {
        guard let url = URL(string: "http://\(host):\(port)/book?path=" + RemoteFile.encode(path) +
            "&offset=\(offset)&length=\(length)") else {
            throw BookError(text: "the book's address cannot be made")
        }
        var request = URLRequest(url: url)
        request.setValue(token, forHTTPHeaderField: "X-Link-Token")
        request.setValue(RemoteFile.encode(LinkDevice.name), forHTTPHeaderField: "X-Link-Client")
        let (data, response) = try await session.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard status == 200 else {
            throw BookError(text: "BookManager did not give the book's bytes at \(offset): HTTP \(status)")
        }
        return data
    }

    /// A query value encoded: everything but letters, digits and -._~ as
    /// %XX (so a "+" in a path is not read as a space by BookManager).
    /// - Parameter text: the value.
    /// - Returns: the encoded value.
    static func encode(_ text: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
    }
}

/// This device's name on the link, for any thread (LinkModel.deviceName is
/// the main actor's).
nonisolated enum LinkDevice {
    /// "Apple TV".
    static let name = "Apple TV"
}
