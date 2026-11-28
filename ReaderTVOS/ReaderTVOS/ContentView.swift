// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The window's content: the open book's page, else the library with the
/// link panel over it when it is open.
struct ContentView: View {
    /// The link (is its panel open?).
    private let link = LinkModel.shared
    /// The open book (is there one?).
    private let book = BookModel.shared

    /// The page, or the library and the panel over it.
    var body: some View {
        if book.isOpen {
            BookView()
        } else {
            ZStack {
                LibraryView()
                    .disabled(link.panelOpen)
                if link.panelOpen {
                    LinkPanelView()
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
