// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI

/// One row of a menu panel (the page's and the library's): its name, its
/// value at the right (with < > while chosen when Left / Right change it),
/// the chosen row framed in amber, a faded row at 40 %.
struct MenuRow: View {
    /// The row's name.
    let name: String
    /// Its value ("" = none).
    let value: String
    /// It is the row chosen.
    let chosen: Bool
    /// Left / Right change its value.
    let stepped: Bool
    /// Nothing to change now (shown faded).
    var faded = false

    /// The row.
    var body: some View {
        HStack {
            Text(name)
            Spacer()
            if !value.isEmpty {
                Text(stepped && chosen && !faded ? "<  " + value + "  >" : value)
                    .foregroundStyle(.secondary)
            }
        }
        .font(.headline)
        .padding(.horizontal, 24)
        .padding(.vertical, 14)
        .background(RoundedRectangle(cornerRadius: 12).stroke(chosen ? BlockText.amber : Color.clear,
                                                               lineWidth: 4))
        .opacity(faded ? 0.4 : 1)
    }
}

/// A menu's panel on the right of the dimmed screen: its title, its
/// content (the rows), the keys at its foot.
struct MenuPanel<Content: View>: View {
    /// The title.
    let title: String
    /// The foot's line.
    let foot: String
    /// The rows.
    @ViewBuilder let content: () -> Content

    /// The dimmed screen and the panel.
    var body: some View {
        ZStack(alignment: .trailing) {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text(title)
                    .font(.title3)
                    .bold()
                    .lineLimit(2)
                    .padding(.bottom, 10)
                content()
                Spacer()
                Text(foot)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(50)
            .frame(width: 900)
            .frame(maxHeight: .infinity)
            .background(.regularMaterial)
        }
    }
}
