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
- `ReaderTVOS/ReaderTVOS-Info.plist` - the Info.plist keys Xcode's
  settings cannot hold (Bonjour, the local network), merged into the
  generated one.
- `ReaderTVOS/ReaderTVOS/LaunchScreen.storyboard` - what tvOS shows while
  the app starts (the navy and the logo).
- `tools/make_tvos_icons.py` - makes the icon's layers, the Top Shelf
  images and the launch logo (Pillow): `python3 tools/make_tvos_icons.py` from the repository
  root.
- `CLAUDE.md` - the working rules, the plan, where it stands.

## Finding BookManager

The app looks for BookManager by Bonjour as it starts (tvOS may ask
whether it may use the local network: Allow), then asks each one found
for `/info` every 2 s. The library shows which BookManager is on the
network.

## Pairing with BookManager

Get books from BookManager opens the link panel. BookManager (on the
same network) lists this Apple TV on its Reader tab and asks to pair: a
6-digit code shows on the TV, typed into BookManager. The pairing is
kept, and the panel closes by itself. Refuse turns the code down; Cancel
or Back closes the panel.

## The library

A paired BookManager's books are listed as it gives them (its fetch
folder), asked for every 20 s while it is on the network. They are kept
between runs: while BookManager is away they show faint, "Unavailable".

## Covers

Each book's package is read once from BookManager (a few blocks: the
ZIP's directory, the package document, the cover picture): its title,
author and cover show in the library. The covers are kept in Caches (made
again if tvOS empties it), the titles between runs. A copy-protected book
shows "Cannot be read here".

## Reading and listening

Choosing a cover opens the book at the chapter it was left at. Up and
down move through the chapter (held, they keep moving), left and right go
to the chapter before or after, Back goes to the library.

Play / Pause reads the book aloud from the paragraph at the top of the
page: the voice is the book's own audio (its media overlays), played
from BookManager; the words being read are lit in amber and the page
follows them, chapter after chapter. Moving up or down while it plays
reads from there.

A book reopens at the word it was left at, lit; Play goes on from it.

Select opens the page's menu: Back to the book, Contents (the book's
chapters by name - Select goes there), Speed (0.5x - 1.5x, the voice's
pitch kept), Text size, Highlight (the Word, or the Phrase / Sentence it
is in lit pale with the word over it), Library. Up / Down choose, Left /
Right change a value, Back closes. The settings are kept between runs.

## Debug log

`Library/Caches/EpubUnum/EpubReader-debug.log` in the app's container
(the run before as `.old`), and Xcode's console while it runs from Xcode.
