// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// The library's menu, as the other readers' (Epubunum zip 447): held
/// Select on a cover = that book's menu (its title as the menu's title -
/// "... - unavailable" when it cannot be read now; Open book first, only
/// when it can be; Get books from BookManager); the Menu button at the
/// top = the library's own rows (Library order, Text size, Speed, Play in
/// the background, Book storage, About, Get books from BookManager). No
/// faded rows: a row that can do nothing is left out. Driven by its own
/// RemoteInput (the panel
/// takes the remote's focus): Up / Down choose, Left / Right change a
/// value, Select chooses, Back or Play / Pause closes. Main thread only.
@Observable
final class LibraryMenu {
    /// A row of the menu.
    enum Row {
        /// Open book (the book's menu, when it can be read).
        case open
        /// Get books from BookManager (the link panel).
        case getBooks
        /// The library's order.
        case sort
        /// The text size.
        case textSize
        /// The speed.
        case speed
        /// Play in the background: On / Off.
        case background
        /// The free space (a value only).
        case storage
        /// The version (a value only).
        case about
    }

    /// The library's one menu.
    static let shared = LibraryMenu()

    /// It is open.
    private(set) var isOpen = false
    /// Its rows.
    private(set) var rows: [Row] = []
    /// The row chosen.
    private(set) var row = 0
    /// The book it is for (nil = the library's own menu).
    private(set) var book: LibraryEntry?
    /// The book whose menu was open last (its cover takes the focus back),
    /// or menuButton (the Menu button does).
    private(set) var lastBook = ""
    /// When it was closed (a press just after it is not a choice).
    private(set) var closedAt = Date.distantPast

    /// lastBook's value for the library's own menu: the focus goes back to
    /// its Menu button.
    static let menuButton = "menu"

    /// Made once, by `shared`.
    private init() {}

    /// A book's menu (held Select on its cover).
    /// - Parameter entry: the book.
    func open(for entry: LibraryEntry) {
        let problem = CoverStore.shared.meta[entry.id]?.problem ?? ""
        book = entry
        lastBook = entry.id
        var list: [Row] = []
        if entry.available, problem.isEmpty {
            list.append(.open)
        }
        list.append(.getBooks)
        rows = list
        row = 0
        isOpen = true
        debugLog("library: the menu of " + entry.book.fileName + (rows.first == .open ? "" : " (unavailable)"))
    }

    /// The library's own menu (its Menu button).
    func openLibrary() {
        book = nil
        lastBook = LibraryMenu.menuButton
        rows = [.sort, .textSize, .speed, .background, .storage, .about, .getBooks]
        row = 0
        isOpen = true
        debugLog("library: its menu")
    }

    /// Closes.
    func close() {
        guard isOpen else { return }
        isOpen = false
        closedAt = Date()
    }

    /// The menu's title: the book's (" - unavailable" when it cannot be
    /// opened now), else "Library".
    var title: String {
        guard let book else { return "Library" }
        return CoverStore.shared.title(of: book) + (rows.first == .open ? "" : " - unavailable")
    }

    /// A row's name.
    /// - Parameter row: the row.
    /// - Returns: its name.
    func name(_ row: Row) -> String {
        switch row {
        case .open: return "Open book"
        case .getBooks: return "Get books from BookManager"
        case .sort: return "Library order"
        case .textSize: return "Text size"
        case .speed: return "Speed"
        case .background: return "Play in the background"
        case .storage: return "Book storage"
        case .about: return "About"
        }
    }

    /// A row's value ("" = none).
    /// - Parameter row: the row.
    /// - Returns: its value.
    func value(_ row: Row) -> String {
        let settings = ReaderSettings.shared
        switch row {
        case .sort:
            return settings.librarySort.name
        case .textSize:
            return String(Int(settings.textSize))
        case .speed:
            return String(format: "%.1fx", settings.speed)
        case .background:
            return settings.playInBackground ? "On" : "Off"
        case .storage:
            return LibraryMenu.freeText()
        case .about:
            return "epubunum " + Version.text
        default:
            return ""
        }
    }

    /// Left / Right change the row's value.
    /// - Parameter row: the row.
    /// - Returns: they do.
    func stepped(_ row: Row) -> Bool {
        row == .sort || row == .textSize || row == .speed || row == .background
    }

    /// A press while the menu is open.
    /// - Parameter type: the button.
    func press(_ type: UIPress.PressType) {
        guard row < rows.count else {
            close()
            return
        }
        let current = rows[row]
        switch type {
        case .upArrow:
            row = max(row - 1, 0)
        case .downArrow:
            row = min(row + 1, rows.count - 1)
        case .leftArrow, .rightArrow:
            step(current, type == .rightArrow ? 1 : -1)
        case .select:
            choose(current)
        case .menu, .playPause:
            close()
        default:
            break
        }
    }

    /// Left / Right on a row with a value.
    /// - Parameters:
    ///   - row: the row.
    ///   - step: 1 or -1.
    private func step(_ row: Row, _ step: Int) {
        let settings = ReaderSettings.shared
        switch row {
        case .sort:
            settings.stepSort(step)
            debugLog("library: order " + settings.librarySort.name)
        case .textSize:
            settings.stepSize(step)
            debugLog("library: text size \(Int(settings.textSize))")
        case .speed:
            settings.stepSpeed(step)
            debugLog(String(format: "library: speed %.1fx", settings.speed))
        case .background:
            settings.playInBackground.toggle()
            debugLog("library: play in the background " + (settings.playInBackground ? "On" : "Off"))
        default:
            break
        }
    }

    /// Select on a row.
    /// - Parameter row: the row.
    private func choose(_ row: Row) {
        switch row {
        case .open:
            guard let book else { return }
            close()
            debugLog("library: Open book - " + book.book.fileName)
            BookModel.shared.open(book)
        case .getBooks:
            close()
            debugLog("library: Get books from BookManager chosen (the menu)")
            LinkModel.shared.openPanel()
        case .storage, .about:
            break
        default:
            step(row, 1)
        }
    }

    /// The device's free space as the menu shows it.
    /// - Returns: "1.19 GB free", or "" when not known.
    private static func freeText() -> String {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
              let values = try? caches.resourceValues(forKeys: [.volumeAvailableCapacityKey]),
              let free = values.volumeAvailableCapacity else {
            return ""
        }
        return String(format: "%.2f GB free", Double(free) / 1_000_000_000)
    }
}

/// The library's menu over the library: the rows in the menu panel, the
/// remote's presses taken by its own RemoteInput.
struct LibraryMenuView: View {
    /// The menu.
    private let menu = LibraryMenu.shared

    /// The panel.
    var body: some View {
        MenuPanel(title: menu.title, foot: "Up / Down choose - Left / Right change - Select - Back closes") {
            ForEach(Array(menu.rows.enumerated()), id: \.offset) { index, row in
                MenuRow(name: menu.name(row), value: menu.value(row), chosen: menu.row == index,
                        stepped: menu.stepped(row))
            }
        }
        .background(RemoteInput { type in
            menu.press(type)
        })
    }
}
