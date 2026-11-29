# ReaderTVOS

epubunum's reader for the Apple TV: read-along books (EPUB 3 with media
overlays) streamed from BookManager on your computer, or from a library
on the web (Public: free LibriVox read-along books), read aloud with
each word lit as it is spoken.

The other readers (Windows, macOS, Linux, Steam Deck, Android, iPhone
and iPad) are one Delphi program in
[WhisperBooks/Epubunum](https://github.com/WhisperBooks/Epubunum). This
one is Swift, because Delphi does not build for tvOS. It does the same
things, and talks to BookManager the same way: see Epubunum's
`notes/Link-protocol.md`.

## The project

`ReaderTVOS/ReaderTVOS.xcodeproj` (Xcode 27): the app's target and
scheme ReaderTVOS (bundle `com.epubunum.reader`, the same as the iPhone /
iPad app, so one purchase covers both; "epubunum" on the Home screen)
and its Top Shelf extension TopShelf (embedded in the app; the App Group
`group.com.epubunum.reader` shared by both). The oldest tvOS is 26: the
Apple TV 4K of 2017 stops there. Open it in Xcode, choose the scheme
**ReaderTVOS** (not TopShelf) and the Apple TV as the run destination,
Product > Run.

## Where things are

- `ReaderTVOS/ReaderTVOS/` - the app's Swift sources (folder-synchronised:
  a file added there is built).
- `ReaderTVOS/TopShelf/` - the Top Shelf extension (Continue reading).
- `ReaderTVOS/ReaderTVOS-Info.plist` - the app's own Info.plist keys
  (the name, the Top Shelf's address, Bonjour, the local network,
  background audio, the launch screen, the encryption answer), merged
  into the one Xcode generates (the target's Info.plist File setting).
- `ReaderTVOS/ReaderTVOS/LaunchScreen.storyboard` - what tvOS shows while
  the app starts (the navy and the logo).
- `public/library.json` - the Public library's list as uploaded to its
  bucket (`https://public.libunum.com/library.json`).
- `tools/make_tvos_icons.py` - makes the icon's layers, the Top Shelf
  images and the launch logo (Pillow): `python3 tools/make_tvos_icons.py` from the repository
  root.
- `CLAUDE.md` - the working rules, the plan, where it stands;
  `archive/CLAUDE.001` - its history (zips 01 - 25).

## Finding BookManager

The app looks for BookManager by Bonjour as it starts (tvOS may ask
whether it may use the local network: Allow), then asks each one found
for `/info` every 2 s. The library shows which BookManager is on the
network.

## Select Library

Select Library (the button at the top of the library, and in both of
the library's menus) lists the libraries: **BookManager** (your own
books, from BookManager on your computer) and **Public** (free
read-along books on the web), the one shown marked, the chosen one's
description under them. The choice is kept. Until one is chosen the
library shows BookManager's books when this Apple TV is paired with a
BookManager, else Public's. BookManager chosen with no paired
BookManager on the network opens the link panel (below).

## Pairing with BookManager

Select Library > BookManager opens the link panel when no paired
BookManager is on the network. BookManager (on the
same network) lists this Apple TV on its Reader tab and asks to pair: a
6-digit code shows on the TV, typed into BookManager. The pairing is
kept, and the panel closes by itself. Refuse turns the code down; Cancel
or Back closes the panel.

## The library

A paired BookManager's books are listed as it gives them (its fetch
folder), asked for every 20 s while it is on the network. They are kept
between runs: while BookManager is away they show faint, "Unavailable".

A web library's books (Public) come from its list, `library.json`
(`{"books":[{"path","size"}]}` - each path a name beside the list or an
https address of its own; a book with no size is asked it once), asked
for only while that library is shown - again every minute until it
comes. Its books are read by HTTP byte ranges straight from the web
(Cloudflare R2): no account, no pairing. They are kept between runs,
faint until the list has come.

**The library's menu:** hold Select on a cover for that book's menu (its
title at the top; Open book when it can be read now, Select Library).
The Menu button at the top opens the library's own menu: Library order
(Recent - opened here last first -, Title, Author), Text size, Speed,
Play in the background, Book storage (the free space), About (the
version), Select Library. Up / Down choose, Left / Right change a value,
Select chooses, Back closes.

## Covers

Each book's package is read once from BookManager or its web library (a
few blocks: the ZIP's directory, the package document, the cover
picture): its title,
author and cover show in the library. The covers are kept in Caches (made
again if tvOS empties it), the titles between runs. A copy-protected book
shows "Cannot be read here".

## Reading and listening

Choosing a cover opens the book at the chapter it was left at. Up and
down move through the chapter (held, they keep moving), left and right
go to the sentence before or after (into the chapter before or after at
its ends; the chapters themselves are in the menu's Contents), Back goes
to the library. Left goes to the start of the sentence being read, and
again (or within 1.5 s of its start while playing) to the one before.

Play / Pause reads the book aloud from the paragraph being read: the
voice is the book's own audio (its media overlays), played from
BookManager (its /slice) or, for a web library's book, by ranges of the
book on the web (an AVAssetResourceLoader - RangeAudio); the words being
read are lit and the line they are on is
kept in the middle of the screen (at a chapter's start or end, as near
as it can be), chapter after chapter. Moving up or down while it plays
reads from there. The page scrolls smoothly when moved by hand, at once
while it plays.

**The Top Shelf:** with epubunum's icon in the Home screen's top row,
the shelf above it shows "Continue reading" - the books opened last on
this Apple TV (ten at most), their covers as posters. Choosing one opens
the app at that book, and it plays from where it was left (once its
BookManager answers, or its web library's list comes).

**Now Playing:** while a book plays, Control Centre (hold the TV
button) shows its title, author, chapter, cover and place, and its
buttons play, pause and step a sentence back or on. Going to the Home
screen pauses the book, unless **Play in the background** is On (the
page's menu and the library's; Off at first). The screen saver stays
away while it plays on the page (a read-along is watched).

A book reopens at the word it was left at, lit, its line in the middle,
and plays from it at once; a book not read before opens at its first
chapter read aloud and plays from its start (as the other readers, zip
460 of Epubunum).

Select opens the page's menu: Play (Pause while it plays), Back to the
book, Contents (the book's chapters by name - Select goes there), Speed
(0.5x - 1.5x, the voice's pitch kept), Text size, Highlight (the Word,
or the Phrase / Sentence it is in lit in its own colour with the word
over it), Highlight type (All of the phrase / sentence, or Trailing:
only up to the word), Highlight word (On: the word in its own colour;
Off: the phrase / sentence all in the word's colour) - the last two
faded with Word -, Play in the background and Library. A new install
reads with Sentence, All and the word On. Up / Down choose, Left / Right change a
value, Back closes. The settings are kept between runs.

## Debug log

`Library/Caches/EpubUnum/EpubReader-debug.log` in the app's container
(the run before as `.old`), and Xcode's console while it runs from Xcode.
From the Apple TV to the Mac (the device's id from `xcrun devicectl list
devices`):

    xcrun devicectl device copy from --device <id> --domain-type appDataContainer --domain-identifier com.epubunum.reader --source Library/Caches/EpubUnum/EpubReader-debug.log --destination ~/Desktop/EpubReader-debug.log
