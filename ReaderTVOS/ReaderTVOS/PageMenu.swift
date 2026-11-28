// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// The page's menu, opened by Select (the other readers' pad menu): Back to
/// the book, Contents (a list of the chapters' titles), Speed, Text size,
/// Highlight, Library. Driven by the page's own presses (RemoteInput): Up /
/// Down choose a row, Left / Right change a value, Select chooses, Back
/// closes (in the contents: back to the menu). Main thread only.
@Observable
final class PageMenu {
    /// The menu's rows.
    enum Row: Int, CaseIterable {
        /// Back to the book (closes the menu).
        case resume
        /// The contents.
        case contents
        /// The speed.
        case speed
        /// The text size.
        case textSize
        /// The highlight.
        case highlight
        /// The library (closes the book).
        case library

        /// Its name.
        var name: String {
            switch self {
            case .resume: return "Back to the book"
            case .contents: return "Contents"
            case .speed: return "Speed"
            case .textSize: return "Text size"
            case .highlight: return "Highlight"
            case .library: return "Library"
            }
        }

        /// Left / Right change its value.
        var stepped: Bool {
            self == .speed || self == .textSize || self == .highlight
        }
    }

    /// The page's one menu.
    static let shared = PageMenu()

    /// It is open.
    private(set) var isOpen = false
    /// The row chosen.
    private(set) var row = 0
    /// The contents are shown (instead of the rows).
    private(set) var inContents = false
    /// The contents entry chosen.
    private(set) var entry = 0

    /// Made once, by `shared`.
    private init() {}

    /// Opens on its first row.
    func open() {
        isOpen = true
        row = 0
        inContents = false
        debugLog("menu: opened")
    }

    /// Closes.
    func close() {
        isOpen = false
        inContents = false
    }

    /// A row's value as shown ("" = none).
    /// - Parameter row: the row.
    /// - Returns: the value.
    func value(_ row: Row) -> String {
        let settings = ReaderSettings.shared
        switch row {
        case .contents:
            let count = BookModel.shared.contents.count
            return count == 0 ? "none in this book" : "\(count) entries"
        case .speed:
            return String(format: "%.1fx", settings.speed)
        case .textSize:
            return String(Int(settings.textSize))
        case .highlight:
            return settings.highlight.name
        default:
            return ""
        }
    }

    /// A press while the menu is open.
    /// - Parameter type: the button.
    func press(_ type: UIPress.PressType) {
        if inContents {
            pressInContents(type)
            return
        }
        let rows = Row.allCases.count
        guard let current = Row(rawValue: row) else { return }
        switch type {
        case .upArrow:
            row = max(row - 1, 0)
        case .downArrow:
            row = min(row + 1, rows - 1)
        case .leftArrow, .rightArrow:
            step(current, type == .rightArrow ? 1 : -1)
        case .select:
            choose(current)
        case .menu:
            close()
        case .playPause:
            close()
            BookModel.shared.togglePlay()
        default:
            break
        }
    }

    /// A press while the contents are shown.
    /// - Parameter type: the button.
    private func pressInContents(_ type: UIPress.PressType) {
        let book = BookModel.shared
        switch type {
        case .upArrow:
            entry = max(entry - 1, 0)
        case .downArrow:
            entry = min(entry + 1, max(book.contents.count - 1, 0))
        case .select:
            if entry < book.contents.count {
                let item = book.contents[entry]
                close()
                book.go(to: item)
            }
        case .menu, .leftArrow:
            inContents = false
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
        case .speed:
            settings.stepSpeed(step)
            BookModel.shared.speedChanged()
        case .textSize:
            settings.stepSize(step)
            debugLog("menu: text size \(Int(settings.textSize))")
        case .highlight:
            settings.stepHighlight(step)
            BookModel.shared.highlightChanged()
            debugLog("menu: highlight " + settings.highlight.name)
        default:
            break
        }
    }

    /// Select on a row.
    /// - Parameter row: the row.
    private func choose(_ row: Row) {
        let book = BookModel.shared
        switch row {
        case .resume:
            close()
        case .contents:
            guard !book.contents.isEmpty else { return }
            inContents = true
            // the entry of the chapter shown (the last one starting in it)
            entry = book.contents.lastIndex(where: { $0.chapter <= book.chapter }) ?? 0
        case .library:
            close()
            book.close()
        default:
            step(row, 1)
        }
    }
}

/// The menu over the page: its rows (the chosen one framed in amber, values
/// at the right with < >), or the contents list.
struct PageMenuView: View {
    /// The menu.
    private let menu = PageMenu.shared
    /// The book (its contents).
    private let book = BookModel.shared

    /// The panel on the right of a dimmed page.
    var body: some View {
        ZStack(alignment: .trailing) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text(menu.inContents ? "Contents" : book.title)
                    .font(.title3)
                    .bold()
                    .lineLimit(2)
                    .padding(.bottom, 10)
                if menu.inContents {
                    contentsList
                } else {
                    ForEach(PageMenu.Row.allCases, id: \.rawValue) { row in
                        rowView(row)
                    }
                }
                Spacer()
                Text(menu.inContents ? "Select goes there - Back returns" :
                    "Up / Down choose - Left / Right change - Select - Back closes")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(50)
            .frame(width: 900)
            .frame(maxHeight: .infinity)
            .background(.regularMaterial)
        }
    }

    /// One row: its name, its value.
    /// - Parameter row: the row.
    /// - Returns: the row's view.
    private func rowView(_ row: PageMenu.Row) -> some View {
        let chosen = menu.row == row.rawValue
        let value = menu.value(row)
        return HStack {
            Text(row.name)
            Spacer()
            if !value.isEmpty {
                Text(row.stepped && chosen ? "<  " + value + "  >" : value)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.headline)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 12).stroke(chosen ? BlockText.amber : Color.clear,
                                                               lineWidth: 4))
    }

    /// The contents, the chosen entry framed and kept in view.
    private var contentsList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(book.contents) { item in
                        Text(item.title)
                            .font(.callout)
                            .lineLimit(1)
                            .padding(.leading, CGFloat(item.level) * 30 + 16)
                            .padding(.vertical, 10)
                            .padding(.trailing, 16)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 10)
                                .stroke(menu.entry == item.id ? BlockText.amber : Color.clear, lineWidth: 4))
                            .foregroundStyle(item.chapter == book.chapter ? BlockText.amber : Color.primary)
                            .id(item.id)
                    }
                }
            }
            .onAppear {
                proxy.scrollTo(menu.entry, anchor: .center)
            }
            .onChange(of: menu.entry) { _, now in
                proxy.scrollTo(now, anchor: .center)
            }
        }
    }
}
