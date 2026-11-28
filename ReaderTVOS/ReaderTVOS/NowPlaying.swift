// ReaderTVOS - epubunum's reader for the Apple TV.

import MediaPlayer
import UIKit

/// tvOS's Now Playing (the other readers' lock screen, Epubunum's
/// uNowPlaying): the book's title, author, chapter, cover, place and
/// speed in MPNowPlayingInfoCenter - shown in Control Centre (the TV
/// button held) and while the app plays in the background - and
/// MPRemoteCommandCenter's play / pause / toggle / next / previous handed
/// to the book (next / previous = the sentence, as the other readers').
/// The bar is not dragged here (changePlaybackPosition off): a place in
/// another chapter would need that chapter read first. Main thread only
/// (MediaPlayer calls the handlers on the main queue).
final class NowPlaying {
    /// A command from Control Centre or the remote outside the app.
    enum Command: String {
        /// Play.
        case play
        /// Pause.
        case pause
        /// Play / Pause.
        case toggle
        /// The next sentence.
        case next
        /// The sentence before.
        case previous
    }

    /// The app's one.
    static let shared = NowPlaying()

    /// Told of each command; answers whether it could be done.
    var onCommand: ((Command) -> Bool)?

    /// The commands' targets are added.
    private var started = false
    /// The cover the artwork was made from ("" = none).
    private var artworkFor = ""
    /// The artwork made from it.
    private var artwork: MPMediaItemArtwork?

    /// Made once, by `shared`.
    private init() {}

    /// The remote commands taken (once; the first time a book plays).
    func start() {
        guard !started else { return }
        started = true
        let center = MPRemoteCommandCenter.shared()
        add(center.playCommand, .play)
        add(center.pauseCommand, .pause)
        add(center.togglePlayPauseCommand, .toggle)
        add(center.nextTrackCommand, .next)
        add(center.previousTrackCommand, .previous)
        center.skipForwardCommand.isEnabled = false
        center.skipBackwardCommand.isEnabled = false
        center.seekForwardCommand.isEnabled = false
        center.seekBackwardCommand.isEnabled = false
        center.changePlaybackPositionCommand.isEnabled = false
        debugLog("now playing: play, pause, next and previous sentence taken from Control Centre")
    }

    /// Shows what is playing.
    /// - Parameters:
    ///   - title: the book's title.
    ///   - author: its author ("" = none).
    ///   - chapter: "Chapter i of N".
    ///   - coverKey: the book's name (the artwork is made again only for
    ///     another book).
    ///   - cover: its cover (nil = none).
    ///   - duration: the audio file's length, seconds (0 = not known yet).
    ///   - elapsed: the place in it, seconds.
    ///   - rate: the speed while playing, 0 when paused.
    func show(title: String, author: String, chapter: String, coverKey: String, cover: UIImage?,
              duration: Double, elapsed: Double, rate: Float) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: title,
            MPMediaItemPropertyAlbumTitle: chapter,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: Double(rate),
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if !author.isEmpty {
            info[MPMediaItemPropertyArtist] = author
        }
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        if coverKey != artworkFor {
            artworkFor = coverKey
            artwork = cover.map { NowPlaying.makeArtwork($0) }
        } else if artwork == nil, let cover {
            artwork = NowPlaying.makeArtwork(cover)
        }
        if let artwork {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// Nothing playing (the book closed).
    func clear() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        artworkFor = ""
        artwork = nil
    }

    /// A command's handler.
    /// - Parameters:
    ///   - command: MediaPlayer's command.
    ///   - what: ours.
    private func add(_ command: MPRemoteCommand, _ what: Command) {
        command.isEnabled = true
        command.addTarget { [weak self] _ in
            debugLog("now playing: " + what.rawValue + " (Control Centre / the remote)")
            guard let self, let handler = self.onCommand else { return .noActionableNowPlayingItem }
            return handler(what) ? .success : .commandFailed
        }
    }

    /// The artwork of a cover - made where nothing is isolated, as
    /// MediaPlayer asks for the picture on a queue of its own.
    /// - Parameter image: the cover.
    /// - Returns: the artwork.
    nonisolated private static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        MPMediaItemArtwork(boundsSize: image.size) { _ in
            image
        }
    }
}
