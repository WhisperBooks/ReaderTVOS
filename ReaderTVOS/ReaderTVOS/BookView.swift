// ReaderTVOS - epubunum's reader for the Apple TV.

import SwiftUI
import UIKit

/// The open book's page, plain for now: the chapter's text, block by block
/// (headings large, notes shaded). The remote (RemoteInput): up / down move
/// a block at a time, held they keep moving; left / right the sentence
/// before / after (chapters from the menu's Contents); Back the library;
/// Play / Pause reads aloud (the text being read lit, the page following
/// it); Select the page's menu.
struct BookView: View {
    /// The open book.
    private let book = BookModel.shared
    /// The page's menu.
    private let menu = PageMenu.shared
    /// The text size and the highlight.
    private let settings = ReaderSettings.shared
    /// The TV's appearance: the page's colours follow it.
    @Environment(\.colorScheme) private var scheme
    /// Where the page is scrolled to.
    @State private var position = ScrollPosition(edge: .top)
    /// Where the blocks lie (not observed: measuring redraws nothing).
    @State private var geometry = PageGeometry()

    /// The chapter's column's coordinate space (the blocks' frames).
    nonisolated static let space = "page"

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
        .background(PageColors.of(scheme).page)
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

    /// The chapter's blocks, the line being read in the middle of the screen
    /// where it can be (not at a chapter's start or end): the word lit, else
    /// the cursor's block's first line (owner 19:10: "the line the highlight
    /// is on in the middle of the screen vertically when possible").
    private var page: some View {
        var colors = PageColors.of(scheme)
        // Highlight word Off: the phrase / sentence all in the word's colour
        if !settings.highlightWord {
            colors.unit = colors.word
        }
        let chapter = book.chapter
        // only the blocks the word and its phrase / sentence are in are
        // given them: the others' inputs stay the same and are not drawn
        // again (zip 39: A Christmas Carol is one chapter of 659 paragraphs
        // - every word redrew them all, "very jerky sync")
        let litBlocks = book.blocksLit()
        return ScrollView {
            VStack(alignment: .leading, spacing: 30) {
                ForEach(book.blocks) { block in
                    let on = litBlocks.contains(block.id)
                    BlockText(block: block, lit: on ? book.currentId : "", around: on ? book.litIds : [],
                              size: settings.textSize, colors: colors)
                        .equatable()
                        .onGeometryChange(for: CGRect.self) { proxy in
                            proxy.frame(in: .named(BookView.space))
                        } action: { frame in
                            placed(block.id, frame, chapter)
                        }
                }
            }
            // a new chapter = new views: their frames are reported afresh
            // (block ids are 0, 1, 2 ... in every chapter - a block whose
            // frame was the same as the chapter before's never reported it,
            // so the page waited for the sound: owner 22:39)
            .id(chapter)
            .padding(.horizontal, 180)
            .padding(.vertical, 60)
            .frame(maxWidth: .infinity, alignment: .leading)
            .coordinateSpace(.named(BookView.space))
        }
        .scrollPosition($position)
        .onScrollGeometryChange(for: ScrollSizes.self) { scroll in
            ScrollSizes(viewport: scroll.containerSize.height, content: scroll.contentSize.height,
                        top: scroll.contentInsets.top, bottom: scroll.contentInsets.bottom)
        } action: { _, now in
            geometry.viewport = now.viewport
            geometry.content = now.content
            debugLog(String(format: "page: the screen %.0f pt high, the chapter %.0f (insets %.0f / %.0f)",
                            now.viewport, now.content, now.top, now.bottom))
            centre(animated: false)
        }
        .onChange(of: book.currentId) { _, _ in
            centre(animated: !book.playing)
        }
        .onChange(of: book.cursor) { _, _ in
            centre(animated: !book.playing)
        }
        .onChange(of: book.chapter) { _, now in
            // the new chapter starts at its top at once (the scroll view kept
            // the chapter before's place - its end - until the sound lit a
            // word: owner 22:39), then is centred on its word when there is
            // one
            position = ScrollPosition(edge: .top)
            geometry.lastY = 0
            geometry.pending = true
            debugLog("page: chapter \(now + 1) shown from its top")
            centre(animated: false)
        }
        .onChange(of: settings.textSize) { _, _ in
            geometry.pending = true
        }
        .onAppear {
            // the page is made with the place already set: onChange does not
            // see it (the book opened at the chapter's start - owner 19:10)
            geometry.pending = true
            centre(animated: false)
        }
        .background(colors.page)
    }

    /// A block's frame on the page came or changed: kept; the page centred
    /// when it was waiting for it, or when it is the block being read.
    /// - Parameters:
    ///   - id: the block.
    ///   - frame: where it lies in the chapter's column.
    ///   - chapter: the chapter it is a block of.
    private func placed(_ id: Int, _ frame: CGRect, _ chapter: Int) {
        if geometry.chapter != chapter {
            geometry.chapter = chapter
            geometry.frames = [:]
            geometry.lastY = -1
            geometry.pending = true
        }
        geometry.frames[id] = frame
        if geometry.pending || id == book.cursor {
            centre(animated: false)
        }
    }

    /// Scrolls the line being read to the middle of the screen (the top or
    /// the end of the chapter where it cannot be): smoothly when moved by
    /// hand, at once while playing (owner 19:12: scrolling smoothly "should
    /// only happen when not playing"). Waits (pending) until the block's
    /// frame and the screen's height are known.
    /// - Parameter animated: smoothly.
    private func centre(animated: Bool) {
        guard !book.blocks.isEmpty else { return }
        let index = min(max(book.cursor, 0), book.blocks.count - 1)
        let block = book.blocks[index]
        guard geometry.viewport > 0, geometry.chapter == book.chapter, let frame = geometry.frames[block.id] else {
            geometry.pending = true
            return
        }
        let style = BlockStyle.of(block.kind, size: settings.textSize)
        // the lit word's place in the block's text (UTF-16, as TextKit's)
        var offset = 0
        var found = false
        if !book.currentId.isEmpty {
            for segment in block.segments {
                if segment.isIn(book.currentId) {
                    found = true
                    break
                }
                offset += segment.text.utf16.count
            }
        }
        let middle = geometry.measure.lineMiddle(of: block, chapter: book.chapter, style: style,
                                                 width: frame.width - 2 * style.side, at: found ? offset : 0)
        let line = frame.minY + style.top + middle
        let highest = max(0, geometry.content - geometry.viewport)
        let y = min(max(line - geometry.viewport / 2, 0), highest)
        geometry.pending = false
        guard abs(y - geometry.lastY) >= 1 else { return }
        geometry.lastY = y
        if animated {
            withAnimation(.easeInOut(duration: 0.25)) {
                position.scrollTo(y: y)
            }
        } else {
            position.scrollTo(y: y)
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
            book.sentence(-1)
        case .rightArrow:
            book.sentence(1)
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

/// The page's colours, as the other readers' (Epubunum's uMain.ApplyTheme
/// and TEpubView's defaults): warm paper by day; in dark mode a dark page,
/// the word on a dark amber and the phrase / sentence on a dark blue (owner
/// 19:04: "We don't have blue background and brown word like other apps").
struct PageColors: Equatable {
    /// The page.
    var page: Color
    /// The text.
    var text: Color
    /// The word being read.
    var word: Color
    /// The phrase / sentence around it.
    var unit: Color
    /// A note's shade.
    var note: Color

    /// Light: warm paper ($FFFBF7EF), $FF222222, $FFFFE08A, $FFDCE8F7,
    /// $FFEDE6D6.
    static let light = PageColors(page: hex(0xFBF7EF), text: hex(0x222222), word: hex(0xFFE08A),
                                  unit: hex(0xDCE8F7), note: hex(0xEDE6D6))
    /// Dark: DARK_PAGE, DARK_TEXT, DARK_HIGHLIGHT, DARK_UNIT_HIGHLIGHT,
    /// DARK_NOTE.
    static let dark = PageColors(page: hex(0x1E1E1E), text: hex(0xD8D8D8), word: hex(0x6B5310),
                                 unit: hex(0x2A3850), note: hex(0x2C2C34))

    /// The colours for the TV's appearance.
    /// - Parameter scheme: light or dark.
    /// - Returns: the colours.
    static func of(_ scheme: ColorScheme) -> PageColors {
        scheme == .dark ? dark : light
    }

    /// A colour from 0xRRGGBB.
    /// - Parameter value: the colour.
    /// - Returns: it.
    private static func hex(_ value: Int) -> Color {
        Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255,
              blue: Double(value & 0xFF) / 255)
    }
}

/// One block of the page, the text being read lit. Equatable: the page
/// gives a block the lit word and unit only when they are in it, so the
/// others compare equal and are not drawn again (zip 39).
struct BlockText: View, Equatable {
    /// The block.
    let block: TextBlock
    /// The id of the word being read ("" = none).
    let lit: String
    /// The ids of the phrase or sentence around it, lit pale (empty = the
    /// word alone).
    let around: Set<String>
    /// A paragraph's text size, points (the menu's Text size).
    let size: Double
    /// The page's colours.
    let colors: PageColors

    /// The highlight's colour: the other readers' amber.
    static let amber = Color(red: 1.0, green: 0.745, blue: 0.157)

    /// The same block drawn the same way (a chapter's blocks never change:
    /// a new chapter is new views - BookView's .id(chapter)).
    /// - Parameters:
    ///   - a: one.
    ///   - b: the other.
    /// - Returns: they draw alike.
    static func == (a: BlockText, b: BlockText) -> Bool {
        a.block.id == b.block.id && a.block.segments.count == b.block.segments.count && a.lit == b.lit &&
            a.around == b.around && a.size == b.size && a.colors == b.colors
    }

    /// A heading large and bold, a paragraph at the reading size, a note
    /// smaller on a shade of its own (BlockStyle: the page's centring
    /// measures the text with the same).
    var body: some View {
        let style = BlockStyle.of(block.kind, size: size)
        switch block.kind {
        case .heading:
            Text(text)
                .font(.system(size: style.size))
                .bold()
                .padding(.top, style.top)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .paragraph:
            Text(text)
                .font(.system(size: style.size))
                .lineSpacing(style.lineSpacing)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        case .note:
            Text(text)
                .font(.system(size: style.size))
                .lineSpacing(style.lineSpacing)
                .padding(style.side)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 12).fill(colors.note))
        }
    }

    /// The block's text in the page's colours: the word being read on the
    /// word's colour, the phrase or sentence around it on the unit's (the
    /// other readers' highlight).
    private var text: AttributedString {
        let segments = block.segments
        // in the lit phrase / sentence: a piece of it, or anything between
        // its first and last piece in this block - the spaces and commas
        // between its words, whatever ids they carry (zip 39: Gutenberg's
        // chapter <div id=...> gave every space an id, so the spaces were
        // left unlit - "a black space between words")
        var member = segments.map { $0.isIn(lit) || $0.ids.contains(where: { around.contains($0) }) }
        if !around.isEmpty, let first = member.firstIndex(of: true), let last = member.lastIndex(of: true) {
            for index in first...last {
                member[index] = true
            }
        }
        var result = AttributedString()
        for (index, segment) in segments.enumerated() {
            var piece = AttributedString(segment.text)
            piece.foregroundColor = colors.text
            if segment.isIn(lit) {
                piece.backgroundColor = colors.word
            } else if !around.isEmpty, member[index] {
                piece.backgroundColor = colors.unit
            }
            result.append(piece)
        }
        return result
    }
}

/// How a block's text is set: its size, weight, line spacing and where the
/// text starts inside the block. BlockText draws with it and LineMeasure
/// measures with it - one place, so the two lay the text out alike.
struct BlockStyle {
    /// The font's size, points.
    var size: Double
    /// Bold (headings).
    var bold: Bool
    /// The space between lines, points.
    var lineSpacing: Double
    /// From the block's top to the text's.
    var top: CGFloat
    /// From each side of the block to the text.
    var side: CGFloat

    /// A block's style.
    /// - Parameters:
    ///   - kind: heading, paragraph or note.
    ///   - size: a paragraph's text size (the menu's Text size).
    /// - Returns: the style.
    static func of(_ kind: TextBlock.Kind, size: Double) -> BlockStyle {
        switch kind {
        case .heading(let level):
            return BlockStyle(size: size * (level <= 1 ? 1.6 : (level == 2 ? 1.35 : 1.15)), bold: true,
                              lineSpacing: 0, top: 20, side: 0)
        case .paragraph:
            return BlockStyle(size: size, bold: false, lineSpacing: size * 0.26, top: 0, side: 0)
        case .note:
            return BlockStyle(size: size * 0.85, bold: false, lineSpacing: size * 0.2, top: 24, side: 24)
        }
    }
}

/// The scroll view's sizes the centring needs.
nonisolated struct ScrollSizes: Equatable {
    /// The screen's part the page shows, high.
    var viewport: CGFloat
    /// The chapter's column, high.
    var content: CGFloat
    /// The insets at the top and the bottom (logged, to see).
    var top: CGFloat
    /// The bottom inset.
    var bottom: CGFloat
}

/// Where the page's blocks lie, for the centring. A plain class held in
/// @State: changing it redraws nothing.
final class PageGeometry {
    /// The chapter the frames are of (-1 = none yet).
    var chapter = -1
    /// Each block's frame in the chapter's column, by its id.
    var frames: [Int: CGRect] = [:]
    /// The screen's part the page shows, high.
    var viewport: CGFloat = 0
    /// The chapter's column, high.
    var content: CGFloat = 0
    /// To centre as soon as what it needs is known.
    var pending = true
    /// Where it was scrolled to last (-1 = not yet in this chapter).
    var lastY: CGFloat = -1
    /// The block's text laid out, for the line's place.
    let measure = LineMeasure()
}

/// A block's text laid out by TextKit as the page lays it out (BlockStyle,
/// the column's width), for where a line lies inside the block. The last
/// block laid out is kept: the next word is mostly in the same one.
final class LineMeasure {
    /// What is laid out now (chapter, block, size, width).
    private var key = ""
    /// The text.
    private let storage = NSTextStorage()
    /// Its layout.
    private let layout = NSLayoutManager()
    /// The column.
    private let container = NSTextContainer(size: .zero)

    /// The layout's pieces joined.
    init() {
        container.lineFragmentPadding = 0
        layout.addTextContainer(container)
        storage.addLayoutManager(layout)
    }

    /// The middle of the line a character is on, from the text's top.
    /// - Parameters:
    ///   - block: the block.
    ///   - chapter: its chapter.
    ///   - style: how it is set.
    ///   - width: the text's width.
    ///   - offset: the character (UTF-16).
    /// - Returns: points down from the text's top (0 for an empty block).
    func lineMiddle(of block: TextBlock, chapter: Int, style: BlockStyle, width: CGFloat, at offset: Int) -> CGFloat {
        let now = "\(chapter):\(block.id):\(style.size):\(width)"
        if now != key {
            key = now
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = style.lineSpacing
            let font = style.bold ? UIFont.boldSystemFont(ofSize: style.size) : UIFont.systemFont(ofSize: style.size)
            storage.setAttributedString(NSAttributedString(string: block.text,
                                                           attributes: [.font: font, .paragraphStyle: paragraph]))
            container.size = CGSize(width: max(width, 1), height: .greatestFiniteMagnitude)
        }
        let length = storage.length
        guard length > 0 else { return 0 }
        let glyph = layout.glyphIndexForCharacter(at: min(max(offset, 0), length - 1))
        let line = layout.lineFragmentUsedRect(forGlyphAt: glyph, effectiveRange: nil)
        return line.midY
    }
}
