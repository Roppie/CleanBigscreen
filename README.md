<p align="center">
  <img src="logo.svg" alt="CleanBigscreen" width="360">
</p>

# CleanBigscreen

**A Plasma Bigscreen mod that turns your TV into a living-room box.**
CleanBigscreen does not replace Plasma Bigscreen: it *is* Plasma Bigscreen, with
the homescreen plasmoid swapped for a fork (`org.kde.bigscreen.homescreen`)
that adds a continue-watching row, local streaming tiles, a live-TV channel
picker, a radio player and a settings app you can drive with the remote. The
rest of the desktop, the session, the controller support and the KDE stack stay
exactly as your distro ships them — the mod lives in your `$HOME`, so a bad
review or a `git pull` never locks you out of your own computer.

One `install.sh` turns a fresh Fedora KDE / Nobara / Raspberry Pi OS install into
a couch-friendly media centre. The default config is the **Belgian edition**:
Flemish/Dutch live TV, VRT radio and the streaming services that actually work
here — but every row is data (`config/*.json`), so a fork is your country's
edition within minutes.

Works on **x86_64** (old laptops, mini-PCs) and **ARM64** (Raspberry Pi 4/5).

Out of the box that means VRT MAX, VTM GO, Play, WTV and RTBF Auvio, the
Flemish public radio streams (VRT), and the free services that are not
geo-blocked (Plex, ARTE, wedotv, NASA+, Internet Archive, Filmzie, Rakuten Viki,
Nick Jr., Cartoon Network).

> This repository is my own TV box, published so others can fork it. Everything
> personal (browser profiles, cookies, logins, wifi, tokens) stays out of the
> repo — see [Privacy](#privacy). The UI is English by default and Dutch when
> your desktop is Dutch — see [Language](#language-i18n). Want your own
> channels? See [Your own channels and tiles](#your-own-channels-and-tiles).

> **New here?** This is a whole TV box, but you can try it without changing
> anything: clone the repo, run `install.sh`, restart Plasmashell. Three steps,
> ten minutes, and every file it touches is backed up first. Jump to
> [Install](#install). Only want the games? They are three plain HTML files —
> open `pwa/games/pinball.html` in any browser.

![Homescreen with the Continue watching row](docs/screenshots/01-home-en.jpg)

| | |
|---|---|
| ![New row](docs/screenshots/09-new-row-en.jpg) | ![Local streaming](docs/screenshots/08-local-streaming-en.jpg) |
| ![Free streaming](docs/screenshots/02-streaming-en.jpg) | ![Live tv](docs/screenshots/03-live-tv-en.jpg) |
| ![Radio player, Dutch](docs/screenshots/07-radio-player-nl.jpg) | ![Radio player, English](docs/screenshots/04-radio-player.jpg) |

| | |
|---|---|
| ![Games row](docs/screenshots/10-games-en.jpg) | ![Pinball](docs/screenshots/11-pinball-en.jpg) |
| ![Snake](docs/screenshots/12-snake-en.jpg) | ![Mini golf](docs/screenshots/13-minigolf-en.jpg) |

| | |
|---|---|
| ![Settings app](docs/screenshots/15-settings-en.jpg) | ![Live TV row in the settings app](docs/screenshots/18-settings-livetv-en.jpg) |
| ![Radio stations](docs/screenshots/19-settings-radio-en.jpg) | ![Editing a station](docs/screenshots/20-settings-edit-en.jpg) |

![Sidebar with navigation](docs/screenshots/05-sidebar-en.jpg)

*Screenshots from the actual box. The "Continue watching" row is what the app is
about, so it is shown untouched (it is my own watchlist; there is no ip, hostname
or account name on the photos). The UI is English by default — the Dutch variant
is in the [language section](#language-i18n).*

## What you get

| Part | What it does |
|---|---|
| **Continue watching / New** | Rows with resumable films and episodes, and new episodes, from every source below (`verderkijken-json`, `nieuw-json`) |
| **Local streaming** | Tiles for VRT MAX, VTM GO, Play, WTV, RTBF Auvio (their own `.desktop` launchers) |
| **Free streaming** | Plex, ARTE, wedotv, NASA+, Internet Archive, Filmzie, Rakuten Viki, Nick Jr., Cartoon Network |
| **CleanBigscreen** | The settings app: edit **every** row with the remote — streaming tiles, live-TV channels, radio stations, hidden games — plus import/export so rows can be shared as JSON or CSV. See [Settings app](#settings-app) |
| **Games** | Everything on the box with the `Game` category — the three included HTML5 games (Pinball, Snake, Mini golf) **and** your Steam/Flatpak games, which appear here automatically |
| **Live tv** | Channel picker with 19 channels from `config/channels.json` (VRT, VTM, Sporza, …), editable in the settings app |
| **Radio** | 16 stations from `config/radio.json`, with a full-screen player and 6 visualisations — add your own station in the settings app |
| **Search** | Plasma's own search overlay (apps + web results) |
| **Remote control** | Arrows/Enter/Back work; `plasma-remotecontrollers` optional |
| **Automatic updates** | `cleanbigscreen-update.timer`: 2 min after boot, then `git pull` every 6 hours |

### Where the rows come from

| Source | How it is read |
|---|---|
| VRT MAX, VTM GO, Play, WTV, RTBF Auvio, ARTE, wedotv, NASA+, Internet Archive, Filmzie, Rakuten Viki | the Chromium history of their web apps — only real watch pages match, so homepages, search results and logins never show up (`WEB_SOURCES` / `WATCH_PATTERNS` in `verderkijken-json`) |
| Stremio | the local Stremio library (`library_recent`), including the real progress percentage |
| Kodi | bookmarks in `MyVideos*.db` |
| YouTube | the YouTube web app (at most 4 items, so the row stays a mix) |
| Plex | the Plex **web** app (`watch.plex.tv`): `/movie/` and `/show/` pages feed the rows. Plex HTPC (the flatpak) keeps its watch state on the Plex server, so titles watched there cannot be read locally |

The QML is a **user override** of `org.kde.bigscreen.homescreen`: your system
stays stock Plasma Bigscreen, only the homescreen plasmoid is replaced.
Everything CleanBigscreen touches lives in your own `$HOME`; nothing goes into
`/etc` (except the packages your distro installs).

## Games

Three small games are included, written from scratch because native Linux games
did not behave on a TV: an SDL pinball opened a 427x320 window on Wayland (and
its X11 video driver is not available), the KDE games were not installed, and
the web portals that offer these games come with ads and cookie walls. So these
are plain HTML5 canvas games: one file each, no network, no ads, no tracking.

| Game | Controls |
|---|---|
| **Pinball** | `←` `→` flippers, `N` new game, `M` music. There is no plunger to pull: the table launches the ball itself a moment after a ball is lost (the lamps on the right pulse until it does), so you can play with nothing but the two flipper keys. `Enter`/`Space`/click just skips the wait. Bumpers, targets and the spinner build a multiplier (×1 … ×5); the three B-O-N lane lamps above the bumpers give a bonus when they are all lit, all four targets is a jackpot, and 5 000 points is an extra ball. A ball that falls out of the map at the bottom is gone — under the flippers, or back down the right-hand lane. The flippers swing like real ones (fast up, slower back) and if you flick one just as the ball rolls off the tip you can still scoop it back up — "What a save!" |
| **Snake** | arrows (or WASD) to steer, `Enter` start/restart, `Space` pause, `M` music. The edges wrap: leave on the right and you come back on the left. Eat within 2,2 s to chain a combo (×2 … ×5), and catch the golden apple before it disappears. A wandering chicken or a bottle costs you 40 points and two segments, so steer around them |
| **Mini golf** | 1 to 4 players, each with their own colour, taking turns on the same hole. Player select with `←` `→` + `Enter`, or click a card. Airmouse: move to aim, click to lock the aim and start the power meter, click again to shoot (there is nothing to drag). Keyboard only works too: `←` `→` aim, `Enter`/`Space` charge and shoot, `R` replays the hole, `M` music. Eight holes that get stranger as you go: from a windmill and a sliding block to two islands with a canal and wooden bridges, a lake with a ferry that sails up and down, a conveyor belt that pushes you, a vortex that spits you back out, a bumper and a pair of portals. A ball in the water is a splash: one penalty stroke and back to the last dry spot (the bridge counts as dry). Streaks, holes in one and the best round are kept; the scorecard at the end shows per hole per player |

All three have synthesised sound (Web Audio, no files), score popups, shot
effects, a screen shake on a big hit, and their scores in `localStorage`.

They also have **background music**, and like the sound effects it is generated
in the browser: a small step sequencer plays an eighth-note swing pattern with
square and triangle waves plus a noise brush, so there are no music files and no
licence to worry about. Each game has its own arrangement — pinball is a
driving neon cyberpunk loop in A minor, snake and mini golf get a slow loungy
jazz vamp in F with a walking bass and soft chord stabs. It only starts after
your first key press or click (browsers forbid sound before that), it stays
quiet under the game sounds, and `M` turns it off.
The look is deliberately old-arcade: pinball is built like a 3D Pinball / Space
Cadet table (painted playfield, chrome rails, plastic bumper caps, an instruction
card on the backglass), snake is a smooth tapered serpent on a glass board with
glowing wrap gates, and mini golf is a top-down course with mown stripes,
bunkers, trees, sleeper edging and a waving flag. Snake's board is deliberately
translucent, so the Plasma wallpaper really shows through the glass. The static
art of each playfield
is painted once into an offscreen canvas and then blitted, so it stays cheap on
a Raspberry Pi.
`game-open` also passes the current Plasma wallpaper (blurred, cached in
`~/.cache/cleanbigscreen`) as `?bg=`, so the playfield floats over the TV's own
background instead of sitting in a black rectangle.

| | |
|---|---|
| ![Mini golf with two players](docs/screenshots/13-minigolf-en.jpg) | ![Mini golf, player select](docs/screenshots/14-minigolf-setup-en.jpg) |

* **Offline and identical everywhere.** `pwa/games/*.html` is one self-contained
  file per game (`requestAnimationFrame`, canvas 2D, `localStorage` for the best
  score). No CDN, no fonts to download — the same files run on x86_64 and on a
  Raspberry Pi.
* **Remote and airmouse first.** Nothing needs a mouse pointer except mini golf,
  and there the pointer sets the direction while the button only works the power
  meter — you never have to drag, which is exactly what an airmouse cannot do.
  Nothing needs a keyboard shortcut that a TV remote cannot send. Big targets,
  big text, no menus.
* **One window at a time.** `game-open <game>` starts the game in kiosk Chromium
  in its own profile (`~/.local/share/webapps/games`), so it never fights with
  the streaming web apps. A playing radio keeps playing; another TV app is closed
  first.
* **Language.** The games follow the desktop language like the rest of the UI:
  `game-open` adds `?lang=nl-NL` (or whatever the session is) to the page and the
  game picks it up, falling back to `navigator.language`. English is the default.
* **The row** is not a hand-written list: it shows **every application on the
  box whose desktop entry has `Game` in its `Categories`** — the three included
  games, your Steam library, Flatpak games, RetroArch, whatever is installed. A
  new game therefore appears by itself; install it and it is in the row. Games
  you never play can be hidden one by one in the settings app, and
  `config/tiles.json` keeps that list:

```json
"games": [
  { "name": "Pinball",   "icon": "game-pinball",  "desktop": "Game-Pinball.desktop" },
  { "name": "Snake",     "icon": "game-snake",    "desktop": "Game-Snake.desktop" },
  { "name": "Mini golf", "icon": "game-minigolf", "desktop": "Game-Minigolf.desktop" }
],
"hidden": [ "Game-Snake.desktop" ]
```

  The `games` list is what the settings app and `cbs-json` use to name the three
  bundled games; the row itself follows `Categories=Game`.

Adding your own game is the same as adding a web app: drop
`pwa/games/mygame.html` and `desktop-files/Game-Mygame.desktop.in` with
`Exec=@BIN@/game-open mygame` and `Categories=Game;`, add an icon in
`icons/`, run `./install.sh --update` and it shows up in the row.

## Settings app

![The settings app](docs/screenshots/15-settings-en.jpg)

`CleanBigscreen settings` is reachable three ways, all with the remote:

1. **the gear in the top bar**, right next to Plasma's own settings icon;
2. **the sidebar** (Meta key): *CleanBigscreen settings*, just above *Settings*;
3. its own tile in the *CleanBigscreen* row and in the Applications row.

It is a full-screen page made for a couch, not a desktop dialog: everything is
driven by the arrow keys and Enter — there is no Tab anywhere, because a TV
remote does not have one. The tiles are the real application icons at TV size,
channels and stations get their own colour, and the whole thing uses the logo's
palette (coral, green, amber) with the logo itself in the header.

| Key | Action |
|---|---|
| `←` `→` `↑` `↓` | move between tiles (left/right wraps around, past the first tile you land on *Add app*) |
| `↑` on the top row | to the row tabs above: `←` `→` picks *Local streaming* / *Free streaming* / *Live TV* / *Radio* / *Games*, `↓` or `Enter` drops back into the tiles |
| `→` past the last row tab | to the *Import* / *Export* / *Restart home screen* / *Close* buttons (`←` `→` between them, `Enter` presses) |
| `Enter` / `Space` | show or hide a game; **edit** a channel or station; open *Add app* |
| `Delete` / `Backspace` | remove the selected tile, channel or station |
| `A` or `+` | add (application picker, or the channel/station form) |
| `R` | restart the home screen (same as the button top right) |
| `Esc` | save and close |

So the whole app is one loop of arrows plus one button: tiles → up → row tabs →
right → buttons, and back down again. While a channel or station form is open
the same two keys do the rest: `↑` `↓` walks name → group → url → Save →
Cancel, `Enter` saves, `Esc` cancels.

What it changes:

* **Local streaming / Free streaming** — add and remove tiles (reorder with
  `↑`/`↓`), from the list of everything installed on the box. Written to
  `config/tiles.json`.
* **Live TV** — the channel picker behind the *Live tv* button: add a channel,
  edit its name/group/URL, delete it, or reorder. Written to
  `config/channels.json`. Every channel gets a coloured tile with its initial,
  so a row of 19 channels stays readable from the couch.
* **Radio** — the stations in the radio player, same editor, written to
  `config/radio.json` (`id`, `name`, `sub`, `color`, `stream`).
* **Games** — the row is built from the installed applications, so tiles cannot
  be added by hand; instead every game can be **hidden** (unchecked) without
  uninstalling it. The hidden list also lives in `config/tiles.json`.
* **Import / Export** — see [Sharing rows](#sharing-rows-with-the-community).
* **Restart home screen** — `systemctl --user restart plasma-plasmashell`, so a
  change is visible immediately instead of after a reboot.

Every save writes a timestamped backup next to the file
(`tiles.json.bak-cbs-<date>`), so a wrong click never costs you your setup.
Nothing listens on the network: `cbs-settings` starts a small Python server on
**127.0.0.1** with a random port and a random token in the URL path
(`http://127.0.0.1:<port>/t/<token>/`), opens Chromium on that one URL and kills
the server when the window closes. The page only exists while you are in it.

The app appears in the CleanBigscreen row because of
`config/tiles.json` → `system`, so you can move or remove that tile like any
other:

```json
"system": [
  { "name": "Settings", "icon": "preferences-system", "desktop": "CleanBigscreen-Settings.desktop" }
]
```

* **Nothing to install by hand.** `install.sh` symlinks `cbs-settings` and
  `cbs-settings-serve` into `~/.local/bin`, renders
  `CleanBigscreen-Settings.desktop` and serves `pwa/settings/index.html`
  straight from the checkout (the same file `git pull` updates).
  `cbs-settings` is also a normal command, so you can start it from a terminal.
  The top-bar icon and the sidebar entry live in the homescreen plasmoid
  (`ui/indicators/CleanBigscreen.qml` and `ui/homeoverlay/MainColumn.qml`), so
  they come with the fork and need no extra setup.

### Sharing rows with the community

A row is just data, so it travels well. **Export** writes two files into
`~/Downloads` (or `$HOME` on a box without a Downloads folder):

```
cleanbigscreen-20261207-025519.csv
cleanbigscreen-20261207-025519.json
```

The JSON is a full snapshot (all rows + the hidden list); the CSV is one line per
tile, channel or station, and every webapp carries its URL, so someone else can
rebuild it:

```csv
kind,name,sub,color,url,desktop,icon
local,VRT MAX,,,https://www.vrt.be/vrtmax/,WebApp-VRTMAX.desktop,webapp-vrt-max
streaming,Plex,,,https://watch.plex.tv/,WebApp-Plex.desktop,webapp-plex
channel,MTV Live,MTV,#ff0066,https://example.org/mtv,,
radio,Radio Caroline,Oldies,#22c55e,https://example.org/caroline.mp3,,
```

**Import** takes the newest `cleanbigscreen*.json` / `*.csv` (also
`tiles*`, `channels*`, `radio*`) it can find in, in this order:

```
~/.local/share/cleanbigscreen/import/   ← drop a file here, easiest
~/Downloads/
~/Desktop/
$HOME
```

and writes the rows it finds back into the matching config, with a timestamped
backup first. Rows in the file **replace** the rows on the box (it is not a
merge), so export first if you are unsure.

The nice part for sharing: if an imported webapp tile points at a `.desktop`
that does not exist yet, the importer **creates it** — `Exec=…/webapp-open <url>`,
the icon you listed, a `StartupWMClass` — so a CSV from someone else really
works instead of adding dead tiles. `install.sh` does not need to run again; the
tile opens straight away.

So a community "app pack" is a five-line CSV in a gist:

1. copy the block above into `~/Downloads/cleanbigscreen-mypack.csv`;
2. press **Import** in the settings app;
3. press **Restart home screen** and the tiles are there, clickable.

| | |
|---|---|
| ![Games row with hidden games](docs/screenshots/16-settings-games-en.jpg) | ![Adding an app](docs/screenshots/17-settings-add-en.jpg) |

## Install

### x86_64 — Fedora KDE or Nobara

```bash
sudo dnf install -y git && git clone https://github.com/Roppie/CleanBigscreen.git ~/CleanBigscreen && ~/CleanBigscreen/install.sh && systemctl --user restart plasma-plasmashell.service
```

### Raspberry Pi 4/5 — Raspberry Pi OS (64-bit, with desktop)

```bash
sudo apt update && sudo apt install -y git && git clone https://github.com/Roppie/CleanBigscreen.git ~/CleanBigscreen && ~/CleanBigscreen/install.sh && systemctl --user restart plasma-plasmashell.service
```

Then log in to the streaming services: open each tile once. Those logins stay in
`~/.config/chromium` and are **not** in the repo.

### Options

```bash
./install.sh                 # full install (asks sudo for packages)
./install.sh --no-packages   # user files only, no sudo
./install.sh --update        # after a git pull: refresh symlinks/configs
./install.sh --dry-run       # show what would happen
./install.sh --force         # also replace existing (non-symlink) files
./uninstall.sh               # undo everything, back-ups are restored
./uninstall.sh --purge       # … and delete the checkout + generated files
```

Existing files are backed up once as `<name>.bak-cbs-<date>`; `uninstall.sh`
puts them back.

## What the script does

1. **Architecture** via `uname -m`, **distro** via `/etc/os-release`
   (`dnf` for Fedora/Nobara, `apt` for Debian/Pi OS).
2. **Packages**: `plasma-bigscreen`, `git`, `chromium`, `curl`, Widevine
   (`chromium-widevine-helper` on Fedora, `libwidevinecdm0` on Pi OS),
   `kdotool`, ImageMagick. `plasma-remotecontrollers` is optional (on Fedora
   only available from a COPR).
3. **Checkout** in `~/.local/share/cleanbigscreen` (or `$CBS_ROOT`), then
   **symlinks** — no copies, so `git pull` + `install.sh --update` takes effect
   immediately.
4. **Configs** from `config/*.json` to `~/.config/cleanbigscreen/` (symlinked:
   edit the JSON and restart the plasmashell).
5. **`.desktop` files** are rendered (`@BIN@`, `@HOME@`, `@DATA@`, `@REPO@`)
   into `generated/applications` and symlinked — that is also how the
   *CleanBigscreen settings* launcher reaches the top bar and the sidebar.
6. **Radio player**: `config/radio.json` → `pwa/html/radio-player.generated.html`.
7. **Translations**: `locale/*.po` → `.mo` in `~/.local/share/locale/<lang>/LC_MESSAGES/`
   (with `tools/po2mo.py`, so `msgfmt` is not required).
8. **`systemd --user`**: `cleanbigscreen-update.timer` (+ service),
   `verderkijken-refresh.timer`, `radio-nowplaying.service`, `dvd-play.service`.

Nothing outside `$HOME` is touched, and the only system Plasma file that gets
replaced is one *user override* of the homescreen plasmoid — remove
`~/.local/share/plasma/plasmoids/org.kde.bigscreen.homescreen` and you are back
to stock Plasma Bigscreen (that is also what `uninstall.sh` does).

### Where things land

```
~/.local/share/cleanbigscreen/         checkout (+ generated/, app icons)
~/.local/share/cleanbigscreen/pwa/games/   the three HTML5 games
~/.local/share/cleanbigscreen/pwa/settings/ the settings page
~/.local/bin/{webapp-open,radio-open,game-open,cbs-settings,cbs-settings-serve,
              cbs-json,verderkijken-json,nieuw-json,…}
~/.config/cleanbigscreen/              → config/ from the repo
~/.local/share/plasma/plasmoids/org.kde.bigscreen.homescreen
~/.local/share/plasma/plasmoids/org.cleanbigscreen.verderkijken
~/.config/systemd/user/cleanbigscreen-update.{service,timer}
~/.config/environment.d/50-cleanbigscreen.conf
~/.local/share/locale/nl/LC_MESSAGES/cleanbigscreen.mo
```

## Your own channels and tiles

Everything region-specific lives in JSON, not in QML:

| File | Contents |
|---|---|
| `config/channels.json` | live tv channels: `name`, `sub`, `color`, `url` |
| `config/radio.json` | radio stations: `id`, `name`, `sub`, `color`, `stream` |
| `config/tiles.json` | tiles per row (`local`, `streaming`, `system`, `games`): `name`, `icon`, `desktop`, plus `hidden` (games switched off in the settings app). Easiest to edit in the [settings app](#settings-app) |
| `config/settings.json` | priorities, limits, refresh interval, extra Chromium flags |

Adding a channel is one line — but you do not have to touch the file:

```json
{ "name": "BBC One", "sub": "Live", "color": "#b80000", "url": "https://www.bbc.co.uk/iplayer/live/bbcone" }
```

The easy way is the [settings app](#settings-app) → *Live TV* → *Add channel*,
where the same line is three fields on screen. The file is still the truth, so
either way works:

```bash
$EDITOR ~/.config/cleanbigscreen/channels.json   # of de settings-app gebruiken
systemctl --user restart plasma-plasmashell.service
```

Same for a radio station (`stream` instead of `url`) and for the streaming
tiles. Do you want to share what you made? Use **Export** — the CSV it writes is
exactly the format the [community](#sharing-rows-with-the-community) imports.

New web app? Drop a `desktop-files/WebApp-*.desktop.in` in the repo
(`Exec=@BIN@/webapp-open <url>`, `Icon=webapp-…`) and a 512px icon in `icons/`.
`install.sh` renders and symlinks it, and generates the smaller icon sizes with
ImageMagick.

To make a **fork**:

```bash
# on GitHub: Fork → then locally
git clone https://github.com/Roppie/CleanBigscreen.git
cd CleanBigscreen
$EDITOR config/channels.json config/radio.json config/tiles.json
git commit -am "my own channels" && git push
```

And on the box:

```bash
git -C ~/.local/share/cleanbigscreen remote set-url origin https://github.com/Roppie/CleanBigscreen.git
systemctl --user start cleanbigscreen-update.service
```

## x86_64 vs ARM64

| | x86_64 (laptop/mini-pc) | ARM64 (Pi 4/5) |
|---|---|---|
| Packages | dnf: `chromium`, `chromium-widevine-helper` | apt: `chromium`, `libwidevinecdm0` (non-free) |
| Video | VAAPI as it already worked | VAAPI/V4L2 flags via `chromium-lib.sh` |
| Widevine (Netflix-style DRM) | works | often not; VRT MAX/VTM GO/Play work, DRM services fall back to the web app |
| Plex | Plex HTPC (flatpak) if present | always the Plex web app (`plex-htpc` falls back automatically) |
| Native apps without an ARM build | used | replaced by the web app tile |

The architecture and distro differences live in `install.sh` and
`pwa/bin/chromium-lib.sh`; the rest of the code is identical.

## Language (i18n)

The QML uses **English** strings as `msgid`:

```qml
i18nd("cleanbigscreen", "Continue watching")
```

`locale/nl.po` holds only the Dutch translation. During installation it is
compiled into `~/.local/share/locale/nl/LC_MESSAGES/cleanbigscreen.mo`.

* **English desktop** → no catalogue for `en` → you simply see the English
  text. Nothing is "translated" into Dutch.
* **Dutch desktop** → the `.mo` is found → "Verder kijken".
* Any other language → English (until someone adds a `<lang>.po`; PRs welcome).

Every string CleanBigscreen itself adds is listed in
`locale/cleanbigscreen.pot` (10 strings: rows, tiles, search placeholder, settings entry).

The **web apps and the radio player** follow the session language too. Chromium
remembers its language in the profile, so without help a web app stayed in the
old language after you changed the desktop language. That is why `radio-open`
and `webapp-open` pass it explicitly:

```bash
--lang=nl-NL                                       # Chromium itself
file:///…/radio-player.generated.html?lang=nl-NL   # the radio player
```

The radio player reads that `?lang=` parameter and falls back to
`navigator.language` in a normal browser; the games do the same (`?lang=` on the
game URL). Chromium's "translate this page?" bubble never appears: the flag
`--disable-features=Translate,TranslateUI` is passed, and on distributions whose
Chromium wrapper already adds its own `--disable-features` (Fedora/Nobara) the
translation offer is also switched off in the profile itself
(`translate.enabled=false`, via `cbs_chromium_disable_translate` in
`chromium-lib.sh`). Nothing is ever translated behind your back.

Channel names and subtitles are **data**, not UI: they come from
`config/channels.json` and `config/radio.json` and stay exactly as you type them.
Note that the **clock's date** follows the Plasma region settings
(System Settings → Regional & Language), not the UI language — an English UI can
therefore show "zondag 6 december".

| English | Dutch |
|---|---|
| ![English](docs/screenshots/01-home-en.jpg) | ![Dutch](docs/screenshots/06-home-nl.jpg) |

Adding a language: copy `locale/nl.po` to `locale/de.po`, translate, done.

## Remote control

| Key | Action |
|---|---|
| arrows | navigate |
| Enter | open / select |
| Back / Esc | close overlay |
| Meta (Windows key) | sidebar: Home, Search, Live tv, Radio, Settings |
| typing | opens the search overlay with your text |
| `v` / `←` `→` in the radio player | visualisation / station |

A normal IR TV remote works through `plasma-remotecontrollers` (optional). An
HDMI-CEC remote is seen by the kernel as a keyboard and works out of the box.

## Automatic updates

`cleanbigscreen-update.timer` starts 2 minutes after boot and then every 6 hours:

```
git -C ~/.local/share/cleanbigscreen pull --ff-only
/bin/bash ~/.local/share/cleanbigscreen/install.sh --update
```

With `Nice=15` and `IOSchedulingClass=idle`, so Plasma Bigscreen is not slowed
down while booting. To force a run:

```bash
systemctl --user start cleanbigscreen-update.service
journalctl --user -u cleanbigscreen-update -n 30
```

## Privacy

This repo contains **no** personal data. What stays local and is rejected by
`.gitignore`:

* Chromium profiles: cookies, `Login Data`, history, cache, Local Storage
* service account JSON, `*.pem`, `.env`, API tokens
* wifi profiles (`system-connections/`), `machine-id`
* generated files (`*.generated.html`, `*-seen.json`, `nowplaying.js`)
* back-ups (`*.bak-*`)

Check it yourself before pushing:

```bash
git grep -nEi "cookie|token|password|api[_-]?key|/home/|192\.168\." || echo "clean"
```

The screenshots in `docs/screenshots/` come from the actual box. The watchlist
is visible on purpose — that *is* the feature — but there is no ip, hostname,
account name or e-mail address in them.

## Troubleshooting

| Symptom | Fix |
|---|---|
| Black screen / no widgets after install | `systemctl --user restart plasma-plasmashell.service` (never restart `plasma-kwin_wayland`) |
| "Continue watching" stays empty | run `~/.local/bin/verderkijken-json` by hand; watch `journalctl --user -f` |
| Changing channels has no effect | the JSON lives in `~/.config/cleanbigscreen/`; restart the plasmashell afterwards |
| Import says “No import file” | put `cleanbigscreen-*.csv` or `.json` in `~/Downloads` or `~/.local/share/cleanbigscreen/import/`, then press Import again |
| An imported tile does nothing | the row needs a `.desktop`; the importer makes one when the CSV has a `url`. Check `~/.local/share/applications/` |
| A channel or station plays nothing | the settings app wants an `http(s)://` address; the Live tv picker and radio player use it verbatim |
| No DRM video (Netflix, …) | Widevine is missing: Fedora `chromium-widevine-helper`, Pi OS `libwidevinecdm0` |
| Radio player shows the old list | `./install.sh --update` (regenerates `radio-player.generated.html`) |
| Pi 4/5 plays 1080p choppy | check that `chromium-lib.sh` passes the VAAPI flags (`uname -m`) |
| `plasma-remotecontrollers` not found | optional; on Fedora only via COPR |

## Licence

MIT for the repo (see `LICENSE`). The QML in
`pwa/plasmoid/org.kde.bigscreen.homescreen` is derived from KDE's
plasma-bigscreen and stays **GPL-2.0-or-later**. Screenshots: my own work.

## Thanks

KDE Plasma Bigscreen, `plasma-remotecontrollers`, and the people behind
`kdotool`, `dotool` and `spectacle`.
