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

## Making the project (once, in Xcode)

1. Xcode > File > New > Project... > tvOS > App > Next.
2. Product Name: `EpubReader`. Team: yours. Organization Identifier:
   `com.epubunum`. Interface: SwiftUI. Language: Swift. Testing System:
   None. Storage: None. Next.
3. Save in `/Volumes/SN770/src/ReaderTVOS`, with "Create Git repository
   on my Mac" unticked (the repository is there already). Xcode makes
   `EpubReader/EpubReader.xcodeproj` and the source folder
   `EpubReader/EpubReader/`.
4. The target (EpubReader) > General > Identity > Bundle Identifier:
   `com.epubunum.reader`, the same as the iPhone / iPad app. With one
   App Store record, a single purchase covers both (Universal Purchase).
5. Build and run once on the Apple TV (Product > Run), then commit and
   push.

## Where things are

- `EpubReader/EpubReader/` - the app's Swift sources (folder-synchronised:
  a file added there is built).
- `CLAUDE.md` - the working rules, the plan, where it stands.

## Debug log

`Library/Caches/EpubUnum/EpubReader-debug.log` in the app's container
(the run before as `.old`), and Xcode's console while it runs from Xcode.
