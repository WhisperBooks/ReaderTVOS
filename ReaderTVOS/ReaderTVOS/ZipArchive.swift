// ReaderTVOS - epubunum's reader for the Apple TV.

import Compression
import Foundation

/// An EPUB's ZIP read over a RandomAccessSource: the directory at its end
/// first, then only the entries asked for. Stored entries are given as they
/// are (and where they lie - the audio is played from there); deflated ones
/// are inflated with the Compression framework (COMPRESSION_ZLIB is raw
/// DEFLATE). No ZIP64 (an EPUB of 4 GB and more is refused). Any thread.
nonisolated final class ZipArchive: @unchecked Sendable {
    /// One file in the ZIP.
    struct Entry: Sendable {
        /// Its name in the ZIP ("OEBPS/content.opf").
        var name: String
        /// 0 stored, 8 deflated.
        var method: UInt16
        /// Bit 0 = encrypted (ZIP encryption).
        var flags: UInt16
        /// Its bytes in the ZIP.
        var compressedSize: Int64
        /// Its bytes once read.
        var size: Int64
        /// Where its local header is.
        var headerOffset: Int64
    }

    /// The entries, by name.
    let entries: [String: Entry]
    /// Where the bytes come from.
    private let source: RandomAccessSource

    /// Reads the ZIP's directory.
    /// - Parameter source: the book's bytes.
    /// - Throws: BookError when it is not a ZIP this reader can read.
    init(source: RandomAccessSource) async throws {
        self.source = source
        // the end record: in the last 64 KiB + 22 bytes
        let tailLength = Int(min(source.size, 65_557))
        let tailStart = source.size - Int64(tailLength)
        let tail = try await source.read(at: tailStart, length: tailLength)
        guard tail.count >= 22 else { throw BookError(text: "not a ZIP (too short)") }
        var end = -1
        var at = tail.count - 22
        while at >= 0 {
            if ZipArchive.u32(tail, at) == 0x0605_4B50 {
                end = at
                break
            }
            at -= 1
        }
        guard end >= 0 else { throw BookError(text: "not a ZIP (no end record)") }
        let count = Int(ZipArchive.u16(tail, end + 10))
        let dirSize = Int64(ZipArchive.u32(tail, end + 12))
        let dirOffset = Int64(ZipArchive.u32(tail, end + 16))
        if dirOffset == 0xFFFF_FFFF || count == 0xFFFF {
            throw BookError(text: "a ZIP64 book (4 GB or more) - not read here")
        }
        let dir: Data
        if dirOffset >= tailStart, dirOffset + dirSize <= source.size {
            let from = Int(dirOffset - tailStart)
            dir = tail.subdata(in: from..<min(from + Int(dirSize), tail.count))
        } else {
            dir = try await source.read(at: dirOffset, length: Int(dirSize))
        }
        var found: [String: Entry] = [:]
        var p = 0
        for _ in 0..<count {
            guard p + 46 <= dir.count, ZipArchive.u32(dir, p) == 0x0201_4B50 else { break }
            let flags = ZipArchive.u16(dir, p + 8)
            let method = ZipArchive.u16(dir, p + 10)
            let compressed = Int64(ZipArchive.u32(dir, p + 20))
            let size = Int64(ZipArchive.u32(dir, p + 24))
            let nameLength = Int(ZipArchive.u16(dir, p + 28))
            let extraLength = Int(ZipArchive.u16(dir, p + 30))
            let commentLength = Int(ZipArchive.u16(dir, p + 32))
            let header = Int64(ZipArchive.u32(dir, p + 42))
            guard p + 46 + nameLength <= dir.count else { break }
            let name = String(decoding: dir.subdata(in: (p + 46)..<(p + 46 + nameLength)), as: UTF8.self)
            found[name] = Entry(name: name, method: method, flags: flags, compressedSize: compressed, size: size,
                                headerOffset: header)
            p += 46 + nameLength + extraLength + commentLength
        }
        entries = found
    }

    /// Where an entry's own bytes lie in the book (after its local header).
    /// - Parameter entry: the entry.
    /// - Returns: the offset.
    func dataOffset(_ entry: Entry) async throws -> Int64 {
        let header = try await source.read(at: entry.headerOffset, length: 30)
        guard header.count == 30, ZipArchive.u32(header, 0) == 0x0403_4B50 else {
            throw BookError(text: entry.name + ": no local header")
        }
        let nameLength = Int64(ZipArchive.u16(header, 26))
        let extraLength = Int64(ZipArchive.u16(header, 28))
        return entry.headerOffset + 30 + nameLength + extraLength
    }

    /// An entry's bytes, inflated when they are deflated.
    /// - Parameter name: its name in the ZIP.
    /// - Returns: the bytes.
    /// - Throws: BookError when it is not there, encrypted, or cannot be read.
    func data(_ name: String) async throws -> Data {
        guard let entry = entries[name] else { throw BookError(text: name + ": not in the book") }
        if entry.flags & 1 != 0 {
            throw BookError(text: name + ": encrypted")
        }
        let offset = try await dataOffset(entry)
        let raw = try await source.read(at: offset, length: Int(entry.compressedSize))
        switch entry.method {
        case 0:
            return raw
        case 8:
            return try ZipArchive.inflate(raw, size: Int(entry.size), name: name)
        default:
            throw BookError(text: name + ": compressed in a way not read here (method \(entry.method))")
        }
    }

    /// Raw DEFLATE inflated.
    /// - Parameters:
    ///   - raw: the deflated bytes.
    ///   - size: the size once inflated.
    ///   - name: the entry's name, for the error.
    /// - Returns: the bytes.
    private static func inflate(_ raw: Data, size: Int, name: String) throws -> Data {
        if size == 0 { return Data() }
        var out = Data(count: size)
        let written = out.withUnsafeMutableBytes { (dst: UnsafeMutableRawBufferPointer) -> Int in
            raw.withUnsafeBytes { (src: UnsafeRawBufferPointer) -> Int in
                guard let d = dst.bindMemory(to: UInt8.self).baseAddress,
                      let s = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(d, size, s, raw.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == size else {
            throw BookError(text: name + ": not inflated (\(written) of \(size) bytes)")
        }
        return out
    }

    /// A little-endian 16-bit value.
    /// - Parameters:
    ///   - data: the bytes.
    ///   - at: where.
    /// - Returns: the value.
    private static func u16(_ data: Data, _ at: Int) -> UInt16 {
        let b = data.startIndex + at
        return UInt16(data[b]) | UInt16(data[b + 1]) << 8
    }

    /// A little-endian 32-bit value.
    /// - Parameters:
    ///   - data: the bytes.
    ///   - at: where.
    /// - Returns: the value.
    private static func u32(_ data: Data, _ at: Int) -> UInt32 {
        let b = data.startIndex + at
        return UInt32(data[b]) | UInt32(data[b + 1]) << 8 | UInt32(data[b + 2]) << 16 | UInt32(data[b + 3]) << 24
    }
}
