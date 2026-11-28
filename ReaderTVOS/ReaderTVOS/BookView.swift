// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// The open book's page, plain for now: the chapter's text, block by block
/// (headings large, notes shaded). The remote (RemoteInput): up / down move
/// a block at a time, held they keep moving; left / right the chapter
/// before / after; Back the library; Play / Pause reads aloud (the text
/// being read lit, the page following it); Select the page's menu.
struct BookView: View {
    /// The open book.
    private let book = BookModel.shared
    /// The page's menu.
    private let menu = PageMenu.shared
    /// The text size and the highlight.
    private let settings = ReaderSettings.shared

    /// The page, or what it is waiting for, and its foot.
    var body: some View {
        VStack(spacing: 0) {
            if !book.problem.isEmpty {
                Spacer()
                Text(book.title)
                    .font(.title2)
                    .bold()
                Text("This book cannot be read here: " + book.problem)
                    .multilineTextAlignment(.center)
                    .padding(40)
                Spacer()
            } else if book.blocks.isEmpty {
                Spacer()
                ProgressView()
                    .scaleEffect(1.5)
                    .padding(.bottom, 30)
                Text(book.busy.isEmpty ? "Opening..." : book.busy)
                    .font(.title3)
                Spacer()
            } else {
                page
            }
            foot
        }
        .overlay {
            if menu.isOpen {
                PageMenuView()
            }
        }
        // the remote's presses through UIKit: a held Up / Down repeats
        // (SwiftUI's onMoveCommand gave one step a press - owner 18:34)
        .background(RemoteInput { type in
            press(type)
        })
        .onDisappear {
            menu.close()
        }
    }

    /// The chapter's blocks, scrolled to the cursor.
    private var page: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 30) {
                    ForEach(book.blocks) { block in
                        BlockText(block: block, lit: book.currentId, around: book.litIds,
                                  size: settings.textSize)
                            .id(block.id)
                    }
                }
                .padding(.horizontal, 180)
                .padding(.vertical, 60)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .onChange(of: book.cursor) { _, now in
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(now, anchor: .top)
                }
            }
            .onChange(of: book.chapter) { _, _ in
                proxy.scrollTo(0, anchor: .top)
            }
        }
    }

    /// The foot: the title and where the page is in the book.
    private var foot: some View {
        HStack {
            Text(book.title)
                .lineLimit(1)
            Spacer()
            if book.playing {
                Text("Playing")
                    .foregroundStyle(Color.orange)
            } else if !book.clips.isEmpty {
                Text("Play / Pause reads aloud")
            }
            if !book.chapters.isEmpty {
                Text("Chapter \(book.chapter + 1) of \(book.chapters.count)")
                    .padding(.leading, 40)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 80)
        .padding(.bottom, 30)
    }

    /// A press of the remote (a held Up / Down comes again and again).
    /// - Parameter type: the button.
    private func press(_ type: UIPress.PressType) {
        if menu.isOpen {
            menu.press(type)
            return
        }
        switch type {
        case .upArrow:
            book.move(-1)
        case .downArrow:
            book.move(1)
        case .leftArrow:
            book.go(-1)
        case .rightArrow:
            book.go(1)
        case .menu:
            book.close()
        case .playPause:
            book.togglePlay()
        case .select:
            menu.open()
        default:
            break
        }
    }
}

/// One block of the page, the text being read lit.
struct BlockText: View {
    /// The block.
    let block: TextBlock
    /// The id of the word being read ("" = none).
    let lit: String
    /// The ids of the phrase or sentence around it, lit pale (empty = the
    /// word alone).
    let around: Set<String>
    /// A paragraph's text size, points (the menu's Text size).
    let size: Double

    /// The highlight's colour: the other readers' amber.
    static let amber = Color(red: 1.0, green: 0.745, blue: 0.157)

    /// A heading large and bold, a paragraph at the reading size, a note
    /// smaller on a shade of its own.
    var body: some View {
        switch block.kind {
        case .heading(let level):
            Text(text)
                .font(.system(size: size * (level <= 1 ? 1.6 : (level == 2 ? 1.35 : 1.15))))
                .bold()
                .padding(.top, 20)
        case .paragraph:
            Text(text)
                .font(.system(size: size))
                .lineSpacing(size * 0.26)
                .fixedSize(horizontal: false, vertical: true)
        case .note:
            Text(text)
                .font(.system(size: size * 0.85))
                .lineSpacing(size * 0.2)
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.15)))
        }
    }

    /// The block's text: the word being read on amber with dark letters
    /// (the other readers' highlight), the phrase or sentence around it on
    /// a pale amber.
    private var text: AttributedString {
        var result = AttributedString()
        for segment in block.segments {
            var piece = AttributedString(segment.text)
            if segment.isIn(lit) {
                piece.backgroundColor = BlockText.amber
                piece.foregroundColor = .black
            } else if !around.isEmpty, segment.ids.contains(where: { around.contains($0) }) {
                piece.backgroundColor = BlockText.amber.opacity(0.3)
            }
            result.append(piece)
        }
        return result
    }
}
