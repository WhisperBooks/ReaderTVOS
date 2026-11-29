// ReaderTVOS - epubunum's reader for the Apple TV.

import AVFoundation
import CoreMedia
import Foundation

/// The book's sound: AVPlayer on BookManager's /slice address (the audio
/// stored in the EPUB, played where it lies - HTTP ranges), or on a web
/// book's RangeAudio address (its loader reads the same part by ranges of
/// the book), the pitch kept when the speed changes. It tells the time about 20 times a second while
/// it plays. Main thread only.
final class AudioPlayer {
    /// Told of the time while playing, seconds (about every 0.05 s).
    var onTime: ((Double) -> Void)?

    /// The player (nil until a file is loaded).
    private var player: AVPlayer?
    /// The periodic time observer's token.
    private var observer: Any?
    /// The address loaded ("" = none).
    private(set) var url = ""
    /// A web book's loader while its audio is loaded (AVFoundation keeps
    /// only a weak reference to it).
    private var loader: RangeAudio?
    /// The speed (1 = as recorded); a change is heard at once while
    /// playing.
    var rate: Float = 1 {
        didSet {
            if let player, player.rate > 0 {
                player.rate = rate
            }
        }
    }

    /// The audio session set for playback, once.
    private static var sessionSet = false

    /// Loads a file to play (nothing when it is loaded already).
    /// - Parameter address: its address (/slice, or a RangeAudio address).
    func load(_ address: String) {
        guard address != url, let link = URL(string: address) else { return }
        stop()
        AudioPlayer.setSession()
        let item: AVPlayerItem
        if link.scheme == RangeAudio.scheme {
            guard let ranges = RangeAudio(address: link) else {
                debugLog("sound: the audio's address cannot be read - " + address)
                return
            }
            let asset = AVURLAsset(url: link)
            asset.resourceLoader.setDelegate(ranges, queue: ranges.queue)
            loader = ranges
            item = AVPlayerItem(asset: asset)
        } else {
            item = AVPlayerItem(url: link)
        }
        url = address
        // the pitch kept at another speed
        item.audioTimePitchAlgorithm = .timeDomain
        let next = AVPlayer(playerItem: item)
        next.automaticallyWaitsToMinimizeStalling = true
        observer = next.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 20), queue: .main) {
            [weak self] time in
            MainActor.assumeIsolated {
                self?.onTime?(time.seconds)
            }
        }
        player = next
    }

    /// Goes to a time, then plays.
    /// - Parameter seconds: where.
    func play(from seconds: Double) {
        guard let player else { return }
        let rate = self.rate
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 1000), toleranceBefore: .zero,
                    toleranceAfter: .zero) { [weak player] done in
            guard done else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    player?.rate = rate
                }
            }
        }
    }

    /// Where the sound is in the file, seconds (0 = nothing loaded).
    var time: Double {
        guard let player else { return 0 }
        let now = player.currentTime().seconds
        return now.isFinite ? now : 0
    }

    /// The file's length, seconds (0 = not known yet).
    var duration: Double {
        guard let length = player?.currentItem?.duration.seconds, length.isFinite, length > 0 else { return 0 }
        return length
    }

    /// Pauses.
    func pause() {
        player?.pause()
    }

    /// Stops and lets the file go.
    func stop() {
        if let observer, let player {
            player.removeTimeObserver(observer)
        }
        observer = nil
        player?.pause()
        player = nil
        loader?.stopAll()
        loader = nil
        url = ""
    }

    /// Playback for the whole app (once): the sound plays as a player's.
    private static func setSession() {
        guard !sessionSet else { return }
        sessionSet = true
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            debugLog("sound: the audio session not set - \(error.localizedDescription)")
        }
    }
}
