// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The library. Empty for now: its title, what to do, and the one thing to
/// press - Get books from BookManager (the link comes in the next step).
struct LibraryView: View {
    /// The title, the empty library's text and its button.
    var body: some View {
        VStack(alignment: .leading, spacing: 40) {
            HStack(alignment: .firstTextBaseline) {
                Text("Library - no books yet")
                    .font(.title2)
                    .bold()
                Spacer()
                Text("epubunum " + Version.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(spacing: 30) {
                Text("No books yet")
                    .font(.title)
                Text("Books come from BookManager on your computer, on the same network.")
                    .foregroundStyle(.secondary)
                Button("Get books from BookManager") {
                    debugLog("library: Get books from BookManager chosen - the link is the next step")
                }
            }
            .frame(maxWidth: .infinity)
            Spacer()
        }
        .padding(80)
        .onAppear {
            debugLog("library: shown - no books yet")
        }
        .onPlayPauseCommand {
            debugLog("remote: Play / Pause - nothing to play in the library")
        }
    }
}

#Preview {
    LibraryView()
}
