// ReaderTVOS - epubunum's reader for the Apple TV.

import AVFoundation
import Foundation

/// One request of AVPlayer's being answered: the bytes it asked for, read
/// piece by piece. Touched only on its RangeAudio's queue.
nonisolated final class RangeAudioJob: @unchecked Sendable {
    /// AVPlayer's request.
    let request: AVAssetResourceLoadingRequest
    /// The next byte to give, in the audio (not the book).
    var next: Int64
    /// The byte after the last one asked for, in the audio.
    let end: Int64
    /// AVPlayer no longer wants it.
    var cancelled = false
    /// The piece being read now.
    var task: URLSessionDataTask?

    /// A request to answer.
    /// - Parameters:
    ///   - request: AVPlayer's.
    ///   - next: its first byte.
    ///   - end: the byte after its last.
    init(request: AVAssetResourceLoadingRequest, next: Int64, end: Int64) {
        self.request = request
        self.next = next
        self.end = end
    }
}

/// The audio stored in a web library's EPUB, played where it lies - what
/// BookManager's /slice does for a streamed book: AVPlayer is given an
/// address of this app's own (epubunum-range://audio?url=..&offset=..
/// &length=..&type=..) and asks this loader for the bytes it wants; each
/// request is read from the book by HTTP ranges (pieces of 512 KiB, one
/// at a time), shifted by where the audio lies in the ZIP. The audio's
/// length and type are known from the ZIP's entry, so the first answer
/// needs no call. Everything here runs on its own serial queue (the
/// loader's delegate queue and the calls' answers).
nonisolated final class RangeAudio: NSObject, AVAssetResourceLoaderDelegate, @unchecked Sendable {
    /// The scheme of the addresses AVPlayer is given.
    static let scheme = "epubunum-range"
    /// One piece read at a time, bytes (~65 s of 64 kbps audio).
    static let pieceSize: Int64 = 512 * 1024

    /// The book's address (https).
    let url: URL
    /// Where the audio's bytes start in the book.
    let offset: Int64
    /// The audio's length, bytes.
    let length: Int64
    /// Its media type ("audio/mp4").
    let type: String
    /// The queue everything runs on (the loader's delegate queue).
    let queue: DispatchQueue

    /// The calls (their answers on `queue`).
    private let session: URLSession
    /// The requests being answered.
    private var jobs: [RangeAudioJob] = []
    /// Pieces read, for the log.
    private var pieces = 0

    /// The address AVPlayer is given for part of a web book.
    /// - Parameters:
    ///   - url: the book.
    ///   - offset: where the audio starts in it.
    ///   - length: the audio's length.
    ///   - type: its media type.
    /// - Returns: the address (the book's address and the type encoded as
    /// /book's query values are: everything but letters, digits and -._~).
    static func address(url: URL, offset: Int64, length: Int64, type: String) -> String {
        scheme + "://audio?url=" + RemoteFile.encode(url.absoluteString) + "&offset=\(offset)&length=\(length)" +
            "&type=" + RemoteFile.encode(type)
    }

    /// The loader of an address made by `address`.
    /// - Parameter address: the address.
    init?(address: URL) {
        guard address.scheme == RangeAudio.scheme,
              let items = URLComponents(url: address, resolvingAgainstBaseURL: false)?.queryItems else {
            return nil
        }
        /// A query value of the address ("" = none).
        /// - Parameter name: its name.
        /// - Returns: its value, decoded.
        func value(_ name: String) -> String {
            items.first { $0.name == name }?.value ?? ""
        }
        guard let book = URL(string: value("url")), book.scheme?.lowercased() == "https",
              let start = Int64(value("offset")), let count = Int64(value("length")), start >= 0, count > 0 else {
            return nil
        }
        url = book
        offset = start
        length = count
        type = value("type")
        let serial = DispatchQueue(label: "com.epubunum.reader.range-audio")
        queue = serial
        let answers = OperationQueue()
        answers.maxConcurrentOperationCount = 1
        answers.underlyingQueue = serial
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration, delegate: nil, delegateQueue: answers)
        super.init()
    }

    /// The audio's type as AVFoundation names it (a UTI) from its media
    /// type.
    private var contentType: String {
        switch type {
        case "audio/mpeg":
            return AVFileType.mp3.rawValue
        case "audio/wav":
            return AVFileType.wav.rawValue
        case "audio/aac":
            return "public.aac-audio"
        default:
            return AVFileType.m4a.rawValue
        }
    }

    /// AVPlayer asks for bytes (or for what the file is): answered from
    /// the book by ranges.
    /// - Parameters:
    ///   - resourceLoader: the asset's loader.
    ///   - loadingRequest: what it asks.
    /// - Returns: true - it is answered later.
    func resourceLoader(_ resourceLoader: AVAssetResourceLoader,
                        shouldWaitForLoadingOfRequestedResource loadingRequest: AVAssetResourceLoadingRequest) -> Bool {
        if let info = loadingRequest.contentInformationRequest {
            info.contentType = contentType
            info.contentLength = length
            info.isByteRangeAccessSupported = true
        }
        guard let data = loadingRequest.dataRequest else {
            loadingRequest.finishLoading()
            return true
        }
        let start = data.currentOffset
        var end = data.requestsAllDataToEndOfResource ? length : data.requestedOffset + Int64(data.requestedLength)
        end = min(end, length)
        guard start < end else {
            loadingRequest.finishLoading()
            return true
        }
        let job = RangeAudioJob(request: loadingRequest, next: start, end: end)
        jobs.append(job)
        read(job)
        return true
    }

    /// AVPlayer no longer wants a request: its reading stops.
    /// - Parameters:
    ///   - resourceLoader: the asset's loader.
    ///   - loadingRequest: the request.
    func resourceLoader(_ resourceLoader: AVAssetResourceLoader,
                        didCancel loadingRequest: AVAssetResourceLoadingRequest) {
        guard let at = jobs.firstIndex(where: { $0.request === loadingRequest }) else { return }
        let job = jobs.remove(at: at)
        job.cancelled = true
        job.task?.cancel()
    }

    /// Stops every request (the player let the file go).
    func stopAll() {
        queue.async { [self] in
            for job in jobs {
                job.cancelled = true
                job.task?.cancel()
            }
            jobs = []
            session.invalidateAndCancel()
        }
    }

    /// Reads a request's next piece and gives it; the next after it, until
    /// the request has all it asked for (on `queue`).
    /// - Parameter job: the request.
    private func read(_ job: RangeAudioJob) {
        guard !job.cancelled else { return }
        let count = min(RangeAudio.pieceSize, job.end - job.next)
        let first = offset + job.next
        var request = URLRequest(url: url)
        request.setValue("bytes=\(first)-\(first + count - 1)", forHTTPHeaderField: "Range")
        let task = session.dataTask(with: request) { [weak self] data, response, error in
            self?.piece(job, count, data, response, error)
        }
        job.task = task
        task.resume()
    }

    /// A piece came (on `queue`): given to AVPlayer; the request finished,
    /// or the next piece read.
    /// - Parameters:
    ///   - job: the request.
    ///   - count: the bytes asked for.
    ///   - data: the bytes.
    ///   - response: the answer.
    ///   - error: what went wrong.
    private func piece(_ job: RangeAudioJob, _ count: Int64, _ data: Data?, _ response: URLResponse?,
                       _ error: Error?) {
        guard !job.cancelled else { return }
        job.task = nil
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard error == nil, status == 206, let data, !data.isEmpty, Int64(data.count) <= count else {
            let why = error?.localizedDescription ?? "HTTP \(status), \(data?.count ?? 0) byte(s)"
            debugLog("sound: a piece of the audio not read at \(job.next) - " + why)
            finish(job, BookError(text: "the audio's bytes at \(job.next) not read - " + why))
            return
        }
        pieces += 1
        if pieces == 1 {
            debugLog("sound: the audio read from " + (url.host() ?? "the web") + " by ranges - the first piece came")
        }
        job.request.dataRequest?.respond(with: data)
        job.next += Int64(data.count)
        if job.next >= job.end {
            finish(job, nil)
        } else {
            read(job)
        }
    }

    /// A request ends: finished, or failed.
    /// - Parameters:
    ///   - job: the request.
    ///   - error: what went wrong (nil = all given).
    private func finish(_ job: RangeAudioJob, _ error: Error?) {
        jobs.removeAll { $0 === job }
        if let error {
            job.request.finishLoading(with: error)
        } else {
            job.request.finishLoading()
        }
    }
}
