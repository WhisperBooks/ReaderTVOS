// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// The link panel (Select Library > BookManager, when no paired BookManager
/// is on the network - it was Get books from BookManager): what it is
/// waiting for, the pairing code when BookManager asks, Refuse and Cancel.
/// Back closes it.
struct LinkPanelView: View {
    /// The link.
    private let link = LinkModel.shared

    /// The panel over a dimmed library.
    var body: some View {
        ZStack {
            Color.black.opacity(0.7)
                .ignoresSafeArea()
            VStack(spacing: 40) {
                Text("Get books from BookManager")
                    .font(.title2)
                    .bold()
                Text(link.panelStatus)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 1200)
                if !link.panelCode.isEmpty {
                    Text(LinkPanelView.spaced(link.panelCode))
                        .font(.system(size: 120, weight: .bold, design: .monospaced))
                }
                HStack(spacing: 40) {
                    if !link.panelCode.isEmpty {
                        Button("Refuse") {
                            link.refuse()
                        }
                    }
                    Button("Cancel") {
                        link.closePanel(why: "Cancel")
                    }
                }
            }
            .padding(80)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30))
        }
        .onExitCommand {
            link.closePanel(why: "Back")
        }
    }

    /// The code with a space in its middle ("123 456"), easier to read
    /// across a room.
    /// - Parameter code: six digits.
    /// - Returns: the code to show.
    private static func spaced(_ code: String) -> String {
        guard code.count == 6 else { return code }
        return String(code.prefix(3)) + " " + String(code.suffix(3))
    }
}
