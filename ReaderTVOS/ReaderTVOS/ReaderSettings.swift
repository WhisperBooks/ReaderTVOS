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

/// The reader's settings, kept between runs in UserDefaults "settings":
/// the speed, the text size, the highlight. Main thread only.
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
    /// What is lit while reading aloud.
    var highlight: HighlightUnit = .word {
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
        }
    }

    /// Kept for the next run.
    private func save() {
        UserDefaults.standard.set(["speed": Double(speed), "textSize": textSize, "highlight": highlight.rawValue],
                                  forKey: ReaderSettings.key)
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

    /// The next highlight (1) or the one before (-1), round.
    /// - Parameter step: 1 or -1.
    func stepHighlight(_ step: Int) {
        let count = HighlightUnit.allCases.count
        highlight = HighlightUnit(rawValue: (highlight.rawValue + step + count) % count) ?? .word
    }
}
