// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The window's content: the library (the page and the menus come later).
struct ContentView: View {
    /// The library.
    var body: some View {
        LibraryView()
    }
}

#Preview {
    ContentView()
}
