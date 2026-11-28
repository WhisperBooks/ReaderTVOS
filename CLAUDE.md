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
  project file (`ReaderTVOS/ReaderTVOS.xcodeproj`) and what to do in
  Xcode. The
  project uses Xcode's folder-synchronised groups, so a new .swift file
  dropped in the source folder is built without a project change. A
  setting, capability, Info.plist key or target change IS a project
  change. Where possible it is given as steps for the owner in Xcode,
  not as an edited project.pbxproj.
- VERSIONS 0.0.N: every zip sets `Version.build`
  (ReaderTVOS/ReaderTVOS/Version.swift) to its own number, and "Last number used" at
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
- Swift concurrency as Xcode's template set it: Swift 5 language mode,
  SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor, approachable concurrency.
  So EVERYTHING is on the main actor unless it says otherwise: a type or
  function used from another thread is written `nonisolated` (DebugLog,
  Version), and its shared state is behind a lock or in an actor.
  Network and file work off the main actor.
- A file's first line is `// ReaderTVOS - epubunum's reader for the Apple
  TV.` - never Xcode's "Created by <name>" header
  (ReaderTVOS.xcodeproj/xcshareddata/IDETemplateMacros.plist sets it for
  files made in Xcode).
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
- THE OLDEST tvOS IS 26 (the target's TVOS_DEPLOYMENT_TARGET = 26.6; the
  project-level 27.0 is overridden by it): the owner's Apple TV is the 4K
  of 2017 (AppleTV6,2), which tvOS 27 dropped - it stays on 26. Anything
  of tvOS 27 only goes behind `if #available(tvOS 27, *)`.

## The plan, in this order

1. The Xcode project (made 2026-11-28, pushed 7ff6226),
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

## The project (as Xcode made it, 2026-11-28)

- `ReaderTVOS/ReaderTVOS.xcodeproj` - project, target and scheme
  ReaderTVOS (the app's name on the Home screen: ReaderTVOS for now);
  bundle com.epubunum.reader (the iPhone / iPad app's: Universal
  Purchase); the owner's team; objectVersion 110, folder-synchronised.
- `ReaderTVOS/ReaderTVOS/` - the sources (ReaderTVOSApp, ContentView,
  LibraryView, DebugLog, Version) and Assets.xcassets (the app icon and
  Top Shelf image sets, empty).
- Info.plist is GENERATED (GENERATE_INFOPLIST_FILE, INFOPLIST_KEY_*
  settings). An array key (NSBonjourServices, step 2) needs an Info.plist
  file of our own merged with it: a project change, given as steps.

## Learnt setting it up (keep)

- Xcode's "Create Git repository" made a repository inside this one: git
  pushed only a pointer (mode 160000). Fixed with `git rm --cached
  ReaderTVOS`, `rm -rf ReaderTVOS/.git`, `git add ReaderTVOS`.
- Pushing from an SSH session on the Mac: "failed to get: -25308" = the
  login keychain is locked to SSH. `security unlock-keychain
  ~/Library/Keychains/login.keychain-db` first (the Mac's password).
  GitHub sign-in on the Mac is gh's (`gh auth login`, `gh auth
  setup-git`).
- The Apple TV for Xcode: Settings > Remotes and Devices > Remote App and
  Devices on the TV, then Xcode's devices window (the run destination
  menu > Manage Run Destinations... - this Xcode has no Window > Devices
  entry), Pair, the code.

## Where it stands

- 2026-11-28 17:26: the blank project runs on the Apple TV; pushed
  7ff6226 "Project files". Zip 02: step 1 (the version, the log, the
  empty library). Next: step 2, the link.

## Zip 01 (on top of the push 64f2ae3 "Empty repo"): the rules and the plan
NO PROJECT CHANGE (no project yet). Files: CLAUDE.md, README.md,
.gitignore.

## Zip 02 (on top of the push 7ff6226): the version, the debug log, the empty library
NO PROJECT CHANGE (the new files are picked up by the synchronised
folder; IDETemplateMacros.plist is read by Xcode, not built). Files:
NEW ReaderTVOS/ReaderTVOS/Version.swift, DebugLog.swift, LibraryView.swift,
NEW ReaderTVOS/ReaderTVOS.xcodeproj/xcshareddata/IDETemplateMacros.plist;
ReaderTVOS/ReaderTVOS/ReaderTVOSApp.swift, ContentView.swift; CLAUDE.md,
README.md.
- Version 0.0.2. DebugLog: Caches/EpubUnum/EpubReader-debug.log (.old =
  the run before), HH:mm:ss.SSS a line, 8 MB a run, every line also to
  unified logging (Xcode's console); lines before the start kept and
  written after the header; any thread (nonisolated, a lock).
  `debugLog("...")` is the call.
- The header: "ReaderTVOS ... started <time>", "Version: 0.0.2", "Build:
  <the program file's time>", "Device: AppleTV6,2 (Apple TV), tvOS
  26.x", the bundle, the free space, where the log is. "app: active /
  inactive / in the background" as the scene changes.
- The library: "Library - no books yet" and the version at the top,
  "No books yet", a line on BookManager, the button Get books from
  BookManager (logs only). Play / Pause logged.
- The template files' headers ("Created by ...") replaced.
- TO SEE: Xcode's console shows the header lines at the start; the
  button takes the focus and logs when pressed. Not known until it
  builds: this is the first Swift written here unbuilt - the compiler's
  errors, if any, come back as they are.

Last number used: 02
