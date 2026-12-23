# AniFeed

Follow anime series on the **iPad 2 and other old iPads stuck on iOS 9**. It needs a jailbroken iPad.

AniFeed searches [Nyaa](https://nyaa.si), saves each search as a series, and shows a badge when something new appears.

## What it does

- **Follow a series:** search, tap a result, and choose which parts of its title to search for. The episode number is left out for you.
- **Results:** size, date, seeders and leechers, with a button to copy the magnet link.
- **Order and filters:** by date, seeders or size, by time interval, and without results that have 0 seeders.
- **Formats:** marks HEVC, 10-bit, AV1 and 4K files, which the iPad 2 has no hardware support for. Each series can hide them.
- **MyAnimeList tab:** this season's anime and the seasons around it, in a grid. Tap to copy the Japanese name, hold for the English one.
  It can search all of MyAnimeList and filter by type and genre.
- **Search Nyaa:** after you copy a name, one tap searches Nyaa for a shorter version of it.
- **Light, dark gray and black themes.**

## Install

1. Download the `.deb` file from the [**Releases** page](https://github.com/aloadir/AniFeed/releases/latest), or build it as described below.
2. Open it on the iPad with Filza and tap Install.
3. If the icon doesn't appear, respring.

Tested by its owner on an iPad 2 with iOS 9.3.5.

**The MyAnimeList tab needs a free client ID.** Create one at [myanimelist.net/apiconfig](https://myanimelist.net/apiconfig),
with **Other** as the app type, and paste it in Settings. It stays on the iPad. Don't add yours to this repository.

If something doesn't load, Settings has a connection test for each site, with a report you can copy.

## Build

On 64-bit Debian or Ubuntu. No Mac is needed. Keep the project in a folder without spaces in its path.

```sh
sudo apt install clang llvm cmake ninja-build autoconf automake libtool make git python3 \
  pkg-config libssl-dev libplist-dev uuid-dev
tools/setup.sh     # once; downloads and compiles the tools into .toolchain/
./build.sh         # creates out/AniFeed_<version>.deb
```

The version number is `CFBundleShortVersionString` in `Res/Info.plist`.

## Test

```sh
sudo apt install clang gobjc libgnustep-base-dev python3
Tests/run.sh
```

iOS apps don't run on Linux, so the tests cover only the logic: title parts, feed and API reading, seasons, filters, sorting,
short names and magnet links. They don't cover the screens, storage or network. Check those on an iPad.

## How it's organized

| Folder or file | What's inside |
|---|---|
| `App/AFCore.m` | Title parts, short names, Nyaa's feed, magnet links, order and filters |
| `App/AFMal.m` | Seasons, MyAnimeList's answers, sections, filters and sorting |
| `App/AFClient.m` | Network requests, and trust in the certificates the app carries |
| `App/AFStore.m` | Followed series, what's new, and saving to the iPad |
| `App/AFMalStore.m` | Season lists and covers, kept on the iPad |
| `App/AFUI.m` | Themes, messages and shared parts of the screens |
| `App/*Controller.m`, `main.m` | The screens |
| `Res/` | Icons, app settings and root certificates |
| `tools/` | Build tools setup; `make_roots.py` updates the root certificates |
| `Tests/` | The tests |

## Good to know

- Nyaa's feed sends only the 75 newest results of a search. Order and filters work on those, so add words to find older ones.
- MyAnimeList's API doesn't say which season is current. The app goes by the date and moves on 10 days before a season starts.
- iOS 9 still applies Brazil's old daylight saving time. The app corrects it for the dates it shows.
- Many torrents on Nyaa are unlicensed copies. Check what's legal where you live.

## Credits

Season lists and covers come from the [MyAnimeList](https://myanimelist.net) API.
The root certificates are [Mozilla's](https://wiki.mozilla.org/CA), taken from [certifi](https://github.com/certifi/python-certifi) (MPL 2.0).
AniFeed isn't affiliated with Nyaa or MyAnimeList.

## License

AniFeed is released under the [MIT License](LICENSE). The root certificates keep their own license, listed above.
