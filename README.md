# AniFeed

Follow anime series on the **iPad 2 and other old iPads stuck on iOS 9**, and watch them while they download. It needs a jailbroken iPad.

AniFeed searches [Nyaa](https://nyaa.si), saves each search as a series, and shows a badge when something new appears.
Since version 2.0 it also plays the videos: [TorrentStream](https://github.com/aloadir/TorrentStream) is now part of it.

## What it does

- **Follow a series:** search, tap a result, and choose which parts of its title to search for. The episode number is left out for you.
- **Results:** size, date, seeders and leechers, with a **Play** button. Hold a result to copy its magnet link.
- **Order and filters:** by date, seeders or size, by time interval, and without results that have 0 seeders.
- **Formats:** marks HEVC, 10-bit, AV1 and 4K files, which the iPad 2 can't play. Each series can hide them.
- **MyAnimeList tab:** this season's anime and the seasons around it, in a grid. Tap to copy the Japanese name, hold for the English one.
  It can search all of MyAnimeList and filter by type and genre.
- **Stream tab:** plays MP4 and MKV videos with H.264, up to 1080p, before the download ends.
  Subtitles from the video or from `.srt` files, with size, position and delay. Choice of sound track, and of the video when a torrent has several.
- **History tab:** the last 50 torrents, with the point where you stopped. Tap one to continue.
- **Light, dark gray and black themes.**

Like any BitTorrent app, it uploads to other people while it downloads (100 KB/s at most).
Use it only with content that you have the right to download and share.

## Install

1. Download the `.deb` file from the [**Releases** page](https://github.com/aloadir/AniFeed/releases/latest), or build it as described below.
2. Open it on the iPad with Filza and tap Install.
3. If the icon doesn't appear, respring.

Made for the iPad 2 with iOS 9.3.5.

**The MyAnimeList tab needs a free client ID.** Create one at [myanimelist.net/apiconfig](https://myanimelist.net/apiconfig),
with **Other** as the app type, and paste it in Settings. It stays on the iPad. Don't add yours to this repository.

If something doesn't load, Settings has a connection test for each site, with a report you can copy.
If a video doesn't play, see **Log** in Settings. It also keeps the session before, in case iOS closed the app.

## Build

On Debian 13. No Mac is needed. Keep the project in a folder without spaces in its path.

1. Install [Theos](https://theos.dev) and open a new terminal, so that `$THEOS` is set:

       sudo apt install bash curl sudo
       bash -c "$(curl -fsSL https://raw.githubusercontent.com/theos/theos/master/bin/install-theos)"

2. Build the libraries. This is needed only once and takes several minutes:

       sudo apt install git make xz-utils rsync libboost-dev
       ./build-libs.sh

3. Build the app:

       make package FINALPACKAGE=1

The `.deb` appears in `packages/`. The version number is in `control` and, twice, in `Res/Info.plist`.

To check that iOS 9.3 has everything the app asks for (a missing piece makes it close as soon as it opens), run
`tools/check_imports.py` with the built app and the iOS 9.3 SDK from [theos/sdks](https://github.com/theos/sdks).

## Test

```sh
sudo apt install clang gobjc libgnustep-base-dev python3
Tests/run.sh
```

iOS apps don't run on Linux, so the tests cover only the logic: title parts, feed and API reading, seasons, filters, sorting,
short names, magnet links and the history. They don't cover the screens or the network. Check those on an iPad.

## How it's organized

| Folder or file | What's inside |
|---|---|
| `App/AFCore.m` | Title parts, short names, Nyaa's feed, magnet links, order and filters |
| `App/AFMal.m` | Seasons, MyAnimeList's answers, sections, filters and sorting |
| `App/AFClient.m` | Network requests, and trust in the certificates the app carries |
| `App/AFStore.m` | Followed series, what's new, and saving to the iPad |
| `App/AFMalStore.m` | Season lists and covers, kept on the iPad |
| `App/AFStream.mm` | Opens links, follows the download and decides when to play. Independent of the screens |
| `App/AFPlayer.mm`, `App/AFPanels.m` | The player, and its lists of subtitles, sound tracks and videos |
| `App/AFHistory.m`, `App/AFLog.m` | Where each video stopped, and the log |
| `App/AFUI.m` | Themes, messages and shared parts of the screens |
| `App/*Controller.m`, `main.m` | The screens |
| `Engine/StreamCore.cpp` | Torrent engine and local server |
| `Engine/Mkv.cpp`, `MkvPlayer.cpp`, `TsWriter.cpp` | Reads MKV files and turns them into parts that iOS can play |
| `Engine/AudioConverter.cpp` | Converts sound that iOS 9 can't play to AAC |
| `Engine/Subtitles.cpp` | Reads MP4 text tracks and `.srt` files |
| `Res/` | Icons, app settings and root certificates |
| `tools/`, `build-libs.sh` | Builds the libraries; `make_roots.py` updates the root certificates |
| `Tests/` | The tests |

How a video reaches the player:

```
magnet link -> libtorrent -> local HTTP server (127.0.0.1) -> iOS video player
```

MP4 is served as it is. MKV is repackaged into short MPEG-TS parts (HLS) on demand, without encoding the picture again.
Nothing in `Engine/` depends on iOS, so it also compiles on Linux for testing.

## Good to know

- Nyaa's feed sends only the 75 newest results of a search. Order and filters work on those, so add words to find older ones.
- MyAnimeList's API doesn't say which season is current. The app goes by the date and moves on 10 days before a season starts.
- iOS 9 still applies Brazil's old daylight saving time. The app corrects it for the dates it shows.
- Videos are deleted with **Stop & delete**, when another link is opened, and when the app starts. History keeps the link and the point where you stopped.
- Magnet links tapped in Safari don't open AniFeed, so that it doesn't compete with TorrentStream if both are installed.
- Trackers with `https://` addresses are not supported.
- Many torrents on Nyaa are unlicensed copies. Check what's legal where you live.

## Credits

Season lists and covers come from the [MyAnimeList](https://myanimelist.net) API.
The root certificates are [Mozilla's](https://wiki.mozilla.org/CA), taken from [certifi](https://github.com/certifi/python-certifi) (MPL 2.0).
Videos play thanks to [libtorrent](https://libtorrent.org) (BSD), [Boost](https://www.boost.org) (Boost Software License) and
[FFmpeg](https://ffmpeg.org) (LGPL 2.1 or later). They are not in this repository; `build-libs.sh` downloads them.
AniFeed isn't affiliated with Nyaa or MyAnimeList.

## License

AniFeed is released under the [MIT License](LICENSE). The root certificates and the libraries keep their own licenses, listed above.
