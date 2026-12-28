# PlayTorrio (personal fork)

> **I am not the original creator of PlayTorrio.** It was made by Ayman ([ayman708-UX](https://github.com/ayman708-UX)), and all credit for the app goes to him.
>
> I forked it a while ago so I could make my own fixes and updates, and a friend asked me for a copy. That's why there are releases here. This is a personal project, not the official PlayTorrio or a replacement for it.
>
> What I changed: [changelog](https://github.com/AMO27/PlayTorrioV2/blob/fix/shutdown-music-comics/CHANGELOG.md)

Stream anything, anywhere. Movies, TV shows, music, manga, comics, audiobooks, live sports. All in one app.

Originally made by Ayman.

## What it does

Movies & TV Shows:
- Search and browse movies/TV shows with TMDB metadata
- Stream torrents directly with built-in libtorrent engine
- Stremio addon support
- Real-Debrid and TorBox integration
- Auto-resume from where you left off
- Watch history tracking
- Jellyfin server integration

Music:
- Search and stream music from Deezer
- Fetches audio from YouTube
- Synced lyrics
- Create playlists
- Download tracks for offline playback
- Like songs and save albums
- Full-featured player with shuffle, repeat, queue management

Manga & Comics:
- Read manga from multiple sources
- comics support
- Chapter tracking and history
- page-by-page or continuous scroll reading

Audiobooks:
- Stream audiobooks
- Chapter navigation
- Playback speed control

Live Sports:
- Watch live matches and events
- Multiple stream sources

IPTV:
- Xtream Codes API support
- M3U playlist support
- Live TV and VOD

Other stuff:
- Torrent search with Prowlarr/Jackett integration
- Auto-updates (checks on launch)
- Cross-platform (Windows, Linux, macOS, Android)
- Dark theme because obviously

## Download

Check the releases page for the latest builds.

Android: APK files
Windows: Installer
Linux: AppImage
macOS: Zip

## Building

You need Flutter and the usual build tools.

```
flutter pub get
flutter build windows
flutter build linux
flutter build apk
```

## License


GPL-2.0 license