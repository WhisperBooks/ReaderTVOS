# ReaderTVOS

epubunum's reader for the Apple TV: read-along books (EPUB 3 with media
overlays) streamed from BookManager on your computer, read aloud with
each word lit as it is spoken.

The other readers (Windows, macOS, Linux, Steam Deck, Android, iPhone
and iPad) are one Delphi program in
[WhisperBooks/Epubunum](https://github.com/WhisperBooks/Epubunum). This
one is Swift, because Delphi does not build for tvOS. It does the same
things, and talks to BookManager the same way: see Epubunum's
`notes/Link-protocol.md`.

## The project

`ReaderTVOS/ReaderTVOS.xcodeproj` (Xcode 27; target and scheme
ReaderTVOS; bundle `com.epubunum.reader`, the same as the iPhone / iPad
app, so one purchase covers both). The oldest tvOS is 26: the Apple TV
4K of 2017 stops there. Open it in Xcode, choose the Apple TV as the run
destination, Product > Run.

## Where things are

- `ReaderTVOS/ReaderTVOS/` - the app's Swift sources (folder-synchronised:
  a file added there is built).
- `CLAUDE.md` - the working rules, the plan, where it stands.

## Debug log

`Library/Caches/EpubUnum/EpubReader-debug.log` in the app's container
(the run before as `.old`), and Xcode's console while it runs from Xcode.
