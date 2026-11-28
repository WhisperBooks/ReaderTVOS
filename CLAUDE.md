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
- NEVER lock() / unlock() (NSLock) inside an async function - Swift 6
  refuses it (zip 08's five warnings in RemoteFile): the lock is taken
  in small non-async helpers, never held across an await.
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
  NSLocalNetworkUsageDescription. tvOS 26 did NOT ask the Local Network
  question (owner 17:56, zip 03: "never asked for permission") - Bonjour
  and the connections worked at once.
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
- FREE SPACE: tvOS gives only volumeAvailableCapacity - the figure that
  counts what the system could purge (ForImportantUsage) is not on tvOS
  (Apple's documentation). The owner's box: 1.19 GB free (zip 02), the
  same after deleting apps (17:50): tvOS keeps its disk nearly full of
  other apps' purgeable data. With 1 GiB always kept free, copies in
  Caches will hardly ever fit here - STREAMING IS THE NORM on an Apple
  TV; whether tvOS frees room when the app asks for it is to be seen at
  step 6. The privacy manifest declares the disk-space API (zip 17).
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
- `ReaderTVOS/ReaderTVOS/` - the sources and Assets.xcassets (the app
  icon's three layers and the Top Shelf images, made by
  tools/make_tvos_icons.py - never by hand):
  - ReaderTVOSApp (the log's start, the link's start, the scene's
    changes), ContentView (the library, the link panel over it),
    LibraryView, LinkPanelView;
  - DebugLog (`debugLog(...)`, any thread), Version;
  - the link: LinkTypes (the constants, LinkPeer), BonjourFinder
    (NWBrowser), LinkWatcher (/info every 2 s), LinkServer (NWListener,
    the reader's HTTP side), LinkAnnouncer (UDP unicast), LinkSettings
    (UserDefaults: linkId, linkTokens), LinkModel (@Observable, shared:
    what the screens read);
  - the books: StreamLibrary (@Observable, shared: each paired
    BookManager's /books, kept in UserDefaults "streamLists", reachable
    or not; StreamBook, StreamList, LibraryEntry; source(for:) = a
    RemoteFile), LibraryCover;
  - the book: RemoteFile (RandomAccessSource: /book blocks of 512 KiB,
    32 kept; LinkDevice.name for any thread), ZipArchive (the directory,
    stored / deflated entries by Compression, dataOffset for the audio),
    EpubPackage (container.xml, the OPF: title, author, identifier,
    manifest, spine, the cover; copy protection refused), CoverStore
    (@Observable, shared: each book's package read once, the cover 600
    px high in Caches/EpubUnum/Covers/<sha256 of the name>.jpg, titles
    in UserDefaults "bookMeta"; BookMeta, CoverResult);
  - the page: XHTMLText (a chapter's XHTML -> TextBlock (heading /
    paragraph / note) of TextSegment (text + every enclosing element id,
    the nearest first - the overlays' fragments)), MediaOverlay (a
    chapter's SMIL -> OverlayClip: text id, audio path, begin, end),
    AudioPlayer (AVPlayer on /slice, the pitch kept, the time 20 times a
    second), BookModel (@Observable, shared: the open book, its chapters
    (document + overlay), the one shown, its blocks and clips, the cursor,
    the lit id, playing; the chapter kept in UserDefaults "places"),
    BookView (the page, BlockText with the amber highlight), RemoteInput
    (the remote's presses through UIKit: PressView, focusable, a held Up /
    Down repeats), BookContents (nav / NCX -> TocEntry), PageMenu (the
    page's menu on Select, driven by the page's presses; PageMenuView),
    NowPlaying (MPNowPlayingInfoCenter / MPRemoteCommandCenter: Control
    Centre's player; the book's remote(_:) does the commands),
    ReaderSettings (@Observable, shared: speed, text size, highlight, its
    type and word, the library's order in UserDefaults "settings";
    HighlightUnit, LibrarySort), MenuPanel (MenuRow and MenuPanel: the
    menus' look, shared), LibraryMenu (the library's menu; LibraryMenuView
    with its own RemoteInput).
- Info.plist is GENERATED (GENERATE_INFOPLIST_FILE, INFOPLIST_KEY_*
  settings) AND merged with `ReaderTVOS/ReaderTVOS-Info.plist` (zip 03:
  Build Settings > Info.plist File = ReaderTVOS-Info.plist): our keys
  that need arrays or dictionaries go there - NSBonjourServices,
  NSLocalNetworkUsageDescription, NSAppTransportSecurity /
  NSAllowsLocalNetworking, UIBackgroundModes (audio, zip 23). It is beside the project, NOT in the
  synchronised source folder (there Xcode would copy it as a resource and
  clash with the generated one).

- `tools/make_tvos_icons.py` (Pillow; run from the repository root):
  EpubReader's icon design (Epubunum's tools/make_icons.py - keep them
  alike) split into tvOS's parallax layers - Back the navy ground
  (opaque), Middle the open book with its amber word, Front the play
  badge - 400x240 @1x / @2x and the App Store's 1280x768; the Top Shelf
  images (1920x720, wide 2320x720, @1x / @2x: the art and "epubunum" /
  "reader"); LaunchLogo.imageset (the same art and name on nothing,
  1200x450 @1x / @2x); each set's Contents.json written with the file
  names.
- THE LAUNCH SCREEN is `ReaderTVOS/ReaderTVOS/LaunchScreen.storyboard`
  (UILaunchStoryboardName in ReaderTVOS-Info.plist): the navy, LaunchLogo
  in the middle. On tvOS it must be a storyboard - the UILaunchScreen key
  (what Xcode's "Launch Screen (Generation)" writes) is iOS / iPadOS only
  (Apple's documentation), so the template's launch screen was black.

## The App Store and TestFlight

- ReaderTVOS/ReaderTVOS/PrivacyInfo.xcprivacy (zip 17; a resource of
  the synchronised folder): no tracking, no data collected; the
  required-reason APIs and why - UserDefaults CA92.1 (the app's own
  settings, pairings, places), DiskSpace E174.1 (the free space checked
  before writing: 1 GiB kept, BookManager's /space), FileTimestamp
  C617.1 (the app's own program file's date: the log's "Build:" line).
  A new use of one of Apple's required-reason APIs (file dates, disk
  space, UserDefaults, the system's boot time, the active keyboards)
  goes in it in the same zip.
- ITSAppUsesNonExemptEncryption = NO (ReaderTVOS-Info.plist, zip 17):
  plain HTTP on the home network, nothing encrypted by the app - App
  Store Connect does not ask at each upload.
- Each upload: Xcode's General tab - Version 0.0.N, Build N (the zip's
  number, higher than any uploaded before); then Product > Archive >
  Distribute App > App Store Connect (TestFlight). Internal testers: no
  review. External testers: Beta App Review first.
- The Home screen's name: "epubunum" (owner 19:47) - CFBundleDisplayName
  in ReaderTVOS-Info.plist (zip 18), not Xcode's Display Name field (left
  empty: two places would disagree).
- OPEN, THE OWNER'S: the App Store Connect record - one app with the iPhone / iPad
  (Universal Purchase, the same bundle); App Review sees an empty library
  without BookManager (the review notes say so, a video; or a public-
  domain read-along book in the app - not decided); Back in the library
  (Apple expects the Home screen).

## The public library (planned - owner 19:32 - 19:46)

- WHY: App Review cannot set up a BookManager; a public library of legal
  (LibriVox, public domain) read-along books reached with nothing set up
  - and something to read for everyone on the first day. An OPTIONAL
  source beside BookManager (never needed; can be hidden) - so "the link
  to BookManager is on the home network only" stays true for BookManager.
- THE DESIGN (owner 19:36): library.epubunum.com on the Plesk server
  serves the list (library.json: each book's path, size, title, author,
  the file's URL); the EPUBs on Cloudflare R2 (no egress charges -
  checked 19:40; $0.015 / GB-month past 10 GB) under a cheap domain of
  its own whose DNS is at Cloudflare (owner 19:43: moving epubunum.com's
  DNS takes time). The reader reads the files by HTTP byte ranges (the
  /book blocks and the audio's slice) straight from R2 - no token, no
  pairing, read-only. HTTPS only (ATS allows plain http on the local
  network only). The URLs live in the list, so the files can move
  without an app update.
- THE READERS: a third kind of source (BookManager's streamed books, the
  device's own, the library's) - the Apple TV first (App Review), then
  Epubunum's uStreamBook / uReaderStreams; its protocol written beside
  BookManager's in Epubunum's notes/Link-protocol.md. Its books are the
  lending-library note's public domain case (copies unlimited).
- COUNTS BY COUNTRY ONLY (owner 19:46): when library.json is asked for,
  the PHP looks the IP's country up, adds one to (date, country, count)
  and drops the IP - nothing per person kept, so the apps stay "Data Not
  Collected" (Apple's definition: data kept longer than the request
  needs; a kept IP / country would be Coarse Location). The site's web
  logs short or anonymised; the privacy policy on www.epubunum.com says
  so (UK GDPR: an IP is personal data even looked up and dropped). The
  same holds for link.epubunum.com and the leaderboard: what a server
  keeps from an app's calls is the app's collection.
- RIGHTS, per book: LibriVox's recordings are public domain (US); the
  text must be out of copyright in the UK / EU too (author dead 70+
  years); a Project Gutenberg text keeps Gutenberg's licence whole or
  every mention of Gutenberg goes.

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
- THE LOG from the Apple TV to the Mac (`<id>` from `xcrun devicectl
  list devices`: the physical "Apple TV ..." line, AppleTV6,2 - not the
  simulated ones):
    xcrun devicectl device copy from --device <id> --domain-type appDataContainer --domain-identifier com.epubunum.reader --source Library/Caches/EpubUnum/EpubReader-debug.log --destination ~/Desktop/EpubReader-debug.log
  (.old for the run before; copy it before the app starts again).

## Where it stands

- 2026-11-28 17:26: the blank project runs on the Apple TV; pushed
  7ff6226 "Project files". Zip 02: step 1 (the version, the log, the
  empty library) - RUNS (17:47, its log: 0.0.2, AppleTV6,2, tvOS 26.6.1,
  1.19 GB free). Zip 03: finding BookManager - RUNS (17:55: Bonjour's
  first browse heard nothing, the one 10 s later found BookManager on
  MONSTER in 1.4 s; /info answered; no Local Network question). Zip 04:
  the link panel and pairing - RUNS (18:01: BookManager's /pair 32 ms
  after the panel opened, the code typed, paired, the panel closed by
  itself; BookManager then called /books and /space). Zip 05:
  BookManager's books in the library - RUNS (18:04: 14 books 0.5 s after
  the start). Zip 06: the icon (owner 18:03 "Icon's a big white blob" -
  the template's layers were empty). Zip 07: the launch screen and the
  library's progress (owner 18:06 "Scary Black screen while it loaded
  library - needs progress") - RUNS (18:19). Zip 08: step 3's first
  part - the ZIP reader over /book blocks, the package, the covers -
  RUNS (18:28: built first time; 14 covers and titles in 1.45 s, 2 - 6
  calls a book). Zip 09: a book opens - its chapters as plain text -
  RUNS (18:34: "Text visible"; a held Down did not repeat - zip 11). Zip
  10: no lock in an async function (Xcode's 5 warnings). Zip 11: a held
  Up / Down repeats - RUNS (18:37: "Bit jerky scroll but we won't use it
  often so no prob. No issues either - onwards"). Zip 12: THE
  READ-ALONG - the media overlays, the sound from /slice, the text being
  read lit and followed - PLAYS (18:46, Foundation: 971 - 2226 clips a
  chapter, all found in the text; but "a word is half said then the next
  word starts" - zip 13). Zip 13: straight through - FIXED it (18:52
  "OK - that fixed it"; the iPad's "TERMINUS" was right all along). Zip
  14: the place to the word and the page's menu (Contents, Speed, Text
  size, Highlight) - RUNS (19:04: no blue / brown as the other apps;
  Phrase and Sentence lit the same - zip 15). Pushed f2c5488 "Apple TV
  Plays Books" = zips 01 - 14. Zip 15: the colours, Phrase / Sentence
  to their punctuation. Zip 16: the line read in the middle - RUNS
  (19:19 "It looks fine to me"). Zip 17: ready for TestFlight (the
  privacy manifest, the encryption answer). Zip 18: Left / Right = a
  sentence; the Home screen's name epubunum. Zip 19: the menu's first
  row Play / Pause - RUNS with 18 (19:58 "Left/Right and the new
  Play/Pause work nicely"). Zip 20: Highlight type and Highlight word -
  RUNS (20:03 "that's all good"). Zip 21: the library's menu - RUNS
  (20:11 "now everything is stable"). Zip 22: a book plays as soon as it
  opens (Epubunum zip 460 the same) - RUNS (20:27 "done ... Apple TV
  22"). Zip 23: Now Playing, Control Centre's buttons, background audio,
  the screen kept on while playing - RUNS (20:34 "found it - works"; the
  log: Control Centre's Play went on from the word paused at). Zip 24:
  Up from any cover reaches the library's buttons (20:44: Down then went
  to the cover under the button - zip 25). Zip 25: Down goes back to the
  cover left. Next: the Top Shelf
  ("Continue reading" - offered 20:39, waits for the owner's Xcode
  steps), Learn to read; step 6 (copies, offers, Remove
  - its row in the book's menu -, Learn to read).
- The owner's next Apple TV (owner 17:53: "a newer Apple TV next week"):
  the 2017 box stays the oldest-tvOS test if kept.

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

## Zip 03 (on top of zip 02): finding BookManager - Bonjour and /info
PROJECT CHANGE: ReaderTVOS/ReaderTVOS.xcodeproj - in Xcode, the target
ReaderTVOS > Build Settings > All > search "Info.plist File" > set it to
`ReaderTVOS-Info.plist` (the target's row: Debug and Release both).
Files: NEW ReaderTVOS/ReaderTVOS-Info.plist, NEW ReaderTVOS/ReaderTVOS/
LinkTypes.swift, BonjourFinder.swift, LinkWatcher.swift, LinkModel.swift;
ReaderTVOSApp.swift, LibraryView.swift, Version.swift (3); CLAUDE.md,
README.md.
- LinkTypes: the constants (Link) and LinkPeer (id, name, host, port,
  seen).
- BonjourFinder (NWBrowser, bonjourWithTXTRecord): a name heard is
  logged with its TXT (app, id, v) and its address found by connecting
  to it once (IPv4; the connection closed when up, 5 s at most; 169.254
  left out); all "address:port" reported on every change; nothing with
  an address = the browse again every 10 s and the names looked up again.
  Errors: -65555 NoAuth, -65570 PolicyDenied named in the log.
- LinkWatcher: GET /info every 2 s per address (URLSession, 3 s): the
  port that answered last first, then 47821 - 47830; refused = the next
  port, a timeout = the address's round ends; app BookManager + an id =
  heard; 10 s unheard = gone; the round's note logged when it changes.
- LinkModel (@Observable, shared): started in the app's init; Bonjour's
  addresses are what the watcher asks; `managers` for the screens.
- The library shows "Looking for BookManager on this network..." or
  "BookManager on <PC> - <ip>:47821 (not paired yet)".
- The log's Storage line: "N.NN GB free of N.NN GB".
- TO SEE (BookManager running on the PC): maybe a Local Network question
  at the first start (Allow); the log "bonjour: looking for ...",
  "bonjour: "BookManager on ..." heard (app BookManager, id ..., version
  0.0.458)", "bonjour: found ... at 192.168.1.63:47821", "link:
  "BookManager on ..." is on the network"; the library's line. BookManager
  closed: "is no longer on the network" 10 - 12 s later, the line back to
  "Looking...". Started again: found again within ~10 s. Not known until
  it runs: whether tvOS asks the Local Network question, NWBrowser's TXT
  on tvOS, and the compiler's view of the MainActor.assumeIsolated
  closures.

## Zip 04 (on top of zip 03): the link panel and pairing
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/LinkSettings.swift,
LinkServer.swift, LinkAnnouncer.swift, LinkPanelView.swift;
LinkModel.swift, ContentView.swift, LibraryView.swift,
ReaderTVOSApp.swift, Version.swift (4); CLAUDE.md, README.md.
- LinkSettings (UserDefaults): linkId (a UUID, lower case, made once),
  linkTokens ("token=BookManager's name" lines; a new pairing replaces
  the line of the same name); token(for: name) = the last line's.
- LinkServer (NWListener on 47821 - 47830, the first that takes; one
  request a connection, "Connection: close"; query values decoded with
  "+" as a space - Delphi's URL encoding): /info (app EpubReader, name
  "Apple TV", the id, paired by the token sent); /pair (a 6-digit code,
  5 minutes); /pair/confirm (refused / none offered / wrong - five wrong
  end it - / the token: 32 hex digits); /pair/ticket 404; then paired
  only (else 401): /space (the free space, reserve 1 GiB), /books (none,
  no offers), /upload/check and /upload 507 ("an Apple TV keeps no books
  sent to it ..."), /bye (the panel closes). Every call logged ("link:
  POST /pair from 192.168.1.63").
- LinkAnnouncer: {"link":1,"app":"EpubReader","name":"Apple TV","id":..,
  "port":..} by UDP to 47820 of each BookManager heard, every 2 s, while
  the panel is open.
- LinkModel: openPanel (the server, then the announcer; the screen kept
  on - isIdleTimerDisabled), closePanel(why) (Cancel, Back, BookManager's
  /bye, the app in the background, 1.5 s after a pairing - after the
  token's answer went), refuse; the panel's status: looking / "Waiting
  for BookManager on MONSTER: open its Reader tab and choose this Apple
  TV there." / "... asks to pair. Type this code there:" / paired.
- LinkPanelView over the library (the library disabled under it): the
  title, the status, the code large ("123 456"), Refuse (while a code is
  shown), Cancel; Back = Cancel. The library's line says "(paired)" or
  "(not paired yet)".
- TO SEE (BookManager 455+ on the PC): Get books from BookManager - the
  panel "Waiting for BookManager on MONSTER ..."; BookManager's Reader tab
  lists "Apple TV" (from the announcement) and asks to pair by itself;
  the code on the TV; typed in BookManager = "Paired with ..." and the
  panel closes 1.5 s later; the library "(paired)"; started again: still
  "(paired)" (UserDefaults). The log: "link: POST /pair from ...",
  "link: paired with ...". Not known until it runs: whether BookManager
  hears the UDP from the TV (its log "link: EpubReader "Apple TV" ...
  first heard"), and Indy's view of the hand-made HTTP answers.

## Zip 05 (on top of zip 04): BookManager's books in the library
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/StreamLibrary.swift;
LibraryView.swift, LinkModel.swift, Version.swift (5); CLAUDE.md,
README.md.
- StreamLibrary: the link's BookManagers (LinkModel.peersChanged, and
  after a pairing) - the paired ones asked GET /books (X-Link-Token, and
  X-Link-Client "Apple%20TV") when they come and every 20 s; one call at
  a time each (10 s time-out). A list = kept (UserDefaults "streamLists":
  id -> name + books (path, size)), logged when it changed; the first
  answer = reachable ("... answered - its books can be read"). A failed
  list is logged and changes nothing (no flicker); gone from the link
  (10 s unheard) = not reachable ("... its books faint"). "offers" not
  read yet (step 6).
- A book's name as the other readers': bookmanager://ID/PATH (the path
  percent-encoded) - the library's key.
- LibraryView: the title "Library - N books available (M unavailable)";
  Get books from BookManager at the top right once there are books; the
  grid, five a row, each a card button (the focus engine's lift) with
  the title (the file name without .epub) on a plain cover; faint with
  "Unavailable" when its BookManager is not reachable; choosing logs
  ("library: chose ... - opening a book is the next step"). No books:
  the empty library as before.
- TO SEE: BookManager running, the TV paired: within a second of the
  start, the grid of BookManager's books, the title "Library - 14 books
  available"; BookManager closed: 10 - 12 s later every cover faint,
  "(14 unavailable)"; the app started with BookManager closed: the books
  there, faint, until BookManager answers. BookManager's Reader tab:
  "Apple TV - streaming" (its calls every 20 s). Not known until it
  runs: the card style's look with the plain covers, and a long list's
  scrolling with the remote.

## Zip 06 (on top of zip 05): the app icon and the Top Shelf images
NO PROJECT CHANGE (the images go into the asset catalog's sets Xcode
made). Files: NEW tools/make_tvos_icons.py; in
ReaderTVOS/ReaderTVOS/Assets.xcassets/App Icon & Top Shelf
Image.brandassets/: App Icon.imagestack/{Back,Middle,Front}.imagestacklayer/
Content.imageset/ (back.png, back@2x.png ... + Contents.json), App Icon -
App Store.imagestack/{...}/Content.imageset/ (back.png ... +
Contents.json), Top Shelf Image.imageset/ and Top Shelf Image
Wide.imageset/ (top-shelf*.png + Contents.json);
ReaderTVOS/ReaderTVOS/Version.swift (6); CLAUDE.md, README.md.
- Owner 18:03: "Icon's a big white blob :(" - the template's layers had
  no pictures.
- TO SEE: the Home screen's icon navy with the book and the play badge,
  the badge and the book moving apart as the focus sits on it; the Top
  Shelf image when the app is in the top row. A cached icon: tvOS may
  show the white one until the app is deleted and installed again.

## Zip 07 (on top of zip 06): the launch screen, and the library says what it is waiting for
NO PROJECT CHANGE (the storyboard is picked up by the synchronised
folder; the key is in ReaderTVOS-Info.plist). Files: NEW
ReaderTVOS/ReaderTVOS/LaunchScreen.storyboard, NEW
ReaderTVOS/ReaderTVOS/Assets.xcassets/LaunchLogo.imageset/
(launch-logo.png, launch-logo@2x.png, Contents.json);
ReaderTVOS/ReaderTVOS-Info.plist (UILaunchStoryboardName = LaunchScreen),
tools/make_tvos_icons.py (LaunchLogo), ReaderTVOS/ReaderTVOS/
LibraryView.swift, StreamLibrary.swift (waitingFor), Version.swift (7);
CLAUDE.md, README.md.
- Owner 18:06: "Scary Black screen while it loaded library - needs
  progress". The log of that run (0.0.5): the library shown 0.37 s
  after the app's first line, 14 books 0.5 s after - the black came
  BEFORE the app's code: tvOS's launch screen, the template's being
  black (and long while Xcode starts the app with its debugger).
- LaunchScreen.storyboard written by hand (AppleTV storyboard, a view
  controller, the navy background, an image view centred on LaunchLogo).
- The empty library: a spinner and "Looking for BookManager on this
  network..." for the first 15 s while none is heard; "Getting the books
  from BookManager on MONSTER..." while a paired BookManager's list has
  not come; else "No books yet" as before. With books kept from before:
  a spinner beside the title while the list is asked for.
- TO SEE: started from the Home screen and from Xcode: the navy with the
  logo instead of black, then the library. Not known until it builds:
  the hand-written storyboard (ibtool's errors, if any, come back as
  they are); tvOS may keep the old launch screen until the app is
  deleted and installed again.

## Zip 08 (on top of zip 07): the books' covers, titles and authors - the ZIP reader and the package
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/RemoteFile.swift,
ZipArchive.swift, EpubPackage.swift, CoverStore.swift; LibraryView.swift,
StreamLibrary.swift, Version.swift (8); CLAUDE.md, README.md.
- RemoteFile: GET /book?path=P&offset=N&length=L (the path encoded with
  only letters, digits and -._~ left as they are: a "+" in a Windows
  path is not a space to BookManager), X-Link-Token, X-Link-Client;
  blocks of 512 KiB, the last 32 kept; 30 s a call; callCount for the
  log.
- ZipArchive: the end record in the last 64 KiB + 22 (one block), the
  central directory (from that block when it is there), entries by name;
  data(name) = the local header read for the data's offset, stored as
  is, method 8 inflated (compression_decode_buffer, COMPRESSION_ZLIB),
  encrypted entries refused; ZIP64 refused ("4 GB or more").
- EpubPackage: rights.xml, or encryption.xml with an algorithm other than
  the two font obfuscations = "copy-protected ... cannot be read here";
  container.xml's first rootfile; the OPF by XMLParser (prefixes cut):
  dc:title, the first dc:creator, the unique dc:identifier, meta cover,
  the manifest (hrefs resolved against the OPF's folder, %XX decoded),
  the spine; the cover = properties cover-image, else meta cover's item,
  else a picture whose id or path says cover.
- CoverStore: the library asks (want) for its available books with no
  title known or no cover file, one at a time, each once a run, off the
  main actor (Task.detached); the cover made 600 px high (ImageIO's
  thumbnail, JPEG 0.85) into Caches/EpubUnum/Covers/<sha256(name)>.jpg;
  title / author / identifier / problem kept in UserDefaults "bookMeta".
  Logged a book a line: "cover: <file> - "<title>" by <author>, cover
  N KB (K call(s), T s)" or the problem.
- The library: the cover picture fills each card (2 : 3), the title
  under it (the package's when known); "Cannot be read here" over a
  copy-protected book; "Unavailable" as before.
- TO SEE: the covers coming in one by one in the first seconds (14 books:
  about 3 - 5 calls each, well under a second each on the home network);
  the next start: titles and covers at once (Caches), no calls. Not known
  until it builds: the XMLParser delegates' isolation, the
  `nonisolated protocol`, Compression's raw DEFLATE on real books.

## Zip 09 (on top of zip 08): a book opens - its chapters as plain text
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/XHTMLText.swift,
BookModel.swift, BookView.swift; ContentView.swift, LibraryView.swift,
EpubPackage.swift, Version.swift (9); CLAUDE.md, README.md.
- XHTMLText: the HTML entities XML does not know (&nbsp; &mdash; ...)
  made numeric, then XMLParser; head / script / style / title left out;
  a block at p, h1 - h6, li, blockquote, div, pre, dd, dt, figcaption,
  td, th, section, aside, header, footer, article, tr, caption, table;
  br = a line break; a note = aside or epub:type / class footnote,
  endnote, rearnote (and what is inside one); white space made single,
  none at a block's end; each piece keeps the nearest element id.
- BookModel: open(entry) - the ZIP and the package read off the main
  actor, the spine's html documents are the chapters, the one kept in
  "places" shown (else the first); a chapter with no text (a cover page)
  passed over in the way the reader went; go(+1 / -1); close();
  generation drops answers for a book closed meanwhile. Logged: "book:
  opening ...", "... open - N chapter(s) (K call(s), T s)", "book:
  chapter i of N - B block(s)", "book: closed ... at chapter i of N".
- BookView (whole page focusable, no focus effect): the blocks in a
  ScrollView, the remote's up / down = a block (scrolled to the top),
  left / right = the chapter before / after, Back = the library, Play /
  Pause logged; headings .title / .title2 / .title3 bold, paragraphs 38
  pt with 10 pt between lines, notes 32 pt on a shade; the foot: the
  title and "Chapter i of N"; a spinner with "Opening <title>..." /
  "Reading chapter i..." while it reads; a book that cannot be read says
  why.
- ContentView: the page when a book is open, else the library (+ panel).
- The library: choosing an available book opens it; an unavailable or
  copy-protected one is logged and stays.
- EpubPackage: the author's trailing ";" / "," trimmed (owner's log
  18:28: "Andy Weir;") - for books read from now on (the kept titles stay
  until Caches / "bookMeta" go).
- TO SEE: choose a cover - "Opening ..." then the first chapter with text
  (Foundation: its first chapter after the cover page); down / up move
  through it; right = the next chapter; Back = the library; opened again
  = the same chapter. Not known until it runs: the focus on the page
  (whether the remote's arrows reach onMoveCommand), the XHTML of real
  books through XMLParser (a parse error leaves the blocks read up to
  it - logged when none were), long chapters' speed in a VStack.

## Zip 10 (on top of zip 09): no lock in an async function (RemoteFile)
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/RemoteFile.swift,
Version.swift (10); CLAUDE.md.
- Owner 18:31 (Xcode's screenshot): five warnings "Instance method
  'lock' / 'unlock' is unavailable from asynchronous contexts; Use
  async-safe scoped locking instead; this is an error in the Swift 6
  language mode" - RemoteFile.block (zip 08). Now block() calls kept()
  and keep(), non-async, which take the lock; nothing else changed.
- TO SEE: no warnings left from RemoteFile; the covers and a book's
  chapters read as before.

## Zip 11 (on top of zip 10): a held Up / Down keeps scrolling
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/RemoteInput.swift;
BookView.swift, Version.swift (11); CLAUDE.md.
- Owner 18:34: "Text visible but I'd expect holding Down would continue
  to scroll - it has to be pressed repeatedly". SwiftUI's onMoveCommand
  gives one event a press.
- RemoteInput (UIViewRepresentable) / PressView (UIView, canBecomeFocused;
  asks the root view controller for a focus update when it comes into
  the window, logs "remote: the page has the focus" or "did NOT get the
  focus"): pressesBegan hands on Up / Down / Left / Right / Select / Menu /
  Play-Pause; Up / Down held repeat after 0.35 s every 0.12 s until
  pressesEnded / Cancelled; other presses go on to super. The page is no
  longer SwiftUI-focusable (no onMoveCommand / onExitCommand).
- BookView: press(type) - Up / Down the cursor, Left / Right the chapter,
  Menu = close (the library), Play / Pause and Select logged.
- TO SEE: hold Down - the page keeps moving a block at a time; let go -
  it stops; Back still goes to the library. Not known until it runs:
  whether PressView gets the focus inside SwiftUI's hosting (the log's
  "remote: the page ..." line says), and whether the Siri Remote's
  click-and-hold on the ring sends one long press (it should).

## Zip 12 (on top of zip 11): the read-along - the sound, the highlight, the page following it
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/MediaOverlay.swift,
AudioPlayer.swift; BookModel.swift (rewritten), BookView.swift,
XHTMLText.swift, RemoteFile.swift, Version.swift (12); CLAUDE.md,
README.md.
- MediaOverlay: a chapter's SMIL (the spine item's media-overlay, the
  manifest's path) by XMLParser: each par's text src fragment and audio
  src (resolved against the SMIL's folder) with clipBegin / clipEnd
  (SMIL clock values: h:mm:ss.f, mm:ss.f, s, ms, min, h, plain seconds).
- The audio played where it lies: a STORED entry's data offset and size
  -> RemoteFile.sliceURL (/slice?path=&offset=&length=&type=audio/mp4 or
  mpeg&token=); a compressed one is not played yet (logged why). Found
  once a book, logged "sound: <file> - played from BookManager (<address
  without the token>)".
- AudioPlayer: AVPlayer + AVPlayerItem(url), audioTimePitchAlgorithm
  .timeDomain, a periodic time observer every 0.05 s on the main queue;
  play(from:) seeks exactly (no tolerance) then sets the rate; the audio
  session .playback / .spokenAudio, once.
- BookModel: the cursor is the model's now (move(+-1)); togglePlay -
  play() = the first clip at or after the cursor's block; tick(time):
  the clips of one file read on in order (the lit id and the cursor
  follow - the page scrolls with the reading); a gap over 0.5 s or
  another file = a seek to the next clip; the chapter's last clip read
  = the next chapter, playing on (playWhenShown); moving up / down while
  playing plays from there; left / right while playing play on in the
  other chapter; close / open stop the sound. blockOf maps every id of a
  block's pieces to it. Logged: "book: ... open - N chapter(s), M read
  aloud", "book: chapter i of N - B block(s), C clip(s) (F found in the
  text)", "sound: playing from clip k of C (<id>, t s)", "sound: paused",
  "sound: chapter i's end - on to the next".
- XHTMLText: a piece keeps every enclosing id (ids, nearest first) - a
  clip on a sentence's span lights the whole sentence, one on a word's
  span the word.
- BookView: Play / Pause plays / pauses; the lit pieces amber with black
  letters (the other readers' highlight); the foot says "Playing" (orange)
  or "Play / Pause reads aloud" (a chapter with clips) and the chapter.
- TO SEE: open A Scandal in Bohemia (EpubBuilder's), Play / Pause - the
  voice, the words lit one after another, the page moving down with them;
  Play / Pause again - it stops; Down while playing - it reads from
  there; at a chapter's end the next one, reading on. The log's "C
  clip(s) (F found in the text)" - F well below C = the ids not matched
  (send the log). Not known until it runs: AVPlayer on /slice over plain
  http to the PC (ATS's local networking), the seek's precision, and the
  2017 box's speed with long chapters lit 20 times a second.

## Zip 13 (on top of zip 12): the sound plays straight through - no jump that cuts a word
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookModel.swift,
Version.swift (13); CLAUDE.md.
- Owner 18:46: "on chapter 8 ... after the title a word is half said then
  the next word starts". The log: "playing from clip 2 of 1315 (eu-w5,
  4781.32 s)" right after clip 1 (the title) and many like it - zip 12
  SOUGHT to the next clip whenever the gap to it was over 0.5 s; a word's
  clip that ends before the speaker does (the aligner's end) was cut.
  And at a chapter's end it paused, read the next and sought to its first
  clip - the last word and the gap cut there too.
- RULE: within one audio file the sound plays straight through; the
  highlight follows the time (the last clip begun is lit; nothing lit
  before a chapter's first clip). Sought only: Play, a move by hand
  (Up / Down / Left / Right while playing), a clip in ANOTHER file, or
  one EARLIER in the file.
- A chapter's last clip read: the sound plays on (playingOn), the next
  chapter is read; when it comes (carryOn) its first clip in the same file
  and not behind the sound = no seek ("sound: chapter i - read on
  without a seek (its first clip at t1 s, the sound at t2 s)"), else
  sought. litIndex / lastTime kept for that. jumpGap gone.
- TO SEE: Foundation from a chapter's start - every word whole, the
  title then the text with the speaker's own pause; across a chapter's
  end no cut and no repeat; the log has "playing from clip" only where
  you moved by hand.

## Zip 14 (on top of zip 13): the place to the word; the page's menu - Contents, Speed, Text size, Highlight
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/ReaderSettings.swift,
BookContents.swift, PageMenu.swift; BookModel.swift, BookView.swift,
EpubPackage.swift (navPath, ncxPath, the spine's toc), XHTMLText.swift
(xmlSafe), AudioPlayer.swift (a rate change heard at once), Version.swift
(14); CLAUDE.md, README.md.
- Owner 18:53 "y" to: the place to the word + the menu.
- THE PLACE: UserDefaults "placeIds" (book -> the text id lit, else the
  first clip on the page's top block) beside "places" (the chapter); kept
  on every light (at most every 2 s), pause, move, chapter shown, close.
  Opening: that chapter, the page at that word's block, the word lit
  (and its phrase / sentence); Play starts at the lit word when it is on
  the page's top block (else the first clip at or after that block).
- CONTENTS (BookContents): EPUB 3's nav (properties "nav"; its nav
  epub:type toc, the a elements, depth by ol), else EPUB 2's NCX (the
  spine's toc attribute, else the item of type application/x-dtbncx+xml;
  navPoint labels and content src, depth by navPoint). Read when the book
  opens; each entry placed in a chapter by its path (others left out);
  logged "N in the contents". go(to:) = that chapter, the page at the
  entry's element, playing on if it was.
- SETTINGS (ReaderSettings, UserDefaults "settings"): speed 0.5 - 1.5 by
  0.1 (the pitch kept; heard at once - AudioPlayer.rate's didSet), text
  size 28 / 32 / 35 / 38 / 42 / 46 / 52 / 58 (a paragraph's; headings x
  1.6 / 1.35 / 1.15, notes x 0.85, line spacing x 0.26), highlight Word /
  Phrase / Sentence.
- THE HIGHLIGHT: Phrase / Sentence = the clips around the word (a phrase
  ends at , ; : . ! ? or a dash; a sentence at . ! ?; quotes and brackets
  after the mark allowed; both end with their block - each clip's text
  from the pieces with its id) lit pale amber (30 %), the word over it
  amber as before.
- THE MENU (PageMenu, Select on the page): Back to the book, Contents
  ("N entries"), Speed, Text size, Highlight, Library; Up / Down choose
  (amber frame), Left / Right change a value ("<  1.0x  >"), Select
  chooses (on a value: the next), Back closes, Play / Pause closes and
  plays / pauses. Contents: the list, the chapter shown's entry chosen and
  amber, indented by depth, kept in view; Select goes there, Back / Left
  returns to the rows. A panel 900 wide on the right of the dimmed page.
- TO SEE: open Foundation (zip 13's place: the chapter only, no word
  yet), play a while, Back, open again: the same word lit, Play goes on
  from it. Select: the menu; Contents - Foundation's titles, one chosen;
  Speed 1.2x heard at once, the voice's pitch the same; Text size bigger
  / smaller; Highlight Sentence - the sentence pale, the word amber. Not
  known until it runs: books' nav documents through XMLParser (HTML
  entities made safe as the chapters'), the pale highlight's look (the
  spaces between word spans have no id: gaps in the pale), the menu's
  look on the TV.

## Zip 15 (on top of zip 14): the other readers' page colours; Phrase and Sentence end at their punctuation
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookView.swift,
BookModel.swift, Version.swift (15); CLAUDE.md.
- Owner 19:04: "We don't have blue background and brown word like other
  apps - just variations on brown. It APPEARS as if Phrase and Sentence
  highlight the same text".
- PageColors (BookView.swift) = Epubunum's uMain.ApplyTheme / TEpubView
  defaults, by the TV's appearance (@Environment colorScheme): light =
  page $FBF7EF, text $222222, word $FFE08A, unit (phrase / sentence)
  $DCE8F7, note $EDE6D6; dark = DARK_PAGE $1E1E1E, DARK_TEXT $D8D8D8,
  DARK_HIGHLIGHT $6B5310, DARK_UNIT_HIGHLIGHT $2A3850, DARK_NOTE $2C2C34.
  The whole page's background, the text's colour, the word's and the
  unit's backgrounds and the notes' shade from it (the menu keeps its
  amber frame). KEEP IN STEP with Epubunum's constants.
- The cause of Phrase = Sentence: a word's clip covers the word, not the
  punctuation after it (the other readers' rule: "whales," lights
  "whales"), so no clip's text ended in , . ! ? - both units ran to the
  block's end. Now each clip's text for the units = its own + the text
  after it up to the next clip in the block (BookModel.chapterRead:
  `after`), so "whales," ends a phrase and "home." a sentence.
- A gap (a piece with no id: a space, a comma) between two pieces of the
  lit phrase / sentence is lit with them (no holes in the blue).
- TO SEE (the TV in dark mode): the page dark grey, the word on brown,
  Phrase - the words up to the next comma on blue, Sentence - up to the
  full stop; in light mode the warm paper, pale amber and pale blue.

## Zip 16 (on top of zip 15): the line being read in the middle of the screen; the book opens at its word
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookView.swift,
BookModel.swift (comments only), Version.swift (16); CLAUDE.md,
README.md.
- Owner 19:10: "The text shows at the start of the chapter rather than
  the highlighted word. The screen is meant to have the line the
  highlight is on in the middle of the screen vertically when possible
  (not start/end of chapter)"; 19:12: scrolling smoothly "should only
  happen when not playing".
- The cause of the start: the page view is made with the place already
  set, and SwiftUI's onChange sees only changes - nothing scrolled. (And
  the scroll put the block's TOP at the screen's top.)
- Now (BookView): every block's frame in the column's coordinate space
  ("page", onGeometryChange) kept in PageGeometry (a plain class in
  @State - measuring redraws nothing; reset with the chapter); the
  screen's and the column's heights from onScrollGeometryChange (logged:
  "page: the screen N pt high, the chapter M (insets T / B)"). centre():
  the cursor's block (the lit word's - light() moves the cursor to it),
  the lit word's line found by LineMeasure (TextKit 1: NSLayoutManager
  laid out with the same BlockStyle - font, bold, line spacing, insets -
  as BlockText draws with; the last block kept), y = the line's middle
  - half the screen, clamped to the chapter's start / end;
  ScrollPosition.scrollTo(y:) - animated (0.25 s) only when not playing,
  and only when the line changed (1 pt). Waits (pending) for the frames
  and heights: on appearing, a new chapter, a text size; a frame of the
  block being read changing re-centres.
- BlockText: every block .frame(maxWidth: .infinity) so its frame is the
  column's width (TextKit wraps at the same width); its sizes from
  BlockStyle.
- RULE: BlockText and LineMeasure lay text out from BlockStyle only - a
  change to how a block is drawn goes there.
- TO SEE: Foundation opened again - its chapter, the word lit, its line
  in the middle; playing - the lit line stays in the middle, the page
  stepping a line at a time without a glide; Up / Down by hand - glides;
  a chapter's first lines stay at the top, its last at the bottom. Not
  known until it runs: whether TextKit breaks the lines where SwiftUI's
  Text does (a line off at most - the lit line then a line above or below
  the middle), and ScrollPosition's y against tvOS's insets (the log's
  insets line says).

## Zip 17 (on top of zip 16): ready for TestFlight - the privacy manifest, the encryption answer
NO PROJECT CHANGE (the manifest is picked up by the synchronised folder;
the key goes into ReaderTVOS-Info.plist, merged as before). Files: NEW
ReaderTVOS/ReaderTVOS/PrivacyInfo.xcprivacy; ReaderTVOS/
ReaderTVOS-Info.plist, ReaderTVOS/ReaderTVOS/Version.swift (17);
CLAUDE.md.
- Owner 19:21: "At some point soon I should archive so it goes to Apple
  for the start of publishing and testflight availability" (also for the
  iPhone / iPad's TestFlight and the multicast entitlement's request).
- See "The App Store and TestFlight" above.
- TO SEE: the app runs as before; Product > Archive, then Validate App -
  no ITMS-91053 ("Missing API declaration") and no encryption question.
  Not known until it is validated: whether Apple wants another reason
  for the file date (the program file is in the app's bundle, not its
  data container - DDA9.1 or a "Build:" line dropped from store builds if
  C617.1 is refused).

## Zip 18 (on top of zip 17): Left / Right = the sentence before / after; the name epubunum
NO PROJECT CHANGE (the name is a key in ReaderTVOS-Info.plist, merged as
before). Files: ReaderTVOS/ReaderTVOS-Info.plist, ReaderTVOS/ReaderTVOS/
BookModel.swift, BookView.swift, Version.swift (18); CLAUDE.md,
README.md.
- Owner 19:47: "epubunum and fine for left/right (we can always change)"
  - Left / Right a sentence, chapters from Contents.
- BookModel.sentence(step), as Epubunum's btnPrevClipClick /
  btnNextClipClick (the sentence unit always): on = the clip after the
  sentence's last (always forward); back = the sentence's first clip, or
  the sentence before when at it (playing: the sound within backGrace =
  1.5 s of its begin, the other readers' BACK_GRACE; paused: the lit
  clip is its first). Past the chapter's last sentence = go(1) (its
  start); back from its first = go(-1) with pendingLastSentence (its last
  sentence lit when it comes; Play / playing on from there). Nothing lit
  = the first clip at or after the cursor's block lit. No media overlay =
  the chapter, as before. goClip: playing = startClip (a seek - a move by
  hand); paused = lit, the place kept. Logged "sound: sentence on / back
  - clip k of C (<id>)".
- CFBundleDisplayName = epubunum (the Home screen).
- The public library's plan and the country counts written above.
- TO SEE: Right while playing - the next sentence read at once; Left
  mid-sentence - its start again; Left twice quickly - the sentence
  before; paused - the sentence lit, the page following, Play from it;
  Left at a chapter's first sentence - the chapter before, its last
  sentence; the Home screen's name "epubunum" (tvOS may keep the old name
  until the app is installed again).

## Zip 19 (on top of zip 18): the page's menu starts with Play / Pause
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/PageMenu.swift,
Version.swift (19); CLAUDE.md, README.md.
- Owner 19:55: "make the first line of the menu "Play" (if not playing)
  of "Pause" (if playing)".
- PageMenu.Row.play first (the menu opens on it): "Play" / "Pause" by
  BookModel.playing; Select closes the menu and plays / pauses
  (togglePlay); "no audio in this chapter" beside it in a chapter with
  no media overlay. Back to the book second.
- TO SEE: Select on the page - the menu on "Play" (paused) or "Pause"
  (playing); Select again - closed, playing / paused.

## Zip 20 (on top of zip 19): Highlight type (All / Trailing) and Highlight word (On / Off)
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/ReaderSettings.swift,
PageMenu.swift, BookModel.swift, BookView.swift, Version.swift (20);
CLAUDE.md, README.md.
- Owner 19:58: "We're missing the extra highlight options" - the other
  readers' MENU_HIGH_TYPE / MENU_HIGH_WORD (uMain's SetHighlight /
  ShowReadHighlight; uReaderSettings' HighTrailing, HighWord).
- ReaderSettings: highlightTrailing (false = All), highlightWord (true =
  On), kept in "settings" as highlightTrailing / highlightWord (the
  other readers' EpubReader.json names).
- BookModel.light: Trailing = the phrase / sentence's clips from its
  first up to the word only (the other readers' Last := ALast).
- BookView: Highlight word Off = the unit's colour is the word's (the
  whole phrase / sentence in one colour - the other readers' "one colour:
  the word's").
- PageMenu: rows Highlight type ("All" / "Trailing") and Highlight word
  ("On" / "Off") after Highlight; Left / Right or Select toggle; faded
  (40 %, no < >, nothing changes) while Highlight is Word.
- TO SEE: Highlight Sentence, type Trailing - the blue from the
  sentence's start up to the word, growing as it reads; Highlight word
  Off - the sentence all brown (dark) / amber (light), no separate word;
  with Highlight Word both rows faded.

## Zip 21 (on top of zip 20): the library's menu - a book's (Select held) and the library's own (Menu)
NO PROJECT CHANGE. Files: NEW ReaderTVOS/ReaderTVOS/LibraryMenu.swift,
MenuPanel.swift; LibraryView.swift, ContentView.swift, PageMenu.swift,
ReaderSettings.swift, BookModel.swift, Version.swift (21); CLAUDE.md,
README.md.
- Owner 19:55: "How do you get to the menu on the Library screen?";
  20:03 "continue" (to the plan offered: Select held on a cover = its
  menu, a Menu button = the library's rows).
- As Epubunum zip 447 (the library's menu): no faded rows. A BOOK'S
  MENU (LongPressGesture 0.5 s, simultaneous with the card's Button):
  title = the book's (" - unavailable" when it cannot be read now), Open
  book (only when available and readable), Get books from BookManager.
  Remove the copy comes with step 6; Cover of this book is not here (no
  covers to choose from on the TV yet). THE LIBRARY'S MENU (a Menu
  button beside Get books from BookManager, in the empty library too):
  Library order (Recent / Title / Author - the other readers'
  TLibrarySort without Year and Genre; "librarySort" in "settings" with
  their keys), Text size, Speed, Book storage ("N.NN GB free"), About
  ("epubunum 0.0.N"), Get books from BookManager. Dark mode and Controls
  are not rows here (the page follows the TV's appearance; the remote
  has no controls page).
- Recent: BookModel.open keeps the time in UserDefaults "opened" (book
  name -> seconds); never opened = after, by title.
- LibraryMenuView: MenuPanel (the page menu's look, shared now - MenuRow
  / MenuPanel in MenuPanel.swift; PageMenuView uses them) with its own
  RemoteInput (the panel takes the focus; the library is disabled under
  it); Back or Play / Pause closes; the focus goes back to the cover (or
  the Menu button) it came from (@FocusState). A cover's press let go
  just after the menu closes (0.7 s) opens nothing.
- TO SEE: hold Select on a cover - its menu, its title; Open book opens
  it; Back - the cover still has the focus. Menu - the library's rows;
  Library order Title / Author / Recent re-orders the grid at once. Not
  known until it runs: whether the card Button and the LongPressGesture
  get on (a short press must still open the book; a hold must not open
  it as well) - the log's "library: held ..." says the hold was seen.

## Zip 22 (on top of zip 21): a book plays as soon as it is opened
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookModel.swift,
Version.swift (22); CLAUDE.md, README.md.
- Owner 20:11: "make the default action on entering a book to play
  automatically. For a newly opened book this is just the start, for one
  that's in-progress it's highlighted word. This should apply to all
  existing Delphi apps as well" - Epubunum zip 460 for those.
- BookModel.opened: playWhenShown = true when the book has any chapter
  read aloud, so chapterRead's play() runs once the chapter is there:
  from the word lit (the place kept - play() starts at the lit word on
  the cursor's block), else the cursor's block. A book with no place
  kept opens at its FIRST CHAPTER WITH A MEDIA OVERLAY (it was the first
  chapter: a title page with text but no audio would not play - the
  other readers play the book's first clip). Logged "book: plays when
  shown - from the word it was left at" / "from the start".
- TO SEE: a book read before - its word lit, the voice at once; a new
  book - its first narrated chapter, from its start; Back, open again -
  playing from where it stopped.

## Zip 23 (on top of zip 22): Now Playing - Control Centre's player; the book plays on in the background
NO PROJECT CHANGE (UIBackgroundModes is a key in ReaderTVOS-Info.plist,
merged as before; NowPlaying.swift is picked up by the synchronised
folder). Files: NEW ReaderTVOS/ReaderTVOS/NowPlaying.swift;
ReaderTVOS/ReaderTVOS-Info.plist, ReaderTVOS/ReaderTVOS/BookModel.swift,
AudioPlayer.swift, Version.swift (23); CLAUDE.md, README.md.
- Owner 20:27 "Continue with AppleTV" - step 5's last piece (as the
  iPad's lock screen, Epubunum zips 439 - 440).
- NowPlaying: MPRemoteCommandCenter's play / pause / togglePlayPause /
  nextTrack / previousTrack taken at the first play (logged "now
  playing: ... taken"), each logged and handed to BookModel.remote
  (next / previous = sentence(1 / -1), as the other readers);
  skipForward / skipBackward / seekForward / seekBackward /
  changePlaybackPosition OFF (a place in another chapter would need that
  chapter read first - the iPad's bar drag is not here). MPNowPlaying-
  InfoCenter: title, artist (the author), album = "Chapter i of N",
  duration (the audio file's, once known), elapsed, rate (0 paused),
  media type audio, the artwork from CoverStore's cover (made once a
  book, in a nonisolated function - MediaPlayer asks for the picture off
  the main queue). Cleared when the book closes.
- BookModel: told on every play / pause (playing's didSet), seek
  (startClip, with the clip's begin), speed, a chapter read on without a
  seek, and once when the file's length becomes known (tick); otherwise
  tvOS moves the place on by itself from the rate.
- playing's didSet also sets isIdleTimerDisabled = playing (or the link
  panel open): no screen saver over a read-along while it plays; paused
  or closed, tvOS's own timer again.
- UIBackgroundModes = audio: the book plays on after Home / the TV
  button (as the iPad: the Delphi reader's UIBackgroundModes=audio);
  Control Centre pauses or steps it.
- AudioPlayer: time (the player's current time) and duration (the item's,
  0 until known).
- TO SEE: play a book, hold the TV button - Control Centre's player with
  the title, chapter and cover, the place moving; its pause / play and
  the skip buttons (a sentence); Home while playing - the voice goes on,
  back in the app the page where the voice is; leave it playing 10+
  minutes - no screen saver; paused - the screen saver comes as usual.
  Not known until it runs: whether tvOS shows "next / previous track"
  buttons for a spoken-audio item, and the artwork closure under the
  main-actor default (a crash in MediaPlayer's queue = that).

## Zip 24 (on top of zip 23): Up from any cover reaches the library's buttons
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/LibraryView.swift,
Version.swift (24); CLAUDE.md.
- Owner 20:42: "The menu button at top can only be reached from the books
  to the right of the screen at the top. The left ones can't go UP to
  menu/Get Books" - the focus engine moves only to what lies above.
- The title row is a .focusSection(): focus moving into it from any
  side lands on its nearest button.
- TO SEE: from the top row's first cover, Up - Get books from BookManager
  (or Menu) takes the focus; Down - back to the covers.

## Zip 25 (on top of zip 24): Down from the buttons goes back to the cover it came from
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/LibraryView.swift,
Version.swift (25); CLAUDE.md.
- Owner 20:44: "When going up it should remember where Down was - going
  up from left most lands you on a book to the right".
- lastCover: the book id that had the focus last (onChange of the
  @FocusState; the Menu button not counted). The grid's ScrollView is a
  .focusSection() with .defaultFocus($focused, lastCover, priority:
  .userInitiated) - focus coming into it by the user goes to that cover.
- TO SEE: the top row's first cover, Up (a button), Down - the first cover
  again; the same from the third. Not known until it runs: whether
  .userInitiated default focus applies to a move into a focus section
  (else the next zip moves the focus by hand on Down from the buttons).

Last number used: 25
