// ReaderTVOS - epubunum's reader for the Apple TV.

import Foundation
import Observation

/// What is lit while the book is read aloud (the other readers' Highlight).
enum HighlightUnit: Int, CaseIterable {
    /// The word alone.
    case word
    /// The phrase the word is in (between marks of punctuation), pale, the
    /// word over it.
    case phrase
    /// The sentence the word is in, pale, the word over it.
    case sentence

    /// Its name in the menu.
    var name: String {
        switch self {
        case .word: return "Word"
        case .phrase: return "Phrase"
        case .sentence: return "Sentence"
        }
    }
}

/// The library's order (the other readers' TLibrarySort: Recent, Title,
/// Author - Year and Genre not yet, the package's dates and subjects are
/// not read here).
enum LibrarySort: String, CaseIterable {
    /// The books opened last first, then the others by title.
    case recent
    /// By title.
    case title
    /// By author, then title.
    case author

    /// Its name in the menu.
    var name: String {
        switch self {
        case .recent: return "Recent"
        case .title: return "Title"
        case .author: return "Author"
        }
    }
}

/// The reader's settings, kept between runs in UserDefaults "settings":
/// the speed, the text size, the highlight (its unit, All / Trailing, the
/// word in its own colour - the other readers' HighUnit, HighTrailing,
/// HighWord). Main thread only.
@Observable
final class ReaderSettings {
    /// The app's settings.
    static let shared = ReaderSettings()
    /// UserDefaults' key.
    private static let key = "settings"
    /// The speeds offered (the other readers': 0.5x - 1.5x by 0.1).
    static let speeds: [Float] = [0.5, 0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3, 1.4, 1.5]
    /// The text sizes offered, points (a paragraph's; 38 at first).
    static let sizes: [Double] = [28, 32, 35, 38, 42, 46, 52, 58]

    /// The playing speed (1 = as recorded).
    var speed: Float = 1 {
        didSet { save() }
    }
    /// A paragraph's text size, points.
    var textSize: Double = 38 {
        didSet { save() }
    }
    /// What is lit while reading aloud - the sentence for a new install
    /// (owner 21:02: "Highlight = Sentence + Highlight Type = All +
    /// Highlight Word = On"; Epubunum zip 462 the same); kept once chosen.
    var highlight: HighlightUnit = .sentence {
        didSet { save() }
    }
    /// The phrase / sentence lit only up to the word (Trailing), else all
    /// of it (All).
    var highlightTrailing = false {
        didSet { save() }
    }
    /// The word over the phrase / sentence in its own colour (On), else the
    /// whole of it in the word's colour (Off).
    var highlightWord = true {
        didSet { save() }
    }
    /// The library's order.
    var librarySort: LibrarySort = .recent {
        didSet { save() }
    }
    /// The book plays on when the app is left (Home, the TV button) -
    /// Off by default (owner 21:18: "I'm not sure we want it to keep
    /// playing when not in app - could be a menu option with default off").
    var playInBackground = false {
        didSet { save() }
    }
    /// The library chosen in Select Library ("bookmanager", "public"; "" =
    /// none chosen yet - `shownLibrary` decides).
    var library = "" {
        didSet { save() }
    }

    /// Read back from UserDefaults.
    private init() {
        if let kept = UserDefaults.standard.dictionary(forKey: ReaderSettings.key) {
            if let value = kept["speed"] as? Double, ReaderSettings.speeds.contains(Float(value)) {
                speed = Float(value)
            }
            if let value = kept["textSize"] as? Double, ReaderSettings.sizes.contains(value) {
                textSize = value
            }
            if let value = kept["highlight"] as? Int, let unit = HighlightUnit(rawValue: value) {
                highlight = unit
            }
            if let value = kept["highlightTrailing"] as? Bool {
                highlightTrailing = value
            }
            if let value = kept["highlightWord"] as? Bool {
                highlightWord = value
            }
            if let value = kept["librarySort"] as? String, let sort = LibrarySort(rawValue: value) {
                librarySort = sort
            }
            if let value = kept["playInBackground"] as? Bool {
                playInBackground = value
            }
            if let value = kept["library"] as? String {
                library = value
            }
        }
    }

    /// Kept for the next run.
    private func save() {
        UserDefaults.standard.set(["speed": Double(speed), "textSize": textSize, "highlight": highlight.rawValue,
                                   "highlightTrailing": highlightTrailing, "highlightWord": highlightWord,
                                   "librarySort": librarySort.rawValue, "playInBackground": playInBackground,
                                   "library": library],
                                  forKey: ReaderSettings.key)
    }

    /// The library shown: the one chosen, else BookManager's when this
    /// Apple TV is paired with a BookManager, else Public (owner 11:50:
    /// "default to BookManager though if it's connected" - a new install,
    /// and App Review, see the public library's books at once).
    var shownLibrary: String {
        if Libraries.info(library) != nil {
            return library
        }
        // read so the library is shown again after a pairing
        _ = LinkModel.shared.pairings
        return LinkSettings.tokensText.isEmpty ? Libraries.publicId : Libraries.bookManagerId
    }

    /// The next speed up (1) or down (-1), within the ones offered.
    /// - Parameter step: 1 or -1.
    func stepSpeed(_ step: Int) {
        let at = ReaderSettings.speeds.firstIndex(where: { abs($0 - speed) < 0.01 }) ?? 5
        speed = ReaderSettings.speeds[min(max(at + step, 0), ReaderSettings.speeds.count - 1)]
    }

    /// The next text size up (1) or down (-1).
    /// - Parameter step: 1 or -1.
    func stepSize(_ step: Int) {
        let at = ReaderSettings.sizes.firstIndex(of: textSize) ?? 3
        textSize = ReaderSettings.sizes[min(max(at + step, 0), ReaderSettings.sizes.count - 1)]
    }

    /// The next library order (1) or the one before (-1), round.
    /// - Parameter step: 1 or -1.
    func stepSort(_ step: Int) {
        let all = LibrarySort.allCases
        let at = all.firstIndex(of: librarySort) ?? 0
        librarySort = all[(at + step + all.count) % all.count]
    }

    /// The next highlight (1) or the one before (-1), round.
    /// - Parameter step: 1 or -1.
    func stepHighlight(_ step: Int) {
        let count = HighlightUnit.allCases.count
        highlight = HighlightUnit(rawValue: (highlight.rawValue + step + count) % count) ?? .word
    }
}
