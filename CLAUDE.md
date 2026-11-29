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

THE HISTORY of zips 01 - 25 is in `archive/CLAUDE.001` (moved in zip 30):
search it, never read it whole. Zip sections from 26 on go at the end of
THIS file; when it grows past ~60 KB, move the older ones to the archive
(the next part: archive/CLAUDE.002).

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
- NO UNZIP COMMANDS with a delivery (owner 2026-11-29 11:31: "I know
  how to unzip") - name the zip, what it goes on top of, nothing more.
- THE OWNER DOES NOT USE XCODE (21:07: "I never use XCode"): every step
  in Xcode is written click by click (which panel, which item, which tab,
  what to type), and a project setting that can be written into
  project.pbxproj is delivered in the zip instead (pulled first, only
  that setting changed) - zip 28.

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
- WHILE THE WORK IS ON THE APPLE TV, ONLY ReaderTVOS ZIPS (owner
  2026-11-29 11:39: "Don't send both every time - we're working on TVOS
  right now so I only need those. If anything changes in Manager then,
  OK but otherwise wait until end for epubunum claude/version updates").
  What Epubunum's notes must get is listed under "Owed to Epubunum"
  below and goes in ONE EpubUnum zip at the end of the TVOS work.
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

## The plan - where each step stands (2026-11-29 13:55)

1. DONE: the project, Version, the debug log, the library screen.
2. DONE: the link - Bonjour + /info watching, the link panel and
   pairing, BookManager's /books every 20 s, faint when away.
3. DONE: the book - the ZIP reader over /book blocks, the package,
   contents (nav / NCX), overlays, covers in the library.
4. DONE: the page - native layout, the line read in the middle, Word /
   Phrase / Sentence, All / Trailing, Highlight word, text size, the
   other readers' colours by the TV's appearance, notes shaded.
5. DONE: the sound - AVPlayer on /slice, straight through, speed with
   the pitch kept, Left / Right = a sentence, chapters from Contents,
   autoplay on opening, Now Playing / Control Centre, Play in the
   background (Off by default), the screen kept on while playing.
6. PARTLY: the library's menu (a book's: Select held; the library's:
   Menu) DONE; the Top Shelf's Continue reading DONE (not in the first
   plan). NOT DONE: copies in Caches, offers taken + /taken, Remove the
   copy on this device (waits for the owner's NEW Apple TV - the 2017
   box has ~1.2 GB free: with 1 GiB kept free a book never fits);
   LEARN TO READ (outstanding; owner 21:27: "less important than a
   properly functioning application").
7. DONE (zips 37 - 41, tested): the libraries - Select Library
   (BookManager / Public), Public's list from public.libunum.com, its
   books and audio read by HTTP ranges, a book known by its
   dc:identifier ("The public library").

## The project

- `ReaderTVOS/ReaderTVOS.xcodeproj` - project, targets ReaderTVOS (the
  app) and TopShelf (its Top Shelf extension, embedded; zip 26), scheme
  ReaderTVOS;
  bundle com.epubunum.reader (the iPhone / iPad app's: Universal
  Purchase); the owner's team; objectVersion 110, folder-synchronised.
- `ReaderTVOS/ReaderTVOS/` - the sources and Assets.xcassets (the app
  icon's three layers and the Top Shelf images, made by
  tools/make_tvos_icons.py - never by hand):
  - ReaderTVOSApp (the log's start, the link's start, the scene's
    changes), ContentView (the library; the link panel, Select Library
    or the library's menu over it), LibraryView, LinkPanelView;
  - the libraries (zip 37): Libraries (LibraryInfo; BookManager's and
    the directory - Public, its list's address), LibraryChooser (Select
    Library: LibraryChooserView with its own RemoteInput);
  - DebugLog (`debugLog(...)`, any thread), Version;
  - the link: LinkTypes (the constants, LinkPeer), BonjourFinder
    (NWBrowser), LinkWatcher (/info every 2 s), LinkServer (NWListener,
    the reader's HTTP side), LinkAnnouncer (UDP unicast), LinkSettings
    (UserDefaults: linkId, linkTokens), LinkModel (@Observable, shared:
    what the screens read);
  - the books: StreamLibrary (@Observable, shared: each paired
    BookManager's /books, kept in UserDefaults "streamLists", reachable
    or not; the web libraries' library.json, kept in "webLists", asked
    for only while shown (look / lookShown); StreamBook (url for a web
    book), StreamList, LibraryEntry (library, isWeb); `entries` = the
    library shown, `allEntries` every library's (the Top Shelf);
    source(for:) = a RemoteFile), LibraryCover;
  - the book: RemoteFile (RandomAccessSource: /book blocks of 512 KiB,
    32 kept - or a web book's same blocks by HTTP Range, init(url:size:);
    LinkDevice.name for any thread), RangeAudio (zip 37: a web book's
    audio for AVPlayer - epubunum-range:// addresses, an
    AVAssetResourceLoaderDelegate reading 512 KiB ranges at the audio's
    offset in the book, on its own queue; RangeAudioJob), ZipArchive (the directory,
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
    AudioPlayer (AVPlayer on /slice or a RangeAudio address, the pitch
    kept, the time 20 times a second), BookModel (@Observable, shared: the open book, its chapters
    (document + overlay), the one shown, its blocks and clips, the cursor,
    the lit id, playing; the chapter kept in UserDefaults "places"),
    BookView (the page, BlockText with the amber highlight), RemoteInput
    (the remote's presses through UIKit: PressView, focusable, a held Up /
    Down repeats), BookContents (nav / NCX -> TocEntry), PageMenu (the
    page's menu on Select, driven by the page's presses; PageMenuView),
    NowPlaying (MPNowPlayingInfoCenter / MPRemoteCommandCenter: Control
    Centre's player; the book's remote(_:) does the commands),
    ReaderSettings (@Observable, shared: speed, text size, highlight, its
    type and word, the library's order, the library chosen (shownLibrary)
    in UserDefaults "settings";
    HighlightUnit, LibrarySort), MenuPanel (MenuRow and MenuPanel: the
    menus' look, shared), LibraryMenu (the library's menu; LibraryMenuView
    with its own RemoteInput), TopShelf (the app's side of the Top Shelf:
    the books opened last written to the App Group, epubunum-tv://
    addresses opened), PrivacyInfo.xcprivacy, LaunchScreen.storyboard;
  - BookModel also: "placeIds" (the word), "opened" (the Recent order),
    playInBackground in "settings" (ReaderSettings).
- `ReaderTVOS/TopShelf/` - the TopShelf extension: ContentProvider.swift
  (Continue reading), Info.plist, TopShelf.entitlements (the App Group).
- ReaderTVOS/ReaderTVOS/ReaderTVOS.entitlements - the App Group
  group.com.epubunum.reader.
- ReaderTVOS.xcodeproj/xcshareddata/xcschemes - the schemes ReaderTVOS
  (the one to run) and TopShelf (only to debug the extension: Xcode asks
  which app hosts it - Top Shelf), shared since the push e61a738.
- Info.plist is GENERATED (GENERATE_INFOPLIST_FILE, INFOPLIST_KEY_*
  settings) AND merged with `ReaderTVOS/ReaderTVOS-Info.plist` - the
  target's INFOPLIST_FILE = "ReaderTVOS-Info.plist" (in project.pbxproj
  since zip 28: zip 03's step had never been made, so until zip 28 NONE
  of the file's keys reached the app). SINCE THE PUSH 8871974 the keys
  are in TWO places - Xcode moved some into the target's build settings
  when the owner archived (2026-11-29): IN THE FILE CFBundleURLTypes
  (epubunum-tv), NSBonjourServices, UIBackgroundModes (audio),
  NSAppTransportSecurity / NSAllowsLocalNetworking; AS INFOPLIST_KEY_*
  SETTINGS (project.pbxproj, the ReaderTVOS target, Debug and Release)
  CFBundleDisplayName (epubunum), ITSAppUsesNonExemptEncryption (NO),
  NSLocalNetworkUsageDescription, UILaunchStoryboardName (LaunchScreen),
  UIRequiredDeviceCapabilities (arm64), and Xcode's UILaunchScreen_
  Generation / UIUserInterfaceStyle. A key is changed WHERE IT IS NOW -
  never added to the other place too (look in both first). The
  TopShelf's own keys: TopShelf/Info.plist (NSExtension,
  UIRequiredDeviceCapabilities arm64). The file is
  beside the project, NOT in the synchronised source folder (there Xcode
  would copy it as a resource and clash with the generated one).

- `public/library.json` (zip 37) - the Public library's list as the
  owner uploads it to the bucket librivox-library (served at
  https://public.libunum.com/library.json). Belongs in Epubunum's web/
  later (owed).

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
- UIRequiredDeviceCapabilities = arm64 for both targets (zip 43; the
  app's now an INFOPLIST_KEY_ setting - "Info.plist is GENERATED" above):
  the first upload (14:17) was refused - "Invalid Bundle. Your binary,
  'com.epubunum.reader.TopShelf', has a 64-bit architecture slice, so
  you must include the "arm64" value for the UIRequiredDeviceCapabilities
  key"; Xcode's templates did not write it.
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
- THE RECORD EXISTS (seen 2026-11-29 14:07): "epubunum reader", Apple ID
  6840623273, bundle com.epubunum.reader, SKU com.epubunum.reader, tvOS
  1.0 Prepare for Submission; iOS goes in it later (its Add Platform -
  owner 14:02: not macOS: the Mac reader's bundle id is "EpubReader",
  the Mac App Store needs the App Sandbox, desktops go to Steam). The
  store page's version (1.0) must equal the build's before a submission.
  The app is FREE (owner 13:54). OPEN, THE OWNER'S: App Review sees an empty library
  without BookManager (the review notes say so, a video; or a public-
  domain read-along book in the app - not decided); Back in the library
  (Apple expects the Home screen).

## The Top Shelf (zip 26)

- THE TARGET (the owner's, push 7ae04cd): TopShelf - a TV Top Shelf
  Extension, bundle com.epubunum.reader.TopShelf, tvOS 26.6, Swift 5,
  approachable concurrency but NOT the main-actor default (Xcode's
  template), its own folder ReaderTVOS/TopShelf (synchronised: Info.plist
  excepted) with ContentProvider.swift, Info.plist
  (com.apple.tv-top-shelf, $(PRODUCT_MODULE_NAME).ContentProvider) and
  TopShelf.entitlements; embedded in the app (Embed Foundation
  Extensions). BOTH targets: the App Group group.com.epubunum.reader
  (ReaderTVOS/ReaderTVOS/ReaderTVOS.entitlements, TopShelf.entitlements;
  REGISTER_APP_GROUPS).
- AT EACH UPLOAD the extension's Version and Build (its General tab)
  must be the app's - App Store Connect refuses an extension whose
  CFBundleVersion / CFBundleShortVersionString differ.
- THE APP writes (TopShelf.swift, at its start and whenever a book opens
  or closes) the 10 books opened last (UserDefaults "opened" in the
  library's entries) to the group's Library/Caches/TopShelf: recent.json
  ({"books": [{id, title, author, cover}]}) and copies of their covers
  (CoverStore's files, by the same hashed names); only when the list
  changed: TVTopShelfContentProvider.topShelfContentDidChange(). The
  extension's ShelfBook / ShelfList read the same keys - KEEP THEM ALIKE.
- THE EXTENSION: one section "Continue reading", poster items (the cover
  for 1x and 2x), displayAction and playAction =
  epubunum-tv://open?book=<name> (URLComponents' query). The app:
  CFBundleURLTypes epubunum-tv (ReaderTVOS-Info.plist); ContentView's
  onOpenURL = TopShelf.handle - the book kept as pending until its
  BookManager answers (tryOpen on every library change), then the menu /
  link panel closed, the open book closed, that book opened (and plays).

## The public library (planned - owner 19:32 - 19:46; the reader's side zip 37)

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
  DNS takes time) - libunum.com, below. Owner 2026-11-29 11:04: the
  library belongs to "a properly working app". The reader reads the
  files by HTTP byte ranges (the /book blocks and the audio's slice)
  straight from R2 - no token, no pairing, read-only. HTTPS only (ATS allows plain http on the local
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
- A DIRECTORY OF LIBRARIES (owner 2026-11-29 11:50): "publishers may be
  interested in Steaming their own titles so some flexability is
  required especially as publishers may require DRM. This means that we
  will potentially end up with a directory of libraries in reader ...
  the libraries directory currently has one entry - public - so we'll
  need reader to include a list of libraries along with their
  descriptions. As I said, there's only one ATM - no list just an option
  for now. The Get Books from BookManager should probably become 'Select
  Library' with Public being one option and BookManager the other
  (default to BookManager though if it's connected for now)". DONE in
  zip 37: Libraries.directory (built in, one entry: id, name, about,
  listURL) - later read from the web; Select Library (LibraryChooser)
  replaces Get books from BookManager everywhere; the choice kept
  (ReaderSettings.library); none chosen = BookManager when a pairing is
  kept, else Public (a new install and App Review see Public). A
  publisher's DRM is the lending library's open policy question
  (Epubunum's CLAUDE.md) - the reader refuses protected books today.
- THE LIST (zip 37), what the reader needs of /books and no more:
  {"library":1,"name":"Public","books":[{"path":"a-scandal-in-bohemia.epub"},
  {"path":"a-christmas-carol.epub"}]} (sizes left out since zip 38 - the
  books are being re-made, a stale size breaks the ZIP's reading) - path a name
  beside the list (or an https address of its own); size optional (a
  book with none is asked a 1-byte range once, its size from
  Content-Range; unavailable when that fails). Title, author and cover
  come from the book itself, as for BookManager's. Asked for only while
  its library is shown (or a Top Shelf book is one of its) - nothing is
  asked of the web for a user who never chooses it; again every minute
  until it comes; kept in UserDefaults "webLists"; a book's name
  library://public/PATH.
- THE AUDIO (zip 37): no /slice on R2, so AVPlayer is given
  epubunum-range://audio?url=..&offset=..&length=..&type=.. and
  RangeAudio (AVAssetResourceLoaderDelegate) answers its requests with
  512 KiB ranges of the book at the audio's offset (one R2 read each,
  ~65 s of 64 kbps audio). contentType from the media type (m4a ->
  com.apple.m4a-audio).
- THE ADDRESS (zip 35): https://public.libunum.com - libunum.com
  registered at Cloudflare (2026-11-29, $11.17 a year; "public" because
  the books are open), connected as the bucket's custom domain (R2 > the
  bucket > Settings > Custom Domains > Add: R2 makes the DNS record
  itself; Continue stays grey until the page is reloaded after the
  domain turns Active), minimum TLS 1.2 (ATS needs 1.2; 1.3 would shut
  out Windows 10's WinHTTP and Fire OS on Android 9). The owner's curl
  11:24: 206, Content-Range bytes 0-99/27390563, application/epub+zip,
  LHR, cf-cache-status DYNAMIC (Cloudflare does not cache .epub by
  default - every read goes to R2; a Cache Rule later if reads grow):
    curl -s -r 0-99 -D - -o /dev/null https://public.libunum.com/a-scandal-in-bohemia.epub
  The r2.dev address below is DISABLED (owner 11:31) - public.libunum.com
  is the only address. library.json: IN THE BUCKET FOR TESTING (owner
  11:50: "For testing it can go in the bucket") -
  https://public.libunum.com/library.json, this repository's
  public/library.json. Where it lives for real (a PHP list with the
  counts by country, or the bucket with Cloudflare's own analytics by
  country - nothing kept by us) is still the owner's to say.
- THE TEST BUCKET (owner 2026-11-29 10:33 - history: its r2.dev
  address was DISABLED 11:31; public.libunum.com above replaces it):
  https://pub-a791ad073ab84a85b9a89366c0f43293.r2.dev - a-christmas-carol.epub
  (91.89 MB: Kyle M.'s LibriVox reading, 3 h 11 min, 64 kbps - the Long
  benchmark's) and a-scandal-in-bohemia.epub (27.39 MB), both the
  read-along EPUBs EpubBuilder made, application/epub+zip. Not reachable
  from a session's shell (its network allowlist) - the owner tests:
    curl -s -r 0-99 -D - -o NUL https://pub-a791ad073ab84a85b9a89366c0f43293.r2.dev/a-scandal-in-bohemia.epub
  (206 Partial Content and Content-Range = byte ranges served) - RUN
  2026-11-29 10:37 from the owner's Mac: 206, Content-Range bytes
  0-99/27390563, Accept-Ranges bytes, application/epub+zip, served from
  LHR - R2 serves byte ranges as the readers need. (On the Mac the
  command's `-o NUL` writes a file NUL: use `-o /dev/null` there.) The
  Christmas Carol EPUB is Project Gutenberg #46's text: the Gutenberg
  licence / name question below before the library is public.
- COSTS worked out (2026-11-29): LibriVox 64 kbps = ~28 MB an hour; a
  novel of ~8 h ~230 MB; 100 such books ~23 GB = ~$0.20 a month on R2
  (10 GB free, then $0.015 / GB-month; reads 10 M a month free, ~100 -
  300 reads an hour of listening; egress free; a whole-file download =
  one read) + the domain $11.17 a year.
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

## Rules learnt (from the zips - keep)

- THE SOUND PLAYS STRAIGHT THROUGH within one audio file; the highlight
  follows the time (the last clip begun is lit). Sought ONLY on Play, a
  move by hand, a clip in another file, or one earlier in the file
  (zip 13: seeking across the gaps cut words in half). A chapter's end:
  the sound plays on and the next chapter is read without a seek.
- BlockText (drawing) and LineMeasure (the centring's TextKit layout) set
  text from BlockStyle ONLY - a change to how a block is drawn goes there
  (zip 16).
- SwiftUI's onChange sees changes, never a view's first value: anything
  that must happen when a view appears with its state already set needs
  onAppear too (zip 16: the book opened at the chapter's start).
- A BLOCK IS GIVEN THE HIGHLIGHT ONLY WHEN IT IS IN IT (zip 39):
  BookView passes lit / around to the blocks BookModel.blocksLit() names
  and "" / [] to the rest, BlockText is Equatable (.equatable()), so a
  new word redraws one or two blocks, not the chapter. A Gutenberg book
  can be ONE chapter (A Christmas Carol: 659 paragraphs, 26,011 clips) -
  every word redrew all of it on the 2017 box: "very jerky sync".
- A BOOK'S IDENTITY IS ITS dc:identifier (zip 41): "id:" + it once the
  package is read (CoverStore's titles, the open itself), else its name.
  The place ("places", "placeIds") and Recent ("opened") are kept under
  it, "openedCopy" says which copy was opened last (the Top Shelf opens
  that one). Covers and titles stay per copy (by name). Never key what
  belongs to the BOOK by its name again.
- THE UNIT'S GAPS: everything between the unit's first and last piece in
  a block is lit (zip 39) - never test a gap by "no id": Gutenberg's
  chapter <div id=...> puts an id on every space ("a black space between
  words").
- Views keyed by ids that repeat across content (the blocks 0, 1, 2 ... of
  every chapter) are kept by SwiftUI, and onGeometryChange reports only
  changes: the column takes .id(chapter) (zip 32).
- Focus on tvOS moves only to what lies in the direction pressed: a row
  of buttons off to one side is a .focusSection(); a region that should
  give the focus back where it was takes .defaultFocus(..., priority:
  .userInitiated) with the last focused id kept (zips 24 - 25).
- A key in ReaderTVOS-Info.plist reaches the app only through the
  target's INFOPLIST_FILE (zip 28) - check project.pbxproj when a key
  seems to do nothing.
- A closure MediaPlayer (or any framework) calls off the main queue is
  made in a nonisolated function (NowPlaying.makeArtwork - zip 23): under
  the main-actor default a closure formed on the main actor is isolated
  to it.
- The TopShelf extension's Version / Build = the app's at every upload;
  its ShelfBook / ShelfList and the app's TopShelfBook / TopShelfList
  read and write the same JSON keys (zip 26).
- Learnt about the 2017 box (AppleTV6,2, tvOS 26.6.1): ~1.2 - 1.4 GB
  free of 31.8 GB; the screen 900 pt high in the page's scroll view
  (insets 60 at the top while Control Centre is over the app); no Local
  Network question.

## Where it stands (2026-11-29 13:55, end of session 21 - THE TVOS WORK PAUSED)

- Owner 13:55: "That's the end of TVOS for now - unless there is
  something I've forgotten. Everything has been tested (just not
  thoroughly)". Session 21 = zips 35 - 42: the library's domain
  (public.libunum.com), Select Library and the Public library streamed
  (37), re-made books read again (38), the sentence's spaces and Carol's
  jerky sync (39), held Up (40), a book known by its dc:identifier (41),
  this handover (42).
- THE REPOSITORY: the owner's push 8871974 "Apple Connect submission
  #1" = zips to 43, every file as delivered (checked 2026-11-29 14:26),
  except project.pbxproj / ReaderTVOS-Info.plist where Xcode moved
  keys (above) and set the versions - the push is right. Zip 44 (notes)
  on top of it; PULL FIRST.
- WORKS on the owner's Apple TV 4K (2017): BookManager (Bonjour,
  pairing, the streamed library with covers), the Public library
  streamed from public.libunum.com (list 0.6 s, books open in ~0.5 s,
  the audio by ranges), reading with the sound and the highlight, the
  menus, Select Library, Control Centre, the Top Shelf. Zips 40 - 41
  tested "just not thoroughly".
- THE OWNER'S DECISIONS (13:54): the app is FREE; library.json will come
  from library.epubunum.com for real (the Plesk PHP with the counts by
  country - Libraries.directory's listURL changes then; the list gives
  each book's full https://public.libunum.com/... address, which the
  reader takes); the owner knows how to archive - no archive steps.
- UPLOADED TO APP STORE CONNECT (owner 14:24: "TVOS uploadeed - wait for
  email"): Version 0.0.43, Build 43 (MARKETING_VERSION /
  CURRENT_PROJECT_VERSION on both targets in the push 8871974) - the
  next upload needs Build 44 or more. Then: TestFlight > Internal
  Testing - a group, the owner in it, the build added; TestFlight on the
  Apple TV.
  ITSAppUsesNonExemptEncryption = NO still holds (the public library's
  HTTPS is URLSession's - exempt); if App Store Connect asks anyway
  (CryptoKit is linked - CoverStore's SHA256 of a cover's name): "uses
  encryption: yes, exempt: yes".
- NOT BUILT on the newer Apple TV yet.
- SINCE (2026-11-29 18:11 - 19:12, Epubunum's session 22 - the iOS
  reader): Epubunum zips 471 - 474 gave the Delphi reader on the iPad
  what this reader has (Select library, the Public library streamed, its
  audio by a local /slice) and two things this reader does not read yet:
  "downloadable" / "streamable" in the lists, and Download book - see
  "Owed from Epubunum's session 22" below. THE OWNER EDITED PUBLIC'S
  library.json (19:04 - every LibriVox book "downloadable":"always",
  "streamable":true). Nothing here changed: this reader ignores the two
  fields, and with always / true for every book it behaves as before.
  Owner 19:12: this notes zip "will be pushed but no other action taken
  yet".

## Next, in this order (when the TVOS work resumes)

1. Whatever the owner finds wrong in what is built - the log first.
2. Before external TestFlight / the App Store, the owner's: the App
   Store Connect record (one free app with the iPhone / iPad, bundle
   com.epubunum.reader); Back at the library (Apple expects the Home
   screen; Epubunum's TV rule keeps the app); a privacy policy URL on
   www.epubunum.com (nothing kept per person - the public library's
   counts by country); the public books' rights (Carol is Project
   Gutenberg #46: its licence whole, or every mention of Gutenberg
   out); library.json on library.epubunum.com (Epubunum's web/ - then
   Libraries.directory's address here).
3. On the new Apple TV: copies in Caches (StreamCacheBook as the Delphi
   reader's uStreamBook: room = (free + copies - 1 GiB) / 2, least used
   deleted first; the audio of a copy given to AVPlayer from the file),
   offers taken + POST /taken, Remove the copy on this device (a row in
   the book's menu); the 2017 box stays the oldest-tvOS test.
4. Learn to read (the other readers': the unit lit, Play says it and
   stops, Left / Right step a unit, Select on a word says it - Epubunum's
   uMain LearnStep / SayWords / UnitStart).
5. The directory of libraries read from the web when a second library
   (a publisher's) comes.
6. "downloadable" / "streamable" (below, "Owed from Epubunum's session
   22") - small, and before any list carries a book not streamable.

## Owed to Epubunum - DELIVERED as EpubUnum zip 469 (2026-11-29, the end of the TVOS work)

- notes/Link-protocol.md: the web libraries beside BookManager's -
  library.json's form (THE LIST above), books read by HTTP Range, the
  audio's ranges at its offset, Select Library and the default.
- CLAUDE.md: Select Library and the directory of libraries (owner
  11:50) for the Delphi readers; the library's address public.libunum.com
  is in it already (zips 467 - 468); the rule "only ReaderTVOS zips
  while the work is on the Apple TV".
- library.epubunum.com (owner 13:54: library.json "will eventually come
  from library.epubunum.com"): a Plesk PHP site in web/ - the list +
  counts by country, nothing per person - the next piece of work, not
  this notes zip; public/library.json is its seed.
- The lending library's note: the Apple TV keys a book by its
  dc:identifier since zip 41 (places, Recent, the Top Shelf); the Delphi
  readers still key by file name (RecentIndexOf, the index's / covers'
  MD5 of the name) - the same change is theirs to make.
- demos/common/uVersion.pas: that zip's number.

## Zip 26 (on top of the push 7ae04cd): the Top Shelf - "Continue reading"
PROJECT CHANGE: ReaderTVOS/ReaderTVOS.xcodeproj - in Xcode, the TARGET
ReaderTVOS (not TopShelf) > Build Settings > All > search "Info.plist
File" > set it to `ReaderTVOS-Info.plist` (Debug and Release). It was
never set: zip 03's step is not in any push, so ReaderTVOS-Info.plist's
keys (NSBonjourServices, the local network text, ATS's local networking,
the launch storyboard, the encryption answer, the name epubunum,
background audio, and now the Top Shelf's address) never reached the
app. Files: NEW ReaderTVOS/ReaderTVOS/TopShelf.swift;
ReaderTVOS/TopShelf/ContentProvider.swift (the template's replaced),
ReaderTVOS/ReaderTVOS-Info.plist (CFBundleURLTypes epubunum-tv),
ReaderTVOS/ReaderTVOS/ContentView.swift, CoverStore.swift (coverFile no
longer private), Version.swift (26); CLAUDE.md, README.md.
- Owner 20:39: "Some apps show highlights at the top of the screen,
  Maybe we show recently active books?"; 20:55 the target and App Group
  made and pushed.
- See "The Top Shelf" above.
- TO SEE, the setting made: the Home screen's name "epubunum"; the
  launch screen navy with the logo; Home while playing - the voice goes
  on (background audio). Then: open a book, Back, Home, move to the app's
  icon in the top row - "Continue reading" with that book first; choose
  it - the app opens at it and plays; the log "top shelf: N book(s) in
  Continue reading", "top shelf: chosen - ...". Not known until it runs:
  how soon tvOS asks the extension again after the app's call (it
  decides), and the posters from file addresses in the group's folder.

## Zip 27 (on top of zip 26): a new install highlights the sentence
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/ReaderSettings.swift,
Version.swift (27); CLAUDE.md.
- Owner 21:02: "Make the default reading mode for new installs Highlight
  = Sentence + Highlight Type = All + Highlight Word = On. Do this across
  all platforms" - Epubunum zip 462 for the others.
- ReaderSettings.highlight starts as .sentence (highlightTrailing false =
  All and highlightWord true = On were the defaults already). "settings"
  in UserDefaults is written at the first change of any setting and then
  holds the highlight, so an Apple TV whose settings were ever changed
  keeps its own choice; one never changed (no "settings") now reads with
  the sentence.
- TO SEE: the app deleted and installed again - a book's sentence lit
  blue with the word over it; the menu: Highlight Sentence, type All,
  word On.

## Zip 28 (on top of zip 27): the app's Info.plist File setting in the project itself
PROJECT CHANGE - DELIVERED IN THE ZIP: ReaderTVOS/ReaderTVOS.xcodeproj/
project.pbxproj (the push 7ae04cd's, with one line added to the
ReaderTVOS target's Debug and Release: INFOPLIST_FILE =
"ReaderTVOS-Info.plist"; nothing else). Close Xcode before unzipping.
Files: ReaderTVOS/ReaderTVOS.xcodeproj/project.pbxproj,
ReaderTVOS/ReaderTVOS/Version.swift (28); CLAUDE.md.
- Owner 21:11: "When I click the Continue reading it doesn't launch -
  wasn't sure about info.plist either". The shelf itself showed (the
  extension and the App Group work); the address it opens
  (epubunum-tv://) is declared only in ReaderTVOS-Info.plist, which the
  app never had (zips 03 / 26's step).
- With it: CFBundleURLTypes (the Top Shelf opens the app), the name
  epubunum, UIBackgroundModes audio, the navy launch storyboard,
  ITSAppUsesNonExemptEncryption, NSBonjourServices, the local network
  text, NSAllowsLocalNetworking - all from ReaderTVOS-Info.plist, merged
  with Xcode's generated keys.
- TO SEE: the Home screen's name "epubunum" (tvOS may keep the old name
  until the app is deleted and installed again - do that if not); the
  launch screen navy; Continue reading - a book chosen opens the app at
  it, playing; the log "top shelf: chosen - ...". Not known until it
  builds: the hand-written launch storyboard, used for the first time.

## Zip 29 (on top of zip 28): Play in the background - a menu row, Off at first
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/ReaderSettings.swift,
PageMenu.swift, LibraryMenu.swift, BookModel.swift, ReaderTVOSApp.swift,
Version.swift (29); CLAUDE.md, README.md.
- Owner 21:18: "I'm not sure we want it to keep playing when not in app
  - could be a menu option with default off" (zip 28 made zip 23's
  UIBackgroundModes audio real for the first time).
- ReaderSettings.playInBackground (false; "playInBackground" in
  "settings"). A row "Play in the background" On / Off in the page's menu
  (after Highlight word) and the library's (after Speed); Left / Right or
  Select toggle it.
- The scene going to .background (Home, the TV button - not Control
  Centre, which only makes it inactive): BookModel.appLeft pauses a book
  that plays unless the row is On ("sound: paused - the app was left
  (Play in the background is Off)"); coming back it stays paused (Play
  goes on from the word). UIBackgroundModes stays, so On works.
- The iPad (Epubunum) plays on when locked or left, as before: its lock
  screen is the point there - not changed.
- TO SEE: a book playing, Home - silence; back in the app - paused at the
  word; Play in the background On, Home - the voice goes on; Control
  Centre over the app either way - plays on.

## Zip 30 (on top of zip 29): notes only - session 20's handover
NO PROJECT CHANGE. Files: CLAUDE.md, NEW archive/CLAUDE.001,
ReaderTVOS/ReaderTVOS/Version.swift (30).
- Owner 21:27: "do the handovers and we'll check them for completeness.
  Learn to read is outstanding but that's less important than a properly
  functioning application".
- The plan's state, "Rules learnt" (from zips 13, 16, 23 - 28), "Where it
  stands" and "Next" written again; the Info.plist paragraph says what
  zip 28 found; the sections of zips 01 - 25 moved to archive/CLAUDE.001.

## Zip 31 (on top of the push e61a738): the README brought up to date
NO PROJECT CHANGE. Files: README.md, CLAUDE.md,
ReaderTVOS/ReaderTVOS/Version.swift (31).
- Owner 21:33 "pull + check both": the push e61a738 = zips 01 - 30 (all
  as delivered) + the two shared schemes. The README lacked: the TopShelf
  target and which scheme to run, the TopShelf folder, the Info.plist
  file's keys, Play in the background in both menus, the new install's
  Sentence / All / On, the log's devicectl command - added. "Where it
  stands" says the push.

## Zip 32 (on top of the push 41746b1): a new chapter shown from its top at once
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookView.swift,
Version.swift (32); CLAUDE.md.
- Owner 22:39: "When at the end of a chapter the text highlights to the
  end then switches to the next chapter. The displayed page is, however,
  positioned at the very end of the next chapter until audio starts when
  it quickly corrects itself. It should ... display the very start of the
  next chapter with audio coming in and highlighting a word either at the
  start or very near the start".
- Causes (the code; the device not said - asked): (1) the ScrollView kept
  the chapter before's offset (its end), clamped to the new chapter's
  end; (2) the blocks' ids are 0, 1, 2 ... in every chapter, so SwiftUI
  kept the same views and onGeometryChange reported only frames that
  CHANGED - a block placed exactly as before (a heading at the top)
  never reported, placed() had emptied the frames for the new chapter,
  and centre() waited (pending) until a word lit in another block.
- Now: the column's VStack has .id(chapter) (new views, every frame
  reported); onChange(of: chapter) sets position = ScrollPosition(edge:
  .top) at once (logged "page: chapter N shown from its top"), then
  centres as before (nothing lit = the cursor's block, 0 = the top).
- RULE: views keyed by ids that repeat across content (blocks 0, 1, 2 in
  every chapter) keep their geometry observers - give the container the
  content's own id.
- TO SEE: let a chapter play to its end - the next chapter's top shows at
  once, its first words lit as the voice reaches them; the log "page:
  chapter N shown from its top".

## Zip 33 (on top of zip 32): notes only - the public library's test bucket
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(33).
- 2026-11-29 10:15 - 10:36: R2's costs broken down (100 books); the
  owner's A Christmas Carol EPUB is 90 MB = 64 kbps; both reference books
  uploaded to the R2 bucket librivox-library, public at its r2.dev
  address - in "The public library" above.

## Zip 34 (on top of the push 1004f43, with zip 33's notes): notes only - the bucket's range test passed; the handover again
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(34).
- Owner 10:38: the curl range test from the Mac - 206 Partial Content,
  Content-Range bytes 0-99/27390563 (recorded above); 10:40 "Do notes
  now as it's new session time" - "Where it stands" (the push 41746b1,
  zips 32 - 34 on top) and Next item 4 (the public library's first
  steps) written again.

## Zip 35 (on top of the push 35ac29c): notes only - the library's address, public.libunum.com
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(35).
- Owner 11:04 - 11:24: the public library belongs to "a properly working
  app"; libunum.com registered at Cloudflare, the bucket connected as
  public.libunum.com (TLS 1.2 minimum), byte ranges confirmed by curl -
  "The public library" above; Epubunum zip 467 the same.

## Zip 36 (on top of zip 35): notes only - r2.dev disabled; no unzip commands
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(36).
- Owner 11:31: "I know how to unzip" (a standing rule now, "Working with
  the owner"); "I've already disabled the r2.dev" - "The public library"
  says so.

## Zip 37 (on top of zip 36): Select Library - BookManager or Public, Public's books streamed from public.libunum.com
NO PROJECT CHANGE (three new .swift files in the synchronised folder:
Libraries, LibraryChooser, RangeAudio). Files: ReaderTVOS/ReaderTVOS/
Libraries.swift (NEW), LibraryChooser.swift (NEW), RangeAudio.swift
(NEW), StreamLibrary.swift, RemoteFile.swift, AudioPlayer.swift,
BookModel.swift, LibraryView.swift, LibraryMenu.swift, ContentView.swift,
TopShelf.swift, ReaderSettings.swift, LinkModel.swift, LinkPanelView.swift
(comments), Version.swift (37); public/library.json (NEW - for the
bucket); README.md, CLAUDE.md.
- Owner 11:39 - 11:50: "next we want to try streaming from public";
  library.json in the bucket for testing; the directory of libraries and
  Select Library (above, "The public library").
- THE OWNER UPLOADS public/library.json to the bucket librivox-library
  (R2 > the bucket > Objects > Upload), as library.json at its top.
- TO SEE: a library with no choice made and a pairing kept shows
  BookManager's books as before, its title "BookManager - N books
  available". Select Library (top right, or either menu) - BookManager
  "Shown", Public, the description under them; Public - the title
  "Public - ...", a spinner, then two books, their covers read from the
  web (log: "stream: the Public library's list asked for - ...",
  "stream: a-christmas-carol.epub - its size asked: N bytes", "stream:
  the Public library has 2 book(s)", "cover: ... (N call(s), ...)").
  Open A Scandal in Bohemia: it reads and plays (log "book: opening ...
  from public.libunum.com", "sound: ... - played from
  public.libunum.com (epubunum-range://...)", "sound: the audio read
  from public.libunum.com by ranges - the first piece came"); Left /
  Right step sentences, seeks work, Speed changes. Select Library >
  BookManager - its books again (the link panel only when no paired
  BookManager is on the network). The Top Shelf's Continue reading with
  a Public book opens it.
- NOT KNOWN UNTIL IT RUNS: AVPlayer through the resource loader (the
  contentType com.apple.m4a-audio, seeking, stalls between 512 KiB
  pieces - the log says "a piece of the audio not read" if one fails);
  how quickly the first page comes over the internet (the ZIP's
  directory and a chapter: a few 512 KiB blocks); Swift's warnings on
  the new files (none known - the loader is nonisolated, its state on
  its own queue).

## Zip 38 (on top of zip 37): a re-made book's title and cover read again; library.json without sizes
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/CoverStore.swift,
TopShelf.swift, Version.swift (38); public/library.json; CLAUDE.md.
- Owner 12:21: zip 37 streams from public.libunum.com; the books "show
  differently" - older EpubBuilder output, to be re-made and uploaded
  under the same names.
- A re-made book keeps its name, so the title, author and cover read
  before were kept (CoverStore read a book once). Now BookMeta keeps the
  size the book had when read; a book listed with another size is read
  again, and a cover it no longer has is removed. Titles read before
  this zip have no size: every book is read again once (a few blocks
  each). The Top Shelf's copy of a cover is replaced when it differs.
- public/library.json without sizes: the reader asks each book its size
  (a 1-byte range) - a size written by hand goes stale when a book is
  re-made, and a wrong size breaks the ZIP's reading. UPLOAD IT AGAIN.
- TO SEE: after the re-made books and this library.json are uploaded,
  the Public library shows their new titles and covers (log "cover: ...
  " for each, once); BookManager's books are each read once again on the
  first run of this build, then not.

## Zip 39 (on top of zip 38): the spaces in the lit sentence; the page redraws only the lit blocks
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookView.swift,
BookModel.swift, Version.swift (39); CLAUDE.md.
- Owner 13:20, the two LibriVox test books sent (audio stripped):
  "Scandal has a black space between words. Carol has very jerky sync
  (plus a few black spaces but not as bad)".
- The black spaces: BlockText lit a gap between two words of the unit
  only when it had NO id - Project Gutenberg's books wrap each chapter
  in <div class="chapter" id="pgepubid...">, so every space carried that
  id and stayed the page's colour (dark) between the lit words. Now
  everything from the unit's first piece to its last in the block is
  lit. The books are not at fault (valid EPUB; how the Delphi readers
  draw these gaps not checked).
- The jerky sync: Carol's text is one XHTML (904 KB, 659 paragraphs,
  26,011 clips in one SMIL) - each new word gave every BlockText a new
  lit id, so SwiftUI drew all 659 again, three or four times a second.
  Now only the blocks with the word or its unit get them (blocksLit) and
  BlockText is Equatable. Its clips themselves are sound (none backwards,
  overlapping or empty; 443 gaps over 1 s).
- TO SEE: Scandal and Carol in Sentence mode - the sentence one band
  with no dark spaces, the word over it; Carol's highlight keeps time
  with the voice as Scandal's does. The log is unchanged.
- NOT KNOWN UNTIL IT RUNS: whether drawing was all of Carol's jerkiness
  (the page's centring measures the lit block's line with TextKit at
  each new line - cached per chapter; opening Carol parses 904 KB once).

## Zip 40 (on top of zip 39): a held Up / Down over blocks with no clip does not start the sound again
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookModel.swift,
Version.swift (40); CLAUDE.md.
- Owner 13:40, a public library run's log (EpubReader-debug.log): the
  public library works - list 0.6 s with both sizes asked, covers 0.5 /
  0.7 s, books open in 0.4 / 0.5 s, the audio's first piece ~0.2 s
  after Play, no piece failed; the re-made Scandal is 27,390,464 bytes
  (the old list's 27,390,563 would have broken it). 13:42 "both - get it
  over": this zip and zip 41.
- The log (13:29:32, BookManager's Scandal): a held Up at chapter 3's
  top logged "playing from clip 1" eight times, 0.12 s apart - each
  repeat moved the cursor onto another block with no clip (the heading,
  the blocks before the first clip) and play() started clip 1 again.
  Now move() starts the sound only when the clip it would start at
  (startIndex, play()'s choice) is not the one lit.
- TO SEE: playing, hold Up into a chapter's heading - the voice goes on
  (no restart), the log has one "playing from clip 1", not a string.

## Zip 41 (on top of zip 40): a book is known by its dc:identifier - one place for both copies
NO PROJECT CHANGE. Files: ReaderTVOS/ReaderTVOS/BookModel.swift,
LibraryView.swift, TopShelf.swift, Version.swift (41); CLAUDE.md.
- Owner 13:40 log: Public's A Christmas Carol opened "from the start"
  while BookManager's opened "from the word it was left at", and the Top
  Shelf showed 5 books - the place and the Recent time were kept by the
  book's NAME (bookmanager://.../a_christmas_carol.epub and
  library://public/a-christmas-carol.epub are two names). 13:42 "both -
  get it over".
- Now BookModel.identity(of:) = "id:" + the package's dc:identifier
  (http://www.gutenberg.org/46 for Carol, .../1661#a-scandal-in-bohemia
  for Scandal), else the name. open() notes the time under it (the
  library's titles know it once the cover was read) and the copy opened
  ("openedCopy"); opened() takes it from the package itself and moves
  the time if it differed (a failed open changes nothing). The place is
  read under the identity, else under a name it was kept under before
  this zip (this copy's, else the same book's copy opened last), and
  saved under the identity. Recent sorts by any copy's time; the Top
  Shelf lists each book once, the copy opened last (else one that can be
  read). Two editions with one identifier share a place.
- TO SEE: open BookManager's Carol, read a little, Back; Select Library >
  Public, open Carol - it opens at the same word ("plays when shown -
  from the word it was left at"); the Top Shelf has Carol once. The
  first open of each book with this build moves its old place over.

## Zip 42 (on top of zip 41): notes only - session 21's handover, the TVOS work paused
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(42).
- Owner 13:45 - 13:55: the Gutenberg div question (the Delphi readers
  are not affected: TEpubView lights the text range from the unit's
  first word to its last - Skia's GetRectsForRange - not by ids); the
  app is free; library.json will come from library.epubunum.com; "I
  know how to archive"; "That's the end of TVOS for now". "Where it
  stands", "Next" and the plan written again; Epubunum's owed notes =
  EpubUnum zip 469.

## Zip 43 (on top of zip 42): UIRequiredDeviceCapabilities arm64 - the upload refused the Top Shelf
PROJECT CHANGE - DELIVERED IN THE ZIP: the two Info.plist files
(ReaderTVOS/TopShelf/Info.plist, ReaderTVOS/ReaderTVOS-Info.plist), one
key added to each; nothing in project.pbxproj. Close Xcode before
unzipping. Files: those two, ReaderTVOS/ReaderTVOS/Version.swift (43);
CLAUDE.md.
- Owner 14:17, the first upload to App Store Connect: "Invalid Bundle.
  Your binary, 'com.epubunum.reader.TopShelf', has a 64-bit architecture
  slice, so you must include the "arm64" value for the
  UIRequiredDeviceCapabilities key". Added to the extension's and (so the
  next upload is not refused for it) the app's.
- The record found (14:04 - 14:07): "The App Store and TestFlight" above.
- TO SEE: Version 0.0.43 / Build 43 on the ReaderTVOS AND TopShelf
  targets, Product > Archive, Distribute App - the upload passes; the
  build in TestFlight after Apple's processing.

## Zip 44 (on top of the push 8871974): notes only - the push checked, uploaded as build 43, the Info.plist keys' two places
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(44).
- Owner 14:24: "TVOS uploadeed - wait for email. Pushed current - verify
  please". The push 8871974 = zips 35 - 43 as delivered; Xcode had moved
  five of ReaderTVOS-Info.plist's keys into INFOPLIST_KEY_* settings and
  set Version 0.0.43 / Build 43 on both targets. Written down where the
  keys are now ("Info.plist is GENERATED"), the upload ("Where it
  stands").

## Owed from Epubunum's session 22 (2026-11-29 18:11 - 19:12) - TO DO WHEN THE TVOS WORK RESUMES

Epubunum's notes/Link-protocol.md sections 7 and 10 are the reference
(Epubunum zips 473 - 474).
- THE TWO FIELDS, in BookManager's /books (zip 473 - BookManager sends
  them once it is built with it) and in a web library's library.json (the
  owner's edit 19:04), on every book:
  - `"downloadable"`: `"always"` or `"never"` - more values may come when
    restrictions are met (owner 19:04: "more options may happen in future
    if restrictions are encountered"); a value not known = never. It
    says whether the book may be kept whole on the device: Download book,
    and the copies in Caches (Next item 3). Not given = always.
  - `"streamable"`: true / false - FALSE: THE BOOK IS NOT SHOWN AT ALL
    (owner 19:07: "if streamable is false hide the book"). Not given =
    true.
  - Every LibriVox book: always / true (owner 19:04); BookManager: always
    / true for every book ("always default").
- HERE: StreamLibrary's readList (library.json) and the /books parse leave
  out a book whose streamable is false (logged "left out - not
  streamable"), and keep downloadable on StreamBook. StreamBook is
  Codable and its lists are KEPT IN UserDefaults: a new field must
  decode when it is missing (decodeIfPresent / an optional with a
  default), or the lists kept from before fail to decode and are lost.
  The Delphi reader's code: uStreamBook BookRights / StreamRights.
- DOWNLOAD BOOK (the Delphi reader's zip 474: a menu row; the room
  checked first - refused with a note when it would leave less than 1 GiB
  free - then the whole book fetched into the Books folder, from the
  cache's copy when there is one): NOT FOR THE APPLE TV YET (owner 19:04:
  "This isn't an option for TVOS yet but it can wait (I need a bigger
  Apple TV)"). When it comes: tvOS keeps only Caches (purgeable) beyond
  ~500 KB, so a "download" here is a copy in Caches that is not dropped
  for room by the reader itself - Next item 3's copies, for a book that
  is downloadable only.
- The Delphi reader's Public audio (zip 472) is a /slice of its own on
  127.0.0.1 - this reader's RangeAudio stays as it is.

## Zip 45 (on top of the push 9f0f0ff): notes only - what Epubunum's session 22 owes this reader
NO PROJECT CHANGE. Files: CLAUDE.md, ReaderTVOS/ReaderTVOS/Version.swift
(45).
- Owner 19:12: "write a claude update for ReaderTVOS - it will be pushed
  but no other action taken yet". "Where it stands" (Epubunum zips 471 -
  474, public's library.json edited), Next item 6, the section "Owed from
  Epubunum's session 22" (the two fields, hiding a book not streamable,
  Download book later).

Last number used: 45
