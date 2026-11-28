// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import os

/// Writes a line to the debug log, from any thread.
/// - Parameter line: what happened ("link: ...", "library: ...").
nonisolated func debugLog(_ line: String) {
    DebugLog.shared.write(line)
}

/// The debug log, as Epubunum's readers keep it: a file of timed lines,
/// Caches/EpubUnum/EpubReader-debug.log, the run before kept as .old, at
/// most 8 MB a run. Every line also goes to unified logging, so Xcode's
/// console shows it while the app runs from Xcode. Usable from any thread.
nonisolated final class DebugLog: @unchecked Sendable {
    /// The app's one log.
    static let shared = DebugLog()
    /// The most bytes written to the file in one run.
    static let maxBytes: UInt64 = 8 * 1024 * 1024
    /// Lines kept from before `start` (at most this many).
    static let maxEarly = 200

    /// Guards every field below.
    private let lock = NSLock()
    /// The open file (nil before `start`, or when it could not be made).
    private var handle: FileHandle?
    /// Bytes written to the file this run.
    private var written: UInt64 = 0
    /// The file reached `maxBytes`: nothing more goes to it this run.
    private var full = false
    /// `start` has run.
    private var started = false
    /// Lines written before `start`, written after the header.
    private var early: [String] = []
    /// Unified logging: Xcode's console and Console.app.
    private let logger = Logger(subsystem: "com.epubunum.reader", category: "debug")
    /// Formats each line's time.
    private let clock: DateFormatter

    /// The log file (nil when the system gives no Caches folder).
    let fileURL: URL?

    /// Made once, by `shared`.
    private init() {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        clock = formatter
        if let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first {
            fileURL = caches
                .appendingPathComponent("EpubUnum", isDirectory: true)
                .appendingPathComponent("EpubReader-debug.log")
        } else {
            fileURL = nil
        }
    }

    /// Starts the run's log: the last run's file becomes .old, a new file is
    /// begun with the header lines, then the lines written before this.
    /// - Parameter header: the first lines (the version, the build, the device).
    func start(header: [String]) {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        started = true
        var problem = ""
        if let url = fileURL {
            let files = FileManager.default
            do {
                try files.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                let old = url.appendingPathExtension("old")
                if files.fileExists(atPath: url.path) {
                    if files.fileExists(atPath: old.path) {
                        try files.removeItem(at: old)
                    }
                    try files.moveItem(at: url, to: old)
                }
                if files.createFile(atPath: url.path, contents: nil) {
                    handle = try FileHandle(forWritingTo: url)
                } else {
                    problem = "the file could not be made"
                }
            } catch {
                problem = error.localizedDescription
            }
        } else {
            problem = "no Caches folder"
        }
        for line in header {
            put(line)
        }
        if !problem.isEmpty {
            put("log: only to the console this run - " + problem)
        }
        for line in early {
            put(line)
        }
        early.removeAll()
    }

    /// Writes one line (with its time) to the file and the console.
    /// - Parameter line: what happened.
    func write(_ line: String) {
        lock.lock()
        defer { lock.unlock() }
        if !started {
            if early.count < DebugLog.maxEarly {
                early.append(line)
            }
            logger.log("\(line, privacy: .public)")
            return
        }
        put(line)
    }

    /// Writes `line` with its time; the caller holds the lock.
    /// - Parameter line: what happened.
    private func put(_ line: String) {
        let text = clock.string(from: Date()) + " " + line
        logger.log("\(text, privacy: .public)")
        guard let file = handle, !full else { return }
        var data = Data((text + "\n").utf8)
        if written + UInt64(data.count) > DebugLog.maxBytes {
            full = true
            data = Data((clock.string(from: Date()) + " log: 8 MB reached - nothing more is written this run\n").utf8)
        }
        do {
            try file.write(contentsOf: data)
            written += UInt64(data.count)
        } catch {
            handle = nil
            logger.log("log: the file is not written any more - \(error.localizedDescription, privacy: .public)")
        }
    }
}
