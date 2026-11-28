# CLAUDE.md - working rules for ReaderTVOS

ReaderTVOS is epubunum's reader for the Apple TV, in Swift. Read
README.md first, then this file. Keep both up to date with every change.

It is the LAST READER TO BUILD. The others are one Delphi program,
EpubReader, in WhisperBooks/Epubunum (desktop, Steam Deck, Android phone
/ tablet / TV, iPhone / iPad). The owner, 2026-11-28 13:05: "Exactly the
same functionality, different platform". Epubunum's CLAUDE.md and
demos/EpubReader/README.md say what the reader does and why. That
repository is the reference for behaviour. Its Delphi rules do NOT apply
here. The owner's working rules do, and they are copied below.

## Standing rules - the owner's (from Epubunum's CLAUDE.md)

### Working with the owner
- NEVER commit or push, and never offer to. The owner applies the zips,
  builds, runs and pushes.
- NOTHING IS COMPILED HERE (no Swift or Xcode in the session). The owner
  builds in Xcode on the Mac mini (M4) and runs on the Apple TV, often
  within minutes. Small zips, one thing each. Say in the delivery what is
  not known until it runs.
- THE LOG FIRST: never guess a cause before the debug log (or Xcode's
  console) is read. The log's first lines say which build ran (version
  0.0.N). A stale build looks like a bug: ask which build ran.
- Answer simple questions directly and briefly first. A message that
  arrives mid-task is answered in the same turn.
- A COMMAND GIVEN TO THE OWNER IS GIVEN IN FULL: every argument, with his
  real folders. This repository on the Mac:
  /Volumes/SN770/src/ReaderTVOS. Epubunum on Windows: C:\src\epubunum.
  A folder not known is asked for.
- Ask one precise question where a wrong guess would cost a zip.

### Deliveries
- Zips: ReaderTVOS-NN-topic.zip, numbered from 01. Each holds only the
  files changed since the previous zip, with paths from the repository
  root, and says what it goes on top of. A number is never reused (a
  corrected zip gets the next). The owner unzips into
  /Volumes/SN770/src/ReaderTVOS.
- THE SUMMARY'S FIRST LINE says "NO PROJECT CHANGE", or names the
  project file (`EpubReader.xcodeproj`) and what to do in Xcode. The
  project uses Xcode's folder-synchronised groups, so a new .swift file
  dropped in the source folder is built without a project change. A
  setting, capability, Info.plist key or target change IS a project
  change. Where possible it is given as steps for the owner in Xcode,
  not as an edited project.pbxproj.
- VERSIONS 0.0.N: every zip sets `Version.build` (EpubReader/Version.swift,
  once the project exists) to its own number, and "Last number used" at
  the end of this file. The log's first line shows it. The project's
  MARKETING_VERSION / CURRENT_PROJECT_VERSION stay as Xcode made them
  until a store build.
- When a zip changes Epubunum too (the link, BookManager), that is an
  EpubUnum-NN zip of its own, made under Epubunum's CLAUDE.md, with its
  own number.

### Code
- Swift, Apple's frameworks only: no packages, no CocoaPods, nothing
  downloaded (until the owner says otherwise).
- ASCII-only sources. A doc comment (`///`) on every type, property and
  function.
- Swift concurrency as Xcode's template sets it. UI on the main actor.
  Network and file work off it. Nothing shared without an actor or a
  lock.
- Never build a file name on disk from a path inside a book.
- No absolute paths, user names, machine names or e-mail addresses in
  tracked files.

### Product and content
- THE READER needs no Whisper, models or GPU. Its books are standard
  EPUB 3 with media overlays (EpubBuilder makes them).
- Copy-protected books are refused with a clear message. Never offer DRM
  removal, never hint how.
- Copyrighted test books stay local: never committed, uploaded or
  quoted. The owner sends logs only.
- THE NAME is written "epubunum" wherever the public reads it. The app,
  folders and identifiers keep their names (EpubReader).
- Cloud storage (iCloud) is only ever OPTIONAL. It must NEVER be possible
  to run the device out of storage: 1 GiB always left (STREAM_KEEP_FREE).
- A Steam-free, account-free product. The link to BookManager is on the
  home network only.

## The platform (what is different on tvOS)

- NO WEBKIT on tvOS (no WKWebView). The page is laid out and drawn
  natively. Epubunum does the same with lib/Epub.Layout.pas (THE ONE
  WALKER: words and blocks) drawn with Skia. Here the text is laid out
  with TextKit / Core Text from the XHTML, words keeping their place in
  the source so the media overlay's fragments light them.
- STORAGE: about 500 KB that persists (UserDefaults: settings, pairings,
  the library's entries and places). Everything else is in Caches, which
  the system may empty: books, covers, indexes, the log. Nothing may
  depend on a file in Caches staying.
- So books are STREAMED from BookManager. Whole copies are kept in Caches
  when there is room, and books offered by BookManager are taken into
  Caches too. See section 7 of Epubunum's notes/Link-protocol.md.
- No UDP taken in (as on the iPad, zip 438): BookManager is found by
  Bonjour (NWBrowser, `_epubunum._tcp`) and a typed address, both asked
  GET /info every 2 s. Info.plist: NSBonjourServices (_epubunum._tcp),
  NSLocalNetworkUsageDescription. Whether tvOS asks the Local Network
  question is to be seen on the first run.
- The remote: Siri Remote (click pad, Back / Menu, Play / Pause, TV) and
  game pads, by the focus engine and UIPress / GCController. Epubunum's
  TV rule is "Back never leaves the app (the menu's Exit does)". OPEN,
  THE OWNER'S: Apple's tvOS guidance expects Back (Menu) at the top
  level to go to the Home screen, and App Review may hold the app to it.
- Audio: AVPlayer on BookManager's /slice address (the token in the
  query). For a cached copy, the audio stored inside the EPUB has to be
  given to AVPlayer some other way (a resource loader, or a copy in
  Caches): decided when it comes. The lock screen's equivalent is the
  Now Playing info and remote commands (MPNowPlayingInfoCenter,
  MPRemoteCommandCenter).
- ZIP: no ZIP reader in Apple's frameworks. A small one of our own reads
  the central directory and the entries over a random-access source (a
  file, or BookManager's /book blocks). DEFLATE is decoded with the
  Compression framework (COMPRESSION_ZLIB is raw DEFLATE, which is what
  ZIP has).
- XML: Foundation's XMLParser (OPF, NCX / nav, SMIL, XHTML).
- Debugging works from Xcode on the Apple TV (unlike Delphi's PAServer).

## The plan, in this order

1. The Xcode project (the owner makes it - README's "Making the project"),
   then Version.swift, the debug log (Caches/EpubUnum/EpubReader-debug.log,
   the run before as .old, 8 MB cap, also to os_log) and an empty
   library screen.
2. THE LINK, from Epubunum's notes/Link-protocol.md (section 9 is this
   app's list): Bonjour + /info watching, the link panel (an HTTP server
   by NWListener for /info, /pair, /pair/confirm, /bye; /upload answered
   507), the unicast announcement to each BookManager heard, the code
   shown, the panel closed after a pairing, tokens kept (token=name
   lines, keyed by BookManager's NAME), /books every 20 s, faint when
   unreachable (10 s unheard).
3. THE BOOK: the ZIP reader over /book blocks (512 KiB, 32 kept), the
   package, contents, overlays, the words; covers in the library.
4. THE PAGE: native layout, the highlight (Word / Phrase / Sentence,
   All / Trailing, the word over it), text size, dark mode, notes shaded.
5. THE SOUND: AVPlayer on /slice, speed 0.5x - 1.5x with the pitch kept,
   Previous / Next sentence and chapter, Now Playing and the remote's
   Play / Pause.
6. Copies in Caches, offers taken + /taken, Remove the copy on this
   device, the library's menu (a book selected: Open book first, Remove;
   none: the library's own rows), Learn to read.

Each step is built and run by the owner before the next.

## Where it stands

- 2026-11-28 16:43: the repository made (an empty .gitignore). Zip 01:
  this file, README.md, .gitignore. Next: the owner makes the Xcode
  project (README), pushes, and step 1 starts.

## Zip 01 (on top of the push 64f2ae3 "Empty repo"): the rules and the plan
NO PROJECT CHANGE (no project yet). Files: CLAUDE.md, README.md,
.gitignore.

Last number used: 01
