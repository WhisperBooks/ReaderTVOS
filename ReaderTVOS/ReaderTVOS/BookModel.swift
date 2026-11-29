// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import UIKit
import Observation

/// The open book as the page sees it: its package, the chapter shown, its
/// blocks of text and its media overlay's clips, the block at the top of
/// the page, and the read-along - the sound played from BookManager's
/// /slice, or a web book's ranges (AudioPlayer, RangeAudio), the clip being
/// read lit and the page following it. Opened from the library (streamed
/// from its BookManager or its web library); each chapter
/// read when it is shown, off the main actor. The chapter a book was left
/// at is kept between runs (UserDefaults "places"), by the book's
/// identity - its dc:identifier, so the same book in BookManager's library
/// and Public's is one book (zip 41). Main thread only.
@Observable
final class BookModel {
    /// A chapter: its document, and its media overlay ("" = none). Made off
    /// the main actor while the book opens.
    nonisolated struct Chapter: Sendable {
        /// The XHTML's path in the ZIP.
        var path: String
        /// The SMIL's path in the ZIP ("" = no media overlay).
        var overlay: String
    }

    /// An entry of the contents, placed in the book.
    nonisolated struct ContentsItem: Sendable, Identifiable {
        /// Its place in the contents.
        var id: Int
        /// Its title.
        var title: String
        /// Its depth (0 = the top).
        var level: Int
        /// The chapter it is in.
        var chapter: Int
        /// The element it points at ("" = the chapter's start).
        var fragment: String
    }

    /// The app's one open book.
    static let shared = BookModel()
    /// UserDefaults' key of the places (a book's chapter).
    private static let placesKey = "places"
    /// UserDefaults' key of the places' words (a book's text id read last).
    private static let placeIdsKey = "placeIds"
    /// UserDefaults' key of when each book was last opened (the library's
    /// Recent order): a book's identity to seconds since 1970.
    private static let openedKey = "opened"
    /// UserDefaults' key of the copy of each book opened last: its identity
    /// to the copy's name (the Top Shelf opens that copy).
    private static let copyKey = "openedCopy"
    /// The place is kept at most this often while reading, seconds.
    private static let saveEvery: TimeInterval = 2
    /// Sentence back within this long of the sentence's start (playing)
    /// goes to the sentence before - else to this one's start (the other
    /// readers' BACK_GRACE).
    private static let backGrace = 1.5

    /// The book open (nil = the library is shown).
    private(set) var entry: LibraryEntry?
    /// Its identity (BookModel.identity): its place and its time in
    /// Recent are kept under it.
    private var identity = ""
    /// Its title.
    private(set) var title = ""
    /// It is being opened, or a chapter read: what is happening ("" = not).
    private(set) var busy = ""
    /// Why it cannot be read ("" = it can).
    private(set) var problem = ""
    /// The chapters (the spine's documents).
    private(set) var chapters: [Chapter] = []
    /// The chapter shown (its place in `chapters`).
    private(set) var chapter = 0
    /// Its blocks.
    private(set) var blocks: [TextBlock] = []
    /// Its media overlay's clips (none = no sound for it).
    private(set) var clips: [OverlayClip] = []
    /// The block being read: the lit word's, or the one moved to by hand (its
    /// line in the middle of the screen).
    private(set) var cursor = 0
    /// The text being read now - the word ("" = none: nothing lit).
    private(set) var currentId = ""
    /// The phrase or sentence around it, lit pale (the Highlight setting;
    /// empty = the word alone).
    private(set) var litIds: Set<String> = []
    /// The book's contents (the chapters' titles), placed in the book.
    private(set) var contents: [ContentsItem] = []
    /// The sound is playing (the screen kept on while it does - a
    /// read-along is watched; Now Playing told).
    private(set) var playing = false {
        didSet {
            if playing != oldValue {
                UIApplication.shared.isIdleTimerDisabled = playing || LinkModel.shared.panelOpen
                nowPlaying()
            }
        }
    }

    /// The book's ZIP while it is open.
    private var zip: ZipArchive?
    /// Its bytes (and the address the audio is played from).
    private var source: RemoteFile?
    /// The audio files' addresses, by their path in the ZIP ("" = cannot be
    /// played: `audioWhy` says why).
    private var audioURLs: [String: String] = [:]
    /// Why an audio file cannot be played, by its path.
    private var audioWhy: [String: String] = [:]
    /// Which block each text id is in.
    private var blockOf: [String: Int] = [:]
    /// The clip the time is looked for from (the one lit, or the first).
    private var clipIndex = 0
    /// The clip lit (-1 = none yet: the sound has not reached the first).
    private var litIndex = -1
    /// Play from the cursor when the chapter being read is shown (the
    /// chapter changed by hand while playing).
    private var playWhenShown = false
    /// The sound went past the chapter's last clip and plays on: the next
    /// chapter is being read, and is lit where the sound is when it comes
    /// (no seek - owner 18:46: a word half said where the reader jumped).
    private var playingOn = false
    /// The sound's last time, seconds.
    private var lastTime = 0.0
    /// Where to go in the chapter being read (a text id: the place kept,
    /// or a contents entry's element; "" = its start).
    private var pendingAt = ""
    /// Light `pendingAt` when the chapter comes (the place: "the sentence
    /// lit, and Play starts there", as the other readers).
    private var pendingLight = false
    /// A sentence back crossed into the chapter before: light its last
    /// sentence when it comes.
    private var pendingLastSentence = false
    /// Each clip's text (for the phrase / sentence it is in).
    private var clipText: [String] = []
    /// Each clip's phrase: the first and last clip of it.
    private var phraseOf: [ClosedRange<Int>] = []
    /// Each clip's sentence: the first and last clip of it.
    private var sentenceOf: [ClosedRange<Int>] = []
    /// When the place was last kept.
    private var savedAt = Date.distantPast
    /// Counts the opens: an answer for a book closed meanwhile is dropped.
    private var generation = 0
    /// The sound.
    private let player = AudioPlayer()

    /// Now Playing was told the audio file's length (else told again once
    /// it is known).
    private var nowDurationKnown = false

    /// Made once, by `shared`.
    private init() {
        player.onTime = { [weak self] time in
            self?.tick(time)
        }
        NowPlaying.shared.onCommand = { [weak self] command in
            self?.remote(command) ?? false
        }
    }

    /// The app went to the background (Home, the TV button): the sound
    /// paused unless Play in the background is On (the menus; Off by
    /// default). Control Centre over the app only makes it inactive - the
    /// book plays on there.
    func appLeft() {
        guard playing, !ReaderSettings.shared.playInBackground else { return }
        togglePlay()
        debugLog("sound: paused - the app was left (Play in the background is Off)")
    }

    /// A command from Control Centre or the remote outside the app (Now
    /// Playing): Play, Pause, Play / Pause, the next sentence, the one
    /// before.
    /// - Parameter command: the command.
    /// - Returns: it could be done (a book open).
    private func remote(_ command: NowPlaying.Command) -> Bool {
        guard isOpen, !clips.isEmpty else { return false }
        switch command {
        case .play:
            if !playing {
                play()
            }
        case .pause:
            if playing {
                togglePlay()
            }
        case .toggle:
            togglePlay()
        case .next:
            sentence(1)
        case .previous:
            sentence(-1)
        }
        return true
    }

    /// Tells Now Playing after a seek (the player's own time is the one
    /// before until the seek is done).
    /// - Parameter seconds: where the sound goes.
    private func nowPlayingAt(_ seconds: Double) {
        guard let entry else { return }
        let covers = CoverStore.shared
        let duration = player.duration
        nowDurationKnown = duration > 0
        NowPlaying.shared.show(title: title, author: covers.meta[entry.id]?.author ?? "",
                               chapter: "Chapter \(chapter + 1) of \(chapters.count)", coverKey: entry.id,
                               cover: covers.image(entry.id), duration: duration, elapsed: seconds,
                               rate: playing ? ReaderSettings.shared.speed : 0)
    }

    /// Tells Now Playing what plays and where (the title, the author, the
    /// chapter, the cover, the place in the audio file, the speed or 0
    /// when paused); nothing when no book is open.
    private func nowPlaying() {
        guard let entry, !clips.isEmpty || playing else {
            if entry == nil {
                NowPlaying.shared.clear()
            }
            return
        }
        let covers = CoverStore.shared
        let duration = player.duration
        nowDurationKnown = duration > 0
        NowPlaying.shared.show(title: title, author: covers.meta[entry.id]?.author ?? "",
                               chapter: "Chapter \(chapter + 1) of \(chapters.count)", coverKey: entry.id,
                               cover: covers.image(entry.id), duration: duration, elapsed: player.time,
                               rate: playing ? ReaderSettings.shared.speed : 0)
    }

    /// A book is open.
    var isOpen: Bool { entry != nil }

    /// The blocks the lit word and its phrase / sentence are in (the page
    /// gives the highlight to those only - zip 39).
    /// - Returns: their ids.
    func blocksLit() -> Set<Int> {
        var result: Set<Int> = []
        if let block = blockOf[currentId] {
            result.insert(block)
        }
        for id in litIds {
            if let block = blockOf[id] {
                result.insert(block)
            }
        }
        return result
    }

    /// Opens a book of the library at the chapter it was left at.
    /// - Parameter book: the book.
    func open(_ book: LibraryEntry) {
        guard let source = StreamLibrary.shared.source(for: book) else {
            debugLog("book: " + book.book.fileName + " - " + (book.isWeb ?
                "its library's list has not come (or gave no size)" : "its BookManager is not on the network"))
            return
        }
        stopSound()
        generation += 1
        let mine = generation
        identity = BookModel.identity(of: book)
        BookModel.noteOpened(book.id, identity)
        entry = book
        self.source = source
        contents = []
        title = CoverStore.shared.title(of: book)
        busy = "Opening " + title + "..."
        problem = ""
        chapters = []
        blocks = []
        clips = []
        chapter = 0
        cursor = 0
        pendingLastSentence = false
        currentId = ""
        zip = nil
        audioURLs = [:]
        audioWhy = [:]
        let start = Date()
        debugLog("book: opening " + book.book.fileName + " from " + source.origin)
        Task.detached(priority: .userInitiated) {
            var opened: ZipArchive?
            var found: [Chapter] = []
            var toc: [ContentsItem] = []
            var why = ""
            var identifier = ""
            do {
                let archive = try await ZipArchive(source: source)
                let package = try await EpubPackage.read(archive)
                opened = archive
                identifier = package.identifier
                for id in package.spine {
                    guard let item = package.items[id], item.mediaType.contains("html") else { continue }
                    let overlay = package.items[item.mediaOverlay]?.path ?? ""
                    found.append(Chapter(path: item.path, overlay: overlay))
                }
                if found.isEmpty {
                    why = "the book has no chapters"
                }
                // the contents, each entry placed in a chapter (one not in
                // the reading order is left out)
                for entry in await BookContents.read(archive, package) {
                    guard let chapter = found.firstIndex(where: { $0.path == entry.path }) else { continue }
                    toc.append(ContentsItem(id: toc.count, title: entry.title, level: entry.level, chapter: chapter,
                                            fragment: entry.fragment))
                }
            } catch {
                why = "\(error)"
            }
            let archive = opened
            let list = found
            let items = toc
            let reason = why
            let calls = source.callCount
            let id = identifier
            await MainActor.run {
                BookModel.shared.opened(mine, archive, list, items, reason, calls, start, id)
            }
        }
    }

    /// Closes the book: the library again.
    func close() {
        guard let book = entry else { return }
        savePlace(force: true)
        stopSound()
        debugLog("book: closed " + book.book.fileName + " at chapter \(chapter + 1) of \(chapters.count)")
        generation += 1
        entry = nil
        NowPlaying.shared.clear()
        zip = nil
        source = nil
        blocks = []
        clips = []
        chapters = []
        busy = ""
        problem = ""
        currentId = ""
    }

    /// The next chapter (1) or the one before (-1); the sound goes on in it
    /// when it was playing.
    /// - Parameter step: 1 or -1.
    func go(_ step: Int) {
        guard busy.isEmpty, !chapters.isEmpty else { return }
        let next = chapter + step
        guard next >= 0, next < chapters.count else { return }
        let wasPlaying = playing
        stopSound()
        playWhenShown = wasPlaying
        show(next, step: step)
    }

    /// The sentence before (-1) or after (1) the one being read - the
    /// remote's Left / Right (owner 19:47). As the other readers' sentence
    /// back / on: on = the next sentence's start, always forward; back =
    /// this sentence's start, or the one before when at its start (playing:
    /// within 1.5 s of it). Past the chapter's last sentence = the next
    /// chapter's start; back from its first = the chapter before, at its
    /// last sentence. Playing, it plays from there; paused, the sentence is
    /// lit and Play starts there. Nothing lit = the first clip at or after
    /// the cursor's block lit. A chapter with no media overlay: the chapter.
    /// - Parameter step: -1 or 1.
    func sentence(_ step: Int) {
        guard busy.isEmpty, !chapters.isEmpty else { return }
        guard !clips.isEmpty else {
            go(step)
            return
        }
        guard litIndex >= 0, litIndex < clips.count else {
            let first = clips.firstIndex { (blockOf[$0.textId] ?? -1) >= cursor } ?? clips.count - 1
            goClip(first, step > 0 ? "on" : "back")
            return
        }
        let current = litIndex
        let start = sentenceStart(current)
        if step > 0 {
            let end = current < sentenceOf.count ? sentenceOf[current].upperBound : current
            guard end + 1 < clips.count else {
                if chapter + 1 < chapters.count {
                    debugLog("sound: sentence on - past chapter \(chapter + 1)'s last: the next chapter")
                    go(1)
                }
                return
            }
            goClip(end + 1, "on")
            return
        }
        let atStart: Bool
        if playing, audioURLs[clips[start].audio] == player.url, !player.url.isEmpty {
            atStart = lastTime - clips[start].begin < BookModel.backGrace
        } else {
            atStart = current <= start
        }
        if !atStart {
            goClip(start, "back")
        } else if start > 0 {
            goClip(sentenceStart(start - 1), "back")
        } else if chapter > 0 {
            debugLog("sound: sentence back - before chapter \(chapter + 1)'s first: the chapter before, at its last")
            pendingLastSentence = true
            go(-1)
        }
    }

    /// The first clip of a clip's sentence.
    /// - Parameter index: the clip.
    /// - Returns: its sentence's first clip.
    private func sentenceStart(_ index: Int) -> Int {
        index < sentenceOf.count ? sentenceOf[index].lowerBound : index
    }

    /// Goes to a clip by hand: playing, it plays from there; paused, it is
    /// lit (Play starts there) and the place kept.
    /// - Parameters:
    ///   - index: the clip.
    ///   - why: "on" or "back" (the log).
    private func goClip(_ index: Int, _ why: String) {
        debugLog("sound: sentence " + why + " - clip \(index + 1) of \(clips.count) (" + clips[index].textId + ")")
        if playing {
            startClip(index)
        } else {
            clipIndex = index
            light(index)
            savePlace(force: true)
        }
    }

    /// Goes to a contents entry; the sound goes on there when it was
    /// playing.
    /// - Parameter item: the entry.
    func go(to item: ContentsItem) {
        guard busy.isEmpty, item.chapter < chapters.count else { return }
        let wasPlaying = playing
        stopSound()
        playWhenShown = wasPlaying
        pendingAt = item.fragment
        pendingLight = false
        debugLog("book: contents - \"" + item.title + "\" (chapter \(item.chapter + 1))")
        show(item.chapter, step: 1)
    }

    /// The speed changed (the menu): heard at once.
    func speedChanged() {
        player.rate = ReaderSettings.shared.speed
        debugLog(String(format: "sound: speed %.1fx", ReaderSettings.shared.speed))
        nowPlaying()
    }

    /// The highlight changed (the menu): the clip lit again with it.
    func highlightChanged() {
        if litIndex >= 0, litIndex < clips.count {
            light(litIndex)
        }
    }

    /// Moves the page a block up (-1) or down (1); while playing, the sound
    /// goes on from there - unless it would start at the clip already lit
    /// (zip 40: a held Up over a chapter's heading and the blocks before its
    /// first clip started clip 1 again at every repeat, every 0.12 s).
    /// - Parameter step: -1 or 1.
    func move(_ step: Int) {
        let next = min(max(cursor + step, 0), max(blocks.count - 1, 0))
        guard next != cursor else { return }
        cursor = next
        if playing {
            if !clips.isEmpty, startIndex() == litIndex {
                return
            }
            play()
        } else {
            // the word lit before is no longer the place
            currentId = ""
            litIds = []
            litIndex = -1
            savePlace(force: true)
        }
    }

    /// Play / Pause.
    func togglePlay() {
        if playing {
            player.pause()
            playing = false
            savePlace(force: true)
            debugLog("sound: paused")
        } else {
            play()
        }
    }

    /// Plays from the first clip at or after the cursor's block (the one
    /// in the middle of the screen).
    func play() {
        guard !clips.isEmpty else {
            debugLog("sound: chapter \(chapter + 1) has no media overlay - nothing to play")
            return
        }
        startClip(startIndex())
    }

    /// The clip Play starts at: the word lit (the place kept, a pause) when
    /// it is on the cursor's block; else the first clip at or after that
    /// block.
    /// - Returns: the clip's index (0 when there are none).
    private func startIndex() -> Int {
        if !currentId.isEmpty, blockOf[currentId] == cursor,
           let lit = clips.firstIndex(where: { $0.textId == currentId }) {
            return lit
        }
        return clips.firstIndex { (blockOf[$0.textId] ?? -1) >= cursor } ?? 0
    }

    /// Plays from a clip: its audio loaded when it is another file.
    /// - Parameter index: the clip.
    private func startClip(_ index: Int) {
        let clip = clips[index]
        guard let address = audioURLs[clip.audio], !address.isEmpty else {
            debugLog("sound: " + clip.audio + " cannot be played - " + (audioWhy[clip.audio] ?? "not found"))
            playing = false
            return
        }
        player.load(address)
        player.rate = ReaderSettings.shared.speed
        NowPlaying.shared.start()
        player.play(from: clip.begin)
        playing = true
        clipIndex = index
        litIndex = -1
        light(index)
        // the place moved (a seek): Now Playing told
        nowPlayingAt(clip.begin)
        debugLog("sound: playing from clip \(index + 1) of \(clips.count) (" + clip.textId +
            String(format: ", %.2f s)", clip.begin))
    }

    /// The sound's time: the clip being read lit, the page following it.
    /// Within one audio file the sound plays straight through - never a
    /// jump forward (a gap between two clips is the speaker's, and a
    /// word's clip may end before the word does: owner 18:46, "a word is
    /// half said then the next word starts"); only a clip in another file,
    /// or one earlier in the file, is sought. Past the chapter's last clip
    /// the sound plays on and the next chapter is read, lit where the sound
    /// is when it comes.
    /// - Parameter time: seconds in the audio.
    private func tick(_ time: Double) {
        lastTime = time
        guard playing, clipIndex < clips.count else { return }
        // the file's length comes after it starts: Now Playing told once
        if !nowDurationKnown, player.duration > 0 {
            nowPlaying()
        }
        // the last clip of this file begun by now
        var index = clipIndex
        while index + 1 < clips.count, clips[index + 1].audio == clips[index].audio,
              clips[index + 1].begin >= clips[index].begin, time >= clips[index + 1].begin - 0.02 {
            index += 1
        }
        if time >= clips[index].begin - 0.02, index != litIndex {
            clipIndex = index
            light(index)
        }
        let clip = clips[index]
        guard time >= clip.end - 0.02, index == litIndex else { return }
        if index + 1 < clips.count {
            let next = clips[index + 1]
            // another file, or back in this one: sought
            if next.audio != clip.audio || next.begin < clip.begin {
                startClip(index + 1)
            }
            return
        }
        // the chapter's last clip read: the sound plays on, the next
        // chapter is read
        guard !playingOn, busy.isEmpty else { return }
        if chapter + 1 < chapters.count {
            debugLog("sound: chapter \(chapter + 1)'s end - the next read while the sound plays on")
            playingOn = true
            show(chapter + 1, step: 1)
        } else {
            player.pause()
            playing = false
            debugLog("sound: the book's end")
        }
    }

    /// The next chapter came while the sound played on: lit where the sound
    /// is - sought only when its first clip is in another file, or behind
    /// the sound.
    private func carryOn() {
        playingOn = false
        guard playing, let first = clips.first else { return }
        let sameFile = audioURLs[first.audio] == player.url && !player.url.isEmpty
        if sameFile, first.begin >= lastTime - 1 {
            clipIndex = 0
            litIndex = -1
            currentId = ""
            debugLog("sound: chapter \(chapter + 1) - read on without a seek" +
                String(format: " (its first clip at %.2f s, the sound at %.2f s)", first.begin, lastTime))
            // the chapter's name in Now Playing
            nowPlaying()
        } else {
            startClip(0)
        }
    }

    /// Lights a clip's text; the page follows it.
    /// - Parameter index: the clip.
    private func light(_ index: Int) {
        litIndex = index
        currentId = clips[index].textId
        var around: ClosedRange<Int>?
        switch ReaderSettings.shared.highlight {
        case .word:
            around = nil
        case .phrase:
            around = index < phraseOf.count ? phraseOf[index] : nil
        case .sentence:
            around = index < sentenceOf.count ? sentenceOf[index] : nil
        }
        if let around {
            // Trailing: only up to the word (the other readers' HighTrailing)
            let last = ReaderSettings.shared.highlightTrailing ? min(index, around.upperBound) : around.upperBound
            litIds = Set(clips[around.lowerBound...max(last, around.lowerBound)].map(\.textId))
        } else {
            litIds = []
        }
        if let block = blockOf[currentId], block != cursor {
            cursor = block
        }
        savePlace(force: false)
    }

    /// Keeps the place: the chapter, and the word lit (else the first clip
    /// on the cursor's block).
    /// - Parameter force: now (else at most every 2 s).
    private func savePlace(force: Bool) {
        guard entry != nil, !identity.isEmpty, !chapters.isEmpty, busy.isEmpty else { return }
        guard force || Date().timeIntervalSince(savedAt) >= BookModel.saveEvery else { return }
        savedAt = Date()
        var places = BookModel.places()
        places[identity] = chapter
        UserDefaults.standard.set(places, forKey: BookModel.placesKey)
        var word = currentId
        if word.isEmpty {
            word = clips.first(where: { (blockOf[$0.textId] ?? -1) >= cursor })?.textId ?? ""
        }
        var ids = UserDefaults.standard.dictionary(forKey: BookModel.placeIdsKey) as? [String: String] ?? [:]
        ids[identity] = word
        UserDefaults.standard.set(ids, forKey: BookModel.placeIdsKey)
    }

    /// Each clip's phrase and sentence: a phrase ends at a mark of
    /// punctuation (, ; : . ! ? or a dash - the other readers' EndsPhrase),
    /// a sentence at . ! ? (quotes and brackets after them allowed); both
    /// end with their block.
    private func makeUnits() {
        phraseOf = []
        sentenceOf = []
        var phraseStart = 0
        var sentenceStart = 0
        for index in clips.indices {
            let text = index < clipText.count ? clipText[index] : ""
            let trimmed = text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines
                .union(CharacterSet(charactersIn: "\"'\u{201D}\u{2019})]")))
            let last = trimmed.last
            let blockEnds = index + 1 >= clips.count ||
                blockOf[clips[index + 1].textId] != blockOf[clips[index].textId]
            let sentenceEnds = blockEnds || last.map { ".!?".contains($0) } == true
            let phraseEnds = sentenceEnds || last.map { ",;:\u{2014}\u{2013}-".contains($0) } == true
            if phraseEnds {
                for _ in phraseStart...index {
                    phraseOf.append(phraseStart...index)
                }
                phraseStart = index + 1
            }
            if sentenceEnds {
                for _ in sentenceStart...index {
                    sentenceOf.append(sentenceStart...index)
                }
                sentenceStart = index + 1
            }
        }
    }

    /// Stops the sound, nothing lit.
    private func stopSound() {
        player.pause()
        playing = false
        playWhenShown = false
        playingOn = false
        litIndex = -1
        currentId = ""
        litIds = []
    }

    /// The book is open, or could not be.
    /// - Parameters:
    ///   - mine: the open it answers.
    ///   - archive: the ZIP (nil = not opened).
    ///   - list: the chapters.
    ///   - why: why not, when it was not opened.
    ///   - calls: the calls made, for the log.
    ///   - start: when the open began.
    ///   - identifier: the package's dc:identifier ("" = none).
    private func opened(_ mine: Int, _ archive: ZipArchive?, _ list: [Chapter], _ items: [ContentsItem],
                        _ why: String, _ calls: Int, _ start: Date, _ identifier: String) {
        guard mine == generation, let book = entry else { return }
        let took = String(format: "%.1f s", Date().timeIntervalSince(start))
        guard let archive, why.isEmpty else {
            busy = ""
            problem = why
            debugLog("book: " + book.book.fileName + " not opened - " + why + " (\(calls) call(s), " + took + ")")
            return
        }
        zip = archive
        chapters = list
        contents = items
        let read = list.filter { !$0.overlay.isEmpty }.count
        debugLog("book: " + book.book.fileName + " open - \(list.count) chapter(s), \(read) read aloud, " +
            "\(items.count) in the contents (\(calls) call(s), " + took + ")")
        // the identity from the package itself (the library's titles may
        // not have had it): the time in Recent moved to it
        let known = BookModel.identity(name: book.id, identifier: identifier)
        if known != identity {
            BookModel.forget(identity)
            identity = known
            BookModel.noteOpened(book.id, identity)
            TopShelf.write()
        }
        // a book read before: its chapter, the word lit; a new one: the first
        // chapter read aloud (its start - the other readers' first clip)
        // (the place under the book's identity - any copy of it; else under
        // a copy's name, as kept before zip 41)
        let places = BookModel.places()
        let before = BookModel.nameKeptUnder(book, identifier, places)
        let kept = places[identity] ?? places[before] ?? (list.firstIndex { !$0.overlay.isEmpty } ?? 0)
        let ids = UserDefaults.standard.dictionary(forKey: BookModel.placeIdsKey) as? [String: String] ?? [:]
        pendingAt = ids[identity] ?? ids[before] ?? ""
        pendingLight = !pendingAt.isEmpty
        // it plays at once (owner 20:11: "the default action on entering a
        // book to play automatically") - from the word lit, else the start
        playWhenShown = read > 0
        debugLog("book: plays when shown - " + (pendingLight ? "from the word it was left at" : "from the start"))
        show(min(max(kept, 0), list.count - 1), step: 1)
    }

    /// Reads and shows a chapter - its text, its media overlay and where
    /// its audio lies; one with no text (a cover page) is passed over in
    /// the direction of `step`.
    /// - Parameters:
    ///   - index: the chapter.
    ///   - step: 1 or -1 (which way to pass an empty one).
    private func show(_ index: Int, step: Int) {
        guard let archive = zip, let source, index >= 0, index < chapters.count else { return }
        let mine = generation
        let item = chapters[index]
        let known = Set(audioURLs.keys).union(audioWhy.keys)
        busy = "Reading chapter \(index + 1)..."
        Task.detached(priority: .userInitiated) {
            var read: [TextBlock] = []
            var overlay: [OverlayClip] = []
            var found: [String: String] = [:]
            var why = ""
            do {
                read = XHTMLText.blocks(try await archive.data(item.path))
                if !item.overlay.isEmpty {
                    overlay = MediaOverlay.clips(try await archive.data(item.overlay),
                                                 folder: EpubPackage.folder(of: item.overlay))
                }
            } catch {
                why = "\(error)"
            }
            // where each audio file lies in the book: played from there
            var whyNot: [String: String] = [:]
            for audio in Set(overlay.map(\.audio)) where !known.contains(audio) {
                guard let entry = archive.entries[audio] else {
                    whyNot[audio] = "not in the book"
                    continue
                }
                guard entry.method == 0 else {
                    whyNot[audio] = "compressed in the book (only stored audio is played where it lies)"
                    continue
                }
                do {
                    let offset = try await archive.dataOffset(entry)
                    found[audio] = source.sliceURL(offset: offset, length: entry.size,
                                                   type: BookModel.mediaType(audio))
                } catch {
                    whyNot[audio] = "\(error)"
                }
            }
            let blocks = read
            let clips = overlay
            let urls = found
            let reasons = whyNot
            let reason = why
            await MainActor.run {
                BookModel.shared.chapterRead(mine, index, step, blocks, clips, urls, reasons, reason)
            }
        }
    }

    /// A chapter was read.
    /// - Parameters:
    ///   - mine: the open it belongs to.
    ///   - index: the chapter.
    ///   - step: which way an empty one is passed.
    ///   - read: its blocks.
    ///   - overlay: its clips.
    ///   - urls: the audio files found, their /slice addresses.
    ///   - whyNot: the audio files that cannot be played, why.
    ///   - why: why not, when it could not be read.
    private func chapterRead(_ mine: Int, _ index: Int, _ step: Int, _ read: [TextBlock],
                             _ overlay: [OverlayClip], _ urls: [String: String], _ whyNot: [String: String],
                             _ why: String) {
        guard mine == generation, let book = entry else { return }
        if !why.isEmpty {
            debugLog("book: chapter \(index + 1) not read - " + why)
        }
        audioURLs.merge(urls) { old, _ in old }
        audioWhy.merge(whyNot) { old, _ in old }
        for (audio, address) in urls {
            debugLog("sound: " + audio + " - played from " + (source?.origin ?? "?") + " (" +
                address.components(separatedBy: "&token=")[0] + ")")
        }
        for (audio, reason) in whyNot {
            debugLog("sound: " + audio + " cannot be played - " + reason)
        }
        // nothing to read in it: the next one that way
        if read.isEmpty, index + step >= 0, index + step < chapters.count {
            show(index + step, step: step)
            return
        }
        busy = ""
        chapter = index
        blocks = read
        clips = overlay
        cursor = 0
        currentId = ""
        litIds = []
        blockOf = [:]
        // each clip's text, and the text after it up to the next clip (a
        // word's clip covers the word, not the comma or full stop after it
        // - those end its phrase / sentence: owner 19:04, "Phrase and
        // Sentence highlight the same text")
        let clipIds = Set(overlay.map(\.textId))
        var textOf: [String: String] = [:]
        var after: [String: String] = [:]
        for block in read {
            var lastClip = ""
            for segment in block.segments {
                for id in segment.ids {
                    if blockOf[id] == nil {
                        blockOf[id] = block.id
                    }
                    textOf[id, default: ""] += segment.text
                }
                if let clip = segment.ids.first(where: { clipIds.contains($0) }) {
                    lastClip = clip
                } else if !lastClip.isEmpty {
                    after[lastClip, default: ""] += segment.text
                }
            }
        }
        clipText = overlay.map { (textOf[$0.textId] ?? "") + (after[$0.textId] ?? "") }
        makeUnits()
        litIndex = -1
        // where the reader goes in it: the place kept (the word lit), a
        // contents entry's element, else its start
        let at = pendingAt
        let lightIt = pendingLight
        let lastSentence = pendingLastSentence
        pendingAt = ""
        pendingLight = false
        pendingLastSentence = false
        if lastSentence, !overlay.isEmpty {
            // a sentence back from the next chapter's first: this one's last
            let start = sentenceStart(overlay.count - 1)
            if let block = blockOf[overlay[start].textId] {
                cursor = block
            }
            clipIndex = start
            light(start)
        } else if !at.isEmpty, let block = blockOf[at] {
            cursor = block
            if lightIt, let clip = overlay.firstIndex(where: { $0.textId == at }) {
                clipIndex = clip
                light(clip)
            }
        }
        savePlace(force: true)
        _ = book
        let matched = overlay.filter { blockOf[$0.textId] != nil }.count
        debugLog("book: chapter \(index + 1) of \(chapters.count) - \(read.count) block(s), \(overlay.count) clip(s)" +
            (overlay.isEmpty ? "" : " (\(matched) found in the text)"))
        if playingOn {
            carryOn()
        } else if playWhenShown {
            playWhenShown = false
            play()
        }
    }

    /// An audio file's media type, by its extension.
    /// - Parameter path: its path.
    /// - Returns: the type.
    nonisolated private static func mediaType(_ path: String) -> String {
        let lower = path.lowercased()
        if lower.hasSuffix(".mp3") {
            return "audio/mpeg"
        }
        if lower.hasSuffix(".wav") {
            return "audio/wav"
        }
        if lower.hasSuffix(".aac") {
            return "audio/aac"
        }
        return "audio/mp4"
    }

    /// When each book was last opened: a book's identity (before zip 41 its
    /// name) to seconds since 1970 (none = never here).
    /// - Returns: the times.
    static func openedTimes() -> [String: Double] {
        UserDefaults.standard.dictionary(forKey: openedKey) as? [String: Double] ?? [:]
    }

    /// When a book in the library was last opened (any copy of it).
    /// - Parameters:
    ///   - entry: the book.
    ///   - times: openedTimes().
    /// - Returns: seconds since 1970 (0 = never here).
    static func openedTime(of entry: LibraryEntry, _ times: [String: Double]) -> Double {
        times[identity(of: entry)] ?? times[entry.id] ?? 0
    }

    /// The copy of each book opened last: its identity to the copy's name.
    /// - Returns: the copies.
    static func openedCopies() -> [String: String] {
        UserDefaults.standard.dictionary(forKey: copyKey) as? [String: String] ?? [:]
    }

    /// A book's identity: "id:" + its package's dc:identifier once read
    /// (CoverStore's titles), else its name (bookmanager://... /
    /// library://...). Its place and its time in Recent are kept under it,
    /// so the same book in two libraries is one (owner 13:42; the lending
    /// library's note: a book's identity is not its file name). Two
    /// editions with one identifier share a place - their word ids are the
    /// text's, the same when the text is.
    /// - Parameter entry: the book.
    /// - Returns: the identity.
    static func identity(of entry: LibraryEntry) -> String {
        identity(name: entry.id, identifier: CoverStore.shared.meta[entry.id]?.identifier ?? "")
    }

    /// A book's identity from its name and its dc:identifier.
    /// - Parameters:
    ///   - name: its name.
    ///   - identifier: its dc:identifier ("" = none).
    /// - Returns: the identity.
    nonisolated static func identity(name: String, identifier: String) -> String {
        identifier.isEmpty ? name : "id:" + identifier
    }

    /// A book opened now: its time in Recent under its identity, this copy
    /// the one the Top Shelf opens; its name's own time (kept before zip
    /// 41) dropped, so it is on the shelf once.
    /// - Parameters:
    ///   - name: the copy's name.
    ///   - identity: the book's identity.
    private static func noteOpened(_ name: String, _ identity: String) {
        var times = openedTimes()
        times[identity] = Date().timeIntervalSince1970
        if identity != name {
            times[name] = nil
        }
        UserDefaults.standard.set(times, forKey: openedKey)
        var copies = openedCopies()
        copies[identity] = name
        UserDefaults.standard.set(copies, forKey: copyKey)
    }

    /// The name a book's place was kept under before zip 41: this copy's,
    /// else that of the copy of the same book (one dc:identifier) opened
    /// last that has one.
    /// - Parameters:
    ///   - book: the book.
    ///   - identifier: its dc:identifier ("" = none).
    ///   - places: the places kept.
    /// - Returns: the name.
    private static func nameKeptUnder(_ book: LibraryEntry, _ identifier: String, _ places: [String: Int]) -> String {
        if places[book.id] != nil || identifier.isEmpty {
            return book.id
        }
        let times = openedTimes()
        let names = CoverStore.shared.meta.filter { $0.value.identifier == identifier && places[$0.key] != nil }
            .map(\.key)
        return names.max { (times[$0] ?? 0) < (times[$1] ?? 0) } ?? book.id
    }

    /// A time in Recent dropped (an identity that turned out another).
    /// - Parameter key: the identity.
    private static func forget(_ key: String) {
        var times = openedTimes()
        times[key] = nil
        UserDefaults.standard.set(times, forKey: openedKey)
        var copies = openedCopies()
        copies[key] = nil
        UserDefaults.standard.set(copies, forKey: copyKey)
    }

    /// The places kept: a book's identity (before zip 41 its name) to its
    /// chapter.
    /// - Returns: the places.
    private static func places() -> [String: Int] {
        UserDefaults.standard.dictionary(forKey: placesKey) as? [String: Int] ?? [:]
    }
}
