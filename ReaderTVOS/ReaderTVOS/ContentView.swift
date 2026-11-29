// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The window's content: the open book's page, else the library with the
/// link panel, Select Library or the library's menu over it when one is
/// open. The Top
/// Shelf's books are written from here and its addresses taken here.
struct ContentView: View {
    /// The link (is its panel open?).
    private let link = LinkModel.shared
    /// The open book (is there one?).
    private let book = BookModel.shared
    /// The library's menu (is it open?).
    private let menu = LibraryMenu.shared
    /// Select Library (is it open?).
    private let chooser = LibraryChooser.shared

    /// The libraries' books (a Top Shelf choice waits for its book).
    private let library = StreamLibrary.shared

    /// The page, or the library and the panel over it; the Top Shelf's
    /// list written when a book opens or closes, and its addresses taken.
    var body: some View {
        Group {
            if book.isOpen {
                BookView()
            } else {
                ZStack {
                    LibraryView()
                        .disabled(link.panelOpen || menu.isOpen || chooser.isOpen)
                    if link.panelOpen {
                        LinkPanelView()
                    } else if chooser.isOpen {
                        LibraryChooserView()
                    } else if menu.isOpen {
                        LibraryMenuView()
                    }
                }
            }
        }
        .onAppear {
            TopShelf.write()
        }
        .onChange(of: book.isOpen) { _, _ in
            TopShelf.write()
        }
        .onChange(of: library.allEntries) { _, _ in
            TopShelf.tryOpen()
        }
        .onOpenURL { url in
            TopShelf.handle(url)
        }
    }
}

#Preview {
    ContentView()
}
