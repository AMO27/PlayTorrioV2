# Changelog — AMO27/PlayTorrioV2 fork

Changes made in this fork on top of upstream
[ayman708-UX/PlayTorrioV2](https://github.com/ayman708-UX/PlayTorrioV2),
on branch `fix/shutdown-music-comics`. Commit hashes are in brackets.

## Why this fork exists

The upstream app had problems that made it hard to use day to day: the app
froze or crashed when closing a movie or the window, music and comics stopped
working when their sources changed, several live-sports sources went offline,
and the updater pointed at upstream's builds. This fork fixes those, adds
clearer error messages so a failure says *why* instead of spinning forever,
and keeps Windows and iPhone builds working. Builds are manual-only (run the
workflow when you want one) so a push never starts a build by surprise.

## 2026-12-25

### Updates
- **One-step updates on Windows.** After the update downloads, the app starts the installer and closes
  itself. Applies to updates made from this version onward.

### Music
- **Download a whole album.** The album page has a "Download album" button next to Save. It queues every
  song; they download one at a time and songs you already have are skipped.
- **Stop button for song downloads.** The progress bar has a "Stop" button that cancels the current song,
  clears the queue and deletes the half-finished file. Finished songs are kept.

### Performance
- **Debug log no longer freezes the app.** It used to write and flush to disk on the UI thread for every
  line, and a bare number like "512" counted as an error. With an antivirus scanning each write, a busy
  moment (like opening a magnet) caused multi-second freezes. Lines are now batched and written in the
  background, repeats are collapsed, there is a cap per second, and only HTTP/status codes count.
- **Live Matches: closing a stream stops it.** The page is paused and blanked when you leave, so the
  sound and CPU use stop right away instead of lingering until Windows cleans up.
- **Home: the scrolling trending strip uses less CPU** (half as many steps) and stops while another
  screen is open on top of Home.
- **Media downloader: big listings no longer freeze the app.** The 8 MB movie/TV listing from 111477 is now
  parsed in the background instead of on the UI thread (it could lock the app for seconds).
- **Home: lighter on memory and CPU.** Poster cards decode smaller images, the hero banner stops
  rotating while another screen covers Home, and the YouTube library's very chatty debug logging is off.
- **Torrent engine polls less often** (every 500 ms instead of 200 ms).
- **Timing lines** ("[perf] ...") in the log show how long the torrent engine start and adding a magnet
  block the app, so a freeze can be measured.

## 2026-12-24

### Installer and updates
- **Windows installer + releases.** The Windows build now also produces `PlayTorrio-Windows-Setup.exe`.
  Ticking "release" when running the workflow publishes it as a GitHub release (version 1.4.2).
  The in-app updater reads that release, so people with the app get an "update available" prompt
  without needing a GitHub account.

### Fixes
- **Live Matches: NTV Stream removed.** Its play button tried to send the app to another site, then
  left a blank white page, and Avast flagged the app while it was open. Dami TV and SportsBite stay.
- **Live Matches: SportsBite removed.** Dami TV is the only source left.
- **Live Matches: streams that pulled the player off its page (NTV).** Pop-up windows and
  "open in new tab" links to other sites are now blocked in the embedded player, and
  every blocked jump is written to the debug log.
- **Comics: BatCave bot check is shown clearly.** When BatCave shows its Cloudflare check, Comics
  displays "Bot check: open the browser to continue" instead of failing quietly. A globe button (and
  the notice's "Open browser" button) opens BatCave inside the app, where you pass the check yourself.
- **Comics: failed issues are now logged** (`[ComicReader] failed to load chapter pages`) so
  the reason shows up in `playtorrio-debug.log`.

## 2026-10-21

### Fixes
- **Comics: "failed to load chapter pages" (HTTP 404)** on Read Free Comics and BatCave.
  The reader tacked `?s=s2` onto every chapter link, which WordPress treats as a
  search. It is now only added for the old site.
- **Comics: clearer site errors.** A refused request now says the HTTP code, and the
  debug log records the site's server and the start of its reply, so a real bot
  check can be told apart from a plain 403.
- **Anime: Kitsu errors.** The backup now sends at most 3 requests at once, reuses
  identical answers for 2 minutes and retries server errors, so the home page
  stops tripping Kitsu's 500s.

### Anime
- **AniList switched its API off ("temporarily disabled")**, which broke every
  anime page. The app now falls back to Kitsu for the home lists, search, browse
  and details, keeping AniList IDs so episodes and streams still work. It stops
  asking AniList for 5 minutes after a refusal and returns to it automatically.
  "Related" and "Seasons" stay empty until AniList is back.

### Comics
- **New comic source: BatCave** (batcave.biz) replaces the old comics site that
  shut down. Full series with every issue, search and paging, read in-app. If
  BatCave fails, the app falls back to Read Free Comics (readfreecomicsonline.com)
  automatically.
- **GetComics for downloads.** A "Downloads (GetComics)" chip under the Comics
  title switches to getcomics.org (browse and search). Its "Download now" button
  saves the file inside the app; the other mirror buttons open in the browser.
- **Downloads inside the Comics section.** Every BatCave / Read Free Comics issue has
  a download arrow and is saved page by page, readable offline. The new download icon in the Comics
  header lists everything saved, opens it and deletes it.

## 2026-10-14

### Music
- **Stops hammering a blocked connection.** When YouTube rate-limits or asks for a
  bot check, Music pauses all YouTube requests for 10 minutes (no retries, no
  pre-loading, no auto-skipping) and shows a short explanation instead.
- **Windows: asks yt-dlp for the link and its headers**, then plays or saves the
  song with those exact headers. YouTube now refuses links opened with a
  different identity than the one that made them.
- **visionOS and Samsung TV clients** added to the built-in extractor and the
  library path. The Android, iPhone and VR identities now need a proof-of-origin
  token and get refused without one.
- **yt-dlp failures now show up in the error message** instead of failing
  silently.

### Debugging
- **`playtorrio-debug.log`** (Windows, next to the exe) records every uncaught
  error, every Flutter error and every logged problem from any section of the
  app, plus detailed music steps. It keeps itself under ~400 KB.
- **Failed Windows and iOS builds put the end of the build output in an error
  message** on the run page, so the real error is visible without the full log.

## 2026-10-13

### Music
- **Songs open with the same identity that got the link.** YouTube started
  refusing audio links opened with no headers ("link blocked for this
  player"). The player now sends the matching User-Agent and Referer.
- **Play from a saved file if streaming is refused.** The app saves the audio to
  a temporary file and plays that, and the error message says when both ways
  failed.
- **Samsung smart-TV client added** to the built-in extractor, the same one
  yt-dlp made its default on Oct 10.
- **Windows build bundles yt-dlp nightly** instead of the last stable release
  (2026.08.19), which doesn't have YouTube's latest fixes yet.

### Build
- **Windows build no longer stops if the libtorrent native-lib pre-download
  returns Not Found.** It warns and continues, so the real error (if any) shows
  up in the step that needs the file.
- **Windows build reuses the libtorrent native DLLs from an earlier good
  build.** The upstream download for `libtorrent_flutter` 1.9.9 was removed
  (404), which broke Windows builds. The nine DLLs it contained are now taken
  from the Oct 8 build's stored artifact. (That artifact expires 2027-01-06.)

## 2026-10-08

### Books
- **Book search says why it failed** instead of showing an empty page. The
  message names the real reason (for example "libgen.li answered HTTP 403" or
  "showed a bot check") and has **Retry** and **Open in browser** buttons.
- **Backup addresses.** If the main book catalog address doesn't answer, the
  search tries its mirrors (libgen.bz, .gs, .la, .vg) and keeps using the one
  that works.
- **Searching the same words again works** after a failed or empty search
  (before, it was ignored).
- The result reader finds columns by the position of the title, so a small
  change in the site's layout no longer hides every result.

## 2026-10-06

### Games (new section)
- **New "Games" entry in the side menu, right under Anime**, on Windows and
  iPhone, with four tabs: Play, Upcoming, Library and (Windows only) Download.
- **Play.** Opens RetroGames, Poki and now.gg inside the app. The in-app
  browser has an address bar, back / forward / reload, and a star that saves
  the page you are on. Saved sites show as tiles (rename or remove from the
  tile's menu; removing shows an Undo message that closes after 5 seconds).
  The list is stored on the device and is separate from the Download tab's.
- **Upcoming.** Popular unreleased games, most popular first: PC games from
  Steam (no key needed) and console games (PS5, Xbox Series, Switch) from
  IGDB when a free Twitch Client ID / Secret is pasted in Settings > Games
  (kept only on the device). Cards show platform tags and a release label
  (date, "TBA" or "Out now"). The detail page has the trailer (starts only
  when tapped), screenshots, genres, description and a Library button.
- **Library.** Your own list, stored only on the device, with game name,
  cover, platform, release date and description, plus one of three statuses:
  Want to play / Playing / Played. Add from Upcoming, by searching Steam /
  IGDB, or by name only. Removing shows an Undo message that closes after
  5 seconds.
- **Download (Windows).** An in-app browser with its own saved-sites list
  (starts with itch.io and archive.org). When a page starts a file download,
  the app asks you to confirm, then downloads it itself: it resumes partial
  files, uses 4 parallel pieces when the site allows it, retries by itself,
  checks the final size, and shows progress, speed and time left. The folder
  you pick is remembered. Every download is added to the Library as
  "Want to play" (or reuses the game's entry) with a Downloading /
  Downloaded / Failed badge; failed or cancelled ones stay there with Retry.
  On Windows you also get "Open folder" and, for .exe / .msi, "Launch".
- **Library: Launch and Delete (Windows).** Games you downloaded get a
  Launch button (for .exe/.msi downloads directly; for others, pick the game's
  .exe once with "Choose game file" and it is remembered). Launching moves the
  game to "Playing".
- **No built-in unpacking.** The app no longer unpacks downloads (it failed on
  some itch.io files that WinRAR opens fine). Archives (.zip / .7z / .rar) get
  an "Open archive" button that opens them in WinRAR, 7-Zip or whatever your
  PC uses. Then pick the game's .exe once with "Choose game file" in the
  Library.
- **Real game name, picture and description.** The download dialog now shows
  the game's real name (read from the page the download started on, with a
  close Steam match as a fallback) and the Library shows its cover, name and
  description. File names like `attachment; filename="Forgetmenot-1.0-pc"` are
  cleaned up, and files sent without an extension get the right one
  (.zip / .exe / .7z / .rar) from their first bytes.
- **"Download in browser"** button on a failed download opens the game's page
  in your normal browser.
- **"Delete file"** removes the downloaded file only. A folder you unpacked or
  a game you installed stays; uninstall installed games from Windows Settings
  > Apps.
- **Build note:** the in-app browser package was bumped to
  `flutter_inappwebview ^6.2.0-beta.3`. Download interception on Windows
  only exists in that version.

### Security
- **The yt-dlp bundled into the Windows build is now checked against
  yt-dlp's own published SHA-256 list**; the build stops if it doesn't match.

## 2026-10-05

### Manga
- **Chapter titles no longer include junk** like "Mag Version" or
  "Last Read 2026-08-13…". Only the "Chapter N" label is used.
- **"Last read" shows only on the chapter you actually last read**, not on
  every chapter.

### Anime
- **HD-1 / MegaPlay streams work again.** The site started sending the video
  link encrypted (AES-256-CBC) plus a short-lived CDN token. The app now
  decrypts the link and adds the token the same way the website's own player
  does.
- **New source: AniHQ.** A plain site with no bot check that links each
  episode as a direct video file (via Pixeldrain), for both sub and dub.
  Miruro and AllAnime now put a bot check in front of their streams, so they
  were moved to the bottom of the source list instead of being removed.
- **Miruro tries its mirror addresses** (miruro.bz / .to / .ru) when the main
  one answers 403 (Cloudflare), and remembers the one that works.
- **Dub/sub fallback.** If an episode has nothing in the chosen language, the
  player automatically tries the other one before showing an error.
- **Real failure reasons for every source** (Miruro, AllAnime, megaplay) on the
  "No streams available" screen, such as an HTTP code, "show not found" or
  "couldn't decrypt", so the cause can be fixed instead of guessed.
- Removed the HD-2 (vidwish.live) source; the site now redirects to megaplay.
- The megaplay reader accepts more reply formats, and says when the site now
  sends the video link encrypted (decryption was added afterwards, see the
  HD-1 entry above).

### Build
- **Workflow runs get a descriptive name.** Windows and iOS builds are titled
  with a note typed in "Run workflow" instead of always showing the workflow
  name.

### My List
- **The "Removed from My List" message now closes after 5 seconds** instead of
  staying on screen. UNDO still works during those 5 seconds.

## 2026-10-03

### Manga
- **Chapter numbers show correctly.** Every chapter was listed as "0.0".
  The number is now read from the chapter label in any common format
  ("Chapter 12", "Ch. 12.5", "Episode 3"), falls back to the chapter's place
  in the list if the site gives none, and shows "12" instead of "12.0".
  [48c6264]

### Anime
- **"No streams available" now says why.** The error screen lists what went
  wrong for each source (for example "site answered HTTP 403"), and says so
  when the show can't be found on the stream site, so the real cause can be
  fixed. [48c6264]

### Music
- **Crossfade.** A new button next to repeat in the music player cycles
  Off / 3 / 6 / 9 / 12 seconds. The end of a song fades out and the next one
  fades in when a song ends on its own. (The two songs don't overlap yet.)
  [48c6264]

## 2026-10-02

### Music
- **Unplayable songs are skipped.** In an album, playlist or saved songs, a
  song that can't be played is skipped instead of stopping the music; it only
  stops if every song in a row fails. [97159cb]
- **Clear error messages.** A red message says why a song failed (YouTube
  gave no link, or gave a link that wouldn't play). [97159cb]
- **iPhone no longer opens the YouTube app** when a song is requested; the
  hidden helper page is locked so it can't navigate away. [97159cb]
- Fallbacks when YouTube blocks the built-in extractor: several YouTube app
  "clients", a code-based unblocker, public Invidious/Piped mirrors, and the
  bundled yt-dlp on Windows.

### iPhone
- **Movies, TV and anime streaming/torrents work again** by pinning the
  torrent engine to 1.8.5 for the iOS build (1.9.9 broke it on iPhone).
- Music downloads save to the app's Documents folder.

### Windows
- **Minimize / maximize / close buttons are always visible.** The title bar
  followed the Windows light/dark setting while the app is always dark, so the
  icons could blend in until hovered. The title bar is now always dark.
  [97159cb]

## 2026-09-29

### Stability
- **Closing a movie no longer freezes or crashes the app.** The player is
  fully stopped before the torrent stream / 111477 proxy it was reading from
  is removed, each step is time-limited, and switching straight to another
  movie no longer tears down the new movie's stream. [34dbde7]

### Music
- **Live download progress snackbar.** Shows the current step (finding song,
  downloading, saving), a progress bar, percentage, size, time left and how
  many songs are queued, then a done/failed message. It uses the current
  theme's accent color with readable text: white on dark accents, dark on
  light ones (Midnight Black, Ocean, Emerald, Sunset), and bold white on
  Royal Purple. No more duplicate snackbars when the full-screen player is
  open. [3971808]

## 2026-09-28

### Live Matches
- **Replaced the dead sources** (PPV.to and dami-tv.pro were seized in
  "Operation Offsides"; cdn-live.tv no longer resolves) with **Dami TV
  (damitv.st)**, **SportsBite (sportsbite.org)** and **NTV Stream (ntv.cx)**.
  [84e9bca]
- Sport tabs, a "Live only" filter, a server picker for events with backup
  mirrors, pop-up/redirect ad blocking, clear error messages, and a
  hidden-browser fallback when a site's bot check blocks the match list.

### Security
- **Updater** checks this fork's releases instead of upstream's (so it can't
  replace this fork with the original build), verifies each download's
  SHA-256 fingerprint, and won't save a failed download as an installer.
  [56c4d03]
- **Local proxy** refuses to fetch addresses on the local network (router,
  NAS, Jellyfin, Tailscale devices), re-checking every redirect; the Jellyfin
  stream route only accepts links the app itself created. [56c4d03]
- **Jellyfin** accepts self-signed certificates only for servers on the local
  network; servers on public addresses need a valid certificate. [56c4d03]

## Earlier fixes

### App shutdown
- Closing the app no longer hangs: the window hides immediately, the music,
  audiobook and video players, torrent engine and local servers shut down in
  order with a time limit on each, and a watchdog force-closes the process
  if a native call gets stuck. [6ed39fa]

### Music
- No more endless loading: requests time out and show an error with Retry;
  songs that won't start report why instead of buffering forever.
  [6ed39fa, f5fb5c2]
- Playback falls back to the bundled yt-dlp when YouTube blocks the built-in
  extractor, and tries yt-dlp first. [ae5ac25, 469258d]
- **Downloads fixed.** They were silently failing every time; they now use
  the same stream lookup as playback, send browser-like headers, and show
  the real reason when one fails. [469258d, abc616b]
- Lyrics are found for many more songs via a fuzzy-search fallback on
  lrclib.net. [abc616b]
- Trending uses Apple Music's "Most Played" chart, with Deezer as a
  fallback. [7450218]

### Comics
- Comics load again after the old source went offline: readcomiconline.xyz
  is the primary source with readcomicsonline.ru as a backup, with scrapers
  rewritten for the sites' current layouts. [d4091ae, 25c85fb, 324f1b1]
- Failures show the actual reason with Retry, plus "Open in browser" when
  the site is blocking the app. [6ed39fa, f5fb5c2, 5b1b7bf]
- The comics homepage defaults to "Popular", with a toggle back to the full
  A–Z list. [7450218]

### IPTV
- M3U playlists get a TV guide (XMLTV): "Now playing" per channel and a
  short upcoming schedule. [7450218]

### Build
- One-click **Build Windows** GitHub Actions workflow, including the
  libtorrent_flutter native-library workaround it needs. [6ed39fa, 5266b3f]
- If a build fails with `ANGLE.7z Integrity check failed`, that's a GitHub
  download glitch: use **Re-run failed jobs**.
