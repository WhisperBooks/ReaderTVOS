// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// Select Library (owner 2026-11-29 11:50 - it replaces "Get books from
/// BookManager"): a row a library - BookManager, then the directory's
/// (Public) - the one shown marked, the chosen row's description under
/// them. BookManager chosen: its books shown, and the link panel opened
/// to pair when no paired BookManager is on the network; a web library
/// chosen: its books shown, its list asked for. The choice is kept
/// (ReaderSettings.library). Driven by its own RemoteInput as the
/// library's menu: Up / Down choose, Select chooses, Back or Play / Pause
/// closes. Main thread only.
@Observable
final class LibraryChooser {
    /// The app's one chooser.
    static let shared = LibraryChooser()

    /// It is open.
    private(set) var isOpen = false
    /// The row chosen.
    private(set) var row = 0
    /// When it was closed (a press just after it is not a choice in the
    /// library).
    private(set) var closedAt = Date.distantPast

    /// Made once, by `shared`.
    private init() {}

    /// Its rows: every library.
    var libraries: [LibraryInfo] { Libraries.all }

    /// Opens it at the library shown.
    func open() {
        let shown = ReaderSettings.shared.shownLibrary
        row = libraries.firstIndex { $0.id == shown } ?? 0
        isOpen = true
        debugLog("library: Select Library - " + Libraries.name(shown) + " shown")
    }

    /// Closes.
    func close() {
        guard isOpen else { return }
        isOpen = false
        closedAt = Date()
    }

    /// A row's value: "Shown" for the library shown.
    /// - Parameter info: the library.
    /// - Returns: its value.
    func value(_ info: LibraryInfo) -> String {
        info.id == ReaderSettings.shared.shownLibrary ? "Shown" : ""
    }

    /// The chosen row's description.
    var about: String {
        row < libraries.count ? libraries[row].about : ""
    }

    /// A press while it is open.
    /// - Parameter type: the button.
    func press(_ type: UIPress.PressType) {
        let list = libraries
        guard row < list.count else {
            close()
            return
        }
        switch type {
        case .upArrow:
            row = max(row - 1, 0)
        case .downArrow:
            row = min(row + 1, list.count - 1)
        case .select:
            choose(list[row])
        case .menu, .playPause:
            close()
        default:
            break
        }
    }

    /// A library chosen: shown from now on.
    /// - Parameter info: the library.
    private func choose(_ info: LibraryInfo) {
        close()
        ReaderSettings.shared.library = info.id
        debugLog("library: " + info.name + " chosen")
        if info.id == Libraries.bookManagerId {
            let link = LinkModel.shared
            if link.managers.contains(where: { link.isPaired($0) }) {
                debugLog("library: a paired BookManager is on the network - its books shown")
            } else {
                // pairing, or waiting for BookManager to come (as Get books
                // from BookManager did)
                link.openPanel()
            }
        } else {
            StreamLibrary.shared.look(info.id)
        }
    }
}

/// Select Library over the library: the rows in the menu panel, the chosen
/// library's description under them, the remote's presses taken by its own
/// RemoteInput.
struct LibraryChooserView: View {
    /// The chooser.
    private let chooser = LibraryChooser.shared

    /// The panel.
    var body: some View {
        MenuPanel(title: "Select Library", foot: "Up / Down choose - Select - Back closes") {
            ForEach(Array(chooser.libraries.enumerated()), id: \.offset) { index, info in
                MenuRow(name: info.name, value: chooser.value(info), chosen: chooser.row == index, stepped: false)
            }
            Text(chooser.about)
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(.top, 20)
                .padding(.horizontal, 24)
        }
        .background(RemoteInput { type in
            chooser.press(type)
        })
    }
}
