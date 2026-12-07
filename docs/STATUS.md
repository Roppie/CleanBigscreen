<!--
  Technical logbook of the CleanBigscreen project: why certain choices were made
  (Widevine, geo-blocks, SPA snapshots, priorities, the repo conversion).
  Documentation, not an installation guide. Personal data (ip,
  user, password) has been replaced by placeholders.
-->

# CleanBigscreen — status & handoff

Last updated: 2026-12-06 (repo CleanBigscreen + install.sh for x86_64/ARM64)
Machine: `<user>@<box-ip>` (hostname and password omitted), plasmoid
`org.kde.bigscreen.homescreen` as a **user override** in
`~/.local/share/plasma/plasmoids/`.

## Where everything lives

| File | Role |
|---|---|
| `contents/ui/main.qml` | root containment; swallows bare keypresses and opens the search overlay; BackHandler guards |
| `contents/ui/search/SearchOverlay.qml` | transparent search overlay in the widget window (z:1000) |
| `contents/ui/search/SearchTextField.qml` | search field, black plate 0.55 alpha, white border on focus, 32px |
| `contents/ui/search/SearchListView.qml` | Milou.ResultsView, white 28px text, 18px subtext at 0.72 alpha |
| `contents/ui/search/SearchWindow.qml` | **old** separate LayerShell version, no longer used |
| `contents/ui/live/LiveOverlay.qml` | live TV channel picker (11 channels, GridView 5 columns) |
| `contents/ui/indicators/Live.qml` | TV icon in the top right corner |
| `contents/ui/indicators/Search.qml` | now sends `searchRequested()` instead of `Plasmoid.openSearch()` |
| `contents/ui/HomeHeader.qml` | Search/Live/Favorites chain + signals |
| `contents/ui/HomeScreen.qml` | `firstFocusItem` for focus restore, `maxHeight` budget |
| `contents/ui/homeoverlay/MainColumn.qml` | sidebar with a "Live tv" ("Live TV") button, everything transparent |
| `contents/ui/launcher/DelegateListView.qml` | null guard in `onCurrentIndexChanged` |
| `$HOME/.local/share/verderkijken/VerderKijkenRow.qml` | shared row component "Verder kijken" ("Continue watching") / "Nieuw" ("New") |
| `~/.local/share/verderkijken/*.py` (verderkijken-json, nieuw-json) | data helpers + caches |

## What has been fixed

### Language (i18n): English is the source, Dutch the translation

The QML used hardcoded Dutch texts ("Verder kijken" / "Continue watching",
"Zoeken…" / "Search…"), so an English desktop still got Dutch. Now English is the
`msgid` (`i18nd("cleanbigscreen", "Continue watching")`) and the Dutch translation
lives in `locale/nl.po` → `~/.local/share/locale/nl/LC_MESSAGES/cleanbigscreen.mo`.
Without a catalogue for the active language the English text stays; so there is no
route by which an English desktop gets to see Dutch.

Two things turned out not to be in QML and were fixed separately:

- **Radio player (HTML)**: "Verbinden…" ("Connecting…") and "Stream niet
  bereikbaar" ("Stream unreachable") were hardcoded in the JS. They are now in the
  `TEXT` table (`en`/`nl`).
- **Chromium**: a webapp remembers the language in its profile. Tested by hand:
  `LANG=en_GB` + plasmashell restart gave an English UI, but the radio player
  stayed Dutch and Chromium offered "Dutch → English". That is why `radio-open` and
  `webapp-open` now pass the session language explicitly (`cbs_lang_tag()` in
  `chromium-lib.sh`): `--lang=nl-NL` and `?lang=nl-NL` in the player URL.
  `--disable-features=Translate,TranslateUI` removes the translate bubble.

The date in the clock follows the Plasma region settings, not the UI language: an
English UI can therefore show "zondag 6 december" ("Sunday 6 December"). Channel
names/subtitles come from `config/*.json` and are data, not UI.

### Search (KRunner hijack)
`DesktopView::handleKRunnerTextInput()` in plasmashell sent every single letter to
`org.kde.krunner` (black KRunner plate). Fixed by:
- root `Keys.onPressed` in `main.qml` swallows plain text and calls
  `searchOverlay.showOverlayWithText(event.text)` — so the first letter is not lost;
- `indicators/Search.qml` + sidebar call `searchOverlay.showOverlay()` via
  `searchRequested` → HomeHeader → HomeScreen → main.qml (no more `Plasmoid.openSearch()`);
- no longer opening a second overlay when one is already active;
- Escape/Back closes and puts focus back on `VerderKijkenRow.focusStrip()`.

Proven with `dbus-monitor`: `krunner calls: 0`. Confirmed by the user: "it seems to work".

### Live TV (Flemish channels)
Streams are login/geo-walled: VRT MAX via `login.vrt.be`/`sso.vrt.be` (clientId
`vrtnu-site`), VTM GO redirects to `login.dpgmedia.be?client_id=vtm-go-web`, Play/WTV
are also behind a login. `yt-dlp 2026.11.23` can extract neither page
(`Unsupported URL`), not even with cookies.

Solution: `LiveOverlay.qml` shows 11 small channels (Eén, Canvas, Ketnet, Sporza,
VRT NWS, VTM 1–4, Play, WTV) and on Enter starts:

```
/usr/lib64/chromium-browser/chromium-browser.sh --profile-directory=Default \
    --start-fullscreen --app="<live-url van de zender>"
```

So the existing Chromium profile with the existing logins, fullscreen (no `--kiosk`,
F11 keeps working). Entry points: TV icon top right and "Live TV" in the sidebar.

## Open items
- Designating each channel once on the real TV (VRT MAX / VTM GO / Play / WTV).
- "Continue watching": only Stremio resumes reliably; Kodi is installed but has no
  library yet, so the Kodi reader doesn't produce any cards there yet.
- Check whether the other popups (Settings/Volume/Wifi, Shutdown, PairWindow,
  FavoritesManager) no longer have black plates.
- Visually check the launcher grid after the IconDelegate rewrite.

## Debug helpers on the box
- `/tmp/rssh` — ssh wrapper with askpass (`SSH_ASKPASS_REQUIRE=force`)
- `/tmp/shot.sh <out>` — spectacle screenshot (note: if the TV goes into standby the
  screencast delivers flat black frames, ~10 kB PNG; that is not a bug in the widget)
- `/tmp/key.sh <key> [n]` — key injection via dotool (`esc`, `up`, `down`, `left`,
  `right`, `enter`)
- Restarting after QML changes: `systemctl --user restart plasma-plasmashell.service`

## Resuming the session
CLI: `goose session -r --name "Plasma Bigscreen widget: zoek + live tv"`
Desktop: Session History → "Plasma Bigscreen widget: zoek + live tv" → Resume.

Full transcript: `plasma-bigscreen-sessie-20261203_2.md` (same directory).

---

## Session 2026-12-05 — focus and controller fix (goose)

### 1. Controller no longer did anything (incl. VacuumTube)
`plasma-bigscreen-envmanager` generates `~/.config/plasma-bigscreen/kwinrc` at every
login (that is an XDG_CONFIG_DIRS directory, entries are `[$i]` = immutable) with
`gamecontrollerEnabled[$i]=false`. That is the KWin plugin `gamecontroller.so`; in
6.7.5 controller handling lives in KWin, no longer in the bigscreen shell itself. So
no gamepad at all.

Fix: `~/.local/bin/plasma-bigscreen-envmanager` (user wrapper, sits before
`/usr/bin/...` in PATH) runs the real envmanager and then sets
`gamecontrollerEnabled[$i]=true`. Proven after reboot: `supportInformation` →
*Loaded Plugins* contains `gamecontroller`,
`grep -c gamecontroller /proc/$(pidof kwin_wayland)/maps` = 4.

### 2. "Typing opens search" and "can't type anything in the VTM login field" = one cause
The user KWin script `~/.local/share/kwin/scripts/fullscreen-apps-bigscreen` hooked
`workspace.windowActivated` to `restoreShellFocus()`, and `anyAppVisible()` filtered
on `w.visible && !w.hidden`. For a fullscreen app on the screencast output that gave
false, so on EVERY activation the focus jumped straight back to plasmashell. Result:
no app could keep focus → all keys went to the shell (search overlay), so also nothing
in the VTM login field. Made visible with `kdotool getactivewindow`: the active window
was plasmashell while VacuumTube was playing fullscreen.

Fix (in that script): `anyAppVisible()` ignores visible/hidden and skips plasmashell;
the `windowActivated` hook has been removed (only `windowRemoved` remains).
Proven: VacuumTube/chromium stays active (also 6 s later), typing works in the
YouTube TV search, in the KWallet field and in the VTM GO e-mail field; homescreen
still has type-to-search.

Defensively also in `main.qml` of the homescreen override: `Keys.onPressed` does
nothing any more if `!root.Window.active`.

### 3. Helpers & lessons
- `dnf install kdotool`: `kdotool search --name ""`, `getactivewindow`, `getwindowname`,
  `windowactivate` — best way to debug focus.
- Key injection: `printf "typedelay 150\ntype abc\n" | sudo dotool`. Note: dotool types
  a US layout, so on an AZERTY remote characters come out differently (test artefact,
  not a bug).
- Screenshot: `WAYLAND_DISPLAY=wayland-0 QT_QPA_PLATFORM=wayland spectacle -b -f -n -o x.png`.
  ~10 kB PNG = TV in standby (flat frames), not a widget problem.
- **NEVER** `systemctl --user restart plasma-kwin_wayland.service`: the service inherits
  `WAYLAND_DISPLAY=wayland-0`, KWin then starts nested ("automatically choosing
  Wayland"), cannot get DRM and the session is broken. Only reboot — autologin is in
  `/etc/plasmalogin.conf` (User=<user>, plasma-bigscreen-wayland.desktop).
- KWallet asks for the wallet password as soon as Chromium wants to save something;
  that window also appears on the TV and blocks the app until it is clicked away.
  Open item.

### Backups from today
- `~/.config/plasma-bigscreen/kwinrc.bak-manual`
- `.../bigscreen.homescreen/contents/ui/main.qml.bak-gate`
- `.../kwin/scripts/fullscreen-apps-bigscreen/contents/code/main.js.bak-focus`
- `~/.config/kwinrc` has been changed (SeparateScreenFocus=false, ActiveMouseScreen=true,
  FocusStealingPreventionLevel=0) — didn't help with the focus problem, is harmless.

### 4. Live TV links and VacuumTube deep links (session 2026-12-05, later that evening)
**Live channels:** the old paths were 404s inside the SPA ("Deze pagina lijkt
verloren" / "This page seems lost"). `LiveOverlay.qml` (backup:
`LiveOverlay.qml.bak-urls`) now has verified URLs:
- VRT 1 `https://www.vrt.be/vrtmax/livestream/video/vrt1/`
- VRT CANVAS `.../livestream/video/vrt-canvas/`
- Ketnet `.../livestream/video/ketnet/`, Ketnet JR `.../livestream/video/ketnet-jr/`
- Sporza `https://sporza.be/nl/live/`
- VTM 1-4 `https://vtm.be/vtmgo/live-kijken/vtm{,2,3,4}` (2-4 ask for a VTM GO login)
- Play `https://www.play.tv/live-kijken/play` (not the overview page)
- Red Bull TV `https://www.redbull.com/int-en/tv`, PBS `https://www.pbs.org/livestream/`
- WTV unchanged; **VRT NWS has been removed**: VRT MAX has no livestream path for it
  (only vrt1, vrt-canvas, ketnet, ketnet-jr). The radio/TV guide confirms this.

**VacuumTube deep link:** `webapp-open` rewrote YouTube links to
`https://www.youtube.com/tv#/watch?v=<id>`. That ignores VacuumTube (start page or a
random video). Proven with `https://www.youtube.com/watch?v=qb2ngsLuFd8` →
Iron Man trailer played; with the `/tv#/watch` form it didn't. Fix: pass the ordinary
watch URL (only `youtu.be/<id>` is converted). Backups: `webapp-open.bak-vt`, `.bak-vt2`.
Second cause: VacuumTube is single-instance; a second `flatpak run` with a URL argument
just opens the existing instance. `webapp-open` now kills a running instance first.
Tested via the script itself: `webapp-open ...watch?v=-YEo4K3UcRk` → correct video.

**Pitfalls for testing remotely:** VacuumTube only starts with `DISPLAY=:0` and
`XAUTHORITY=/run/user/1000/xauth_*` (otherwise no X11 window) and takes ~50 s.

### 5. "Continue watching" expanded with VacuumTube (session 2026-12-05)
Only videos that have been opened in VacuumTube **on this machine** via
`webapp-open`. VacuumTube resumes the position itself with the same link, so a URL is
enough; there is no percentage, hence `pct: 0` and no progress bar (deliberate).

- **`~/.local/bin/vt-history`** (new, python3): `add <url>` writes
  `~/.local/share/verderkijken/vacuumtube.json` (max 60, most recent first, dedupe
  on id) with title/channel via YouTube oEmbed (no API key) and poster
  `https://i.ytimg.com/vi/<id>/hqdefault.jpg`. `list` prints the JSON.
- **`webapp-open`**: calls `vt-history add "$vurl"` before starting (background),
  so every VacuumTube start is remembered. Backup: `webapp-open.bak-vt3`.
- **`verderkijken-json`**: new source `build_youtube_items()` → cards with
  `source: "VacuumTube"`, `cmd: webapp-open <watch-url>`. Backup: `.bak-yt`.
  The row sorts on `lastWatched`, so fresh videos come first (max 4 per source).

Tested: helper → data → row shows the card (Iron Man) first → click on the card →
VacuumTube opens and plays the right video.

Videos you click inside the YouTube webapp itself now also end up there: `vt-history sync`
reads the Chromium history of the webapp profile (last 72 hours) and tops up the list;
`verderkijken-json` calls that sync before reading. On top of that, Continue watching
refreshes automatically as soon as the row gets focus (max. 1x per minute).

## 6 December 2026 - native VacuumTube removed

- `flatpak uninstall rocks.shy.VacuumTube` (system install, via sudo). The app can no
  longer be started anywhere; the name VacuumTube no longer appears in the UI.
- Favourite "YouTube" stays: `~/.local/share/applications/rocks.shy.VacuumTube.desktop`
  is now a standalone desktop file (no more `X-Flatpak`) with
  `Exec=~/.local/bin/webapp-open https://www.youtube.com/tv`, `StartupWMClass=webapp-youtube-tv`.
- Icon saved before the uninstall: `~/.local/share/icons/hicolor/scalable/apps/youtube-tv.svg`
  (+ 128x128 png), so the tile doesn't turn into a generic icon.
- `~/.config/bigscreen-favs` [Favs][0] updated: name=YouTube, icon=youtube-tv,
  entryPath=webapp-open (was still on `flatpak run ... startvacuumtube`).
- Tested: tile in Favorites -> Enter -> Chromium with `--app=https://www.youtube.com/tv`,
  TV user agent, profile `~/.local/share/webapps/youtube` and the Leanback UI.
- Appdata `~/.var/app/rocks.shy.VacuumTube` (73 MB) has been left in place in case you
  want something back; free to clean up with `rm -rf`.

## 6 December 2026 - search and Live TV button fixed

When restoring `HomeScreen.qml` to the stock version, the two pass-through lines to
`main.qml` had disappeared: `HomeHeader` emits `searchRequested` / `liveTvRequested`,
but nobody connected them to the HomeScreen's signals, so `main.qml` never opened the
overlays. In the `HomeHeader` block of `HomeScreen.qml` there is now:

    onLiveTvRequested: root.liveTvRequested()
    onSearchRequested: root.searchRequested()
    downTarget: launcher

The last one makes 'down' from the header bubbles go back into the launcher (before
that the button did nothing). Tested: arrow up -> search bubble -> Enter gives the
search overlay, arrow right + Enter gives the Live TV channel picker, Esc closes both
and puts the focus back on Continue watching. Backup: `HomeScreen.qml.bak-header`.

## 6 December 2026 - New cards now open the right page

Previously a card in "Nieuw" ("New") always opened the app's start page (VRT MAX,
VTM GO, Play). Now a deep link is determined per programme in `nieuw-json`:

- **VTM GO**: catalogue of all programmes (slug + uuid) from
  `https://www.vtmgo.be/vtmgo/storefront/main` (bot user agent, ~446 programmes,
  cache `~/.cache/verderkijken/vtm-programs.json`, 12 hours) ->
  `https://www.vtmgo.be/vtmgo/<slug>~<uuid>`. Without an exact match a
  fuzzy search is done (difflib, cutoff 0.9).
- **VRT MAX**: no readable programme URLs (the A-Z slug is far from always right,
  e.g. `de-slimste-mens-ter-wereld` doesn't exist). Hence
  `https://www.vrt.be/vrtmax/zoeken/?q=<naam>`: the search field is already filled
  in and the results are on screen straight away.
- **Play**: catalogue from the sitemap (`sitemap.xml` + 10 pages, ~1,1 MB,
  cache `~/.cache/verderkijken/play-programs.json`, 12 hours) ->
  direct episode link
  `https://www.play.tv/video/<slug>/<slug>-s<seizoen>/<slug>-s<seizoen>-aflevering-<nr>`.
- No match -> just the old start page (e.g. "The Paddock Podcast", a
  TVmaze entry that doesn't exist on Play).

Slugs are normalised (`&` both as " en " and omitted, accents stripped).
Tested: VTM link opened the "De Mutti's" programme page in Chromium, VRT link opened
the search results for "SPLIT". Backup: `nieuw-json.bak-deeplinks` /
`nieuw-json.bak-playcat`.

## 6 December 2026 - VRT MAX cards open the episode itself

VRT MAX has no public API and only serves an SPA shell, so you can't check a
programme URL cheaply. That's why the URL is determined once per programme with a
headless Chromium and then read from the cache
(`~/.cache/verderkijken/vrt-programs.json`).

URL forms (supplied by the user):

    programma : https://www.vrt.be/vrtmax/a-z/<programmaslug>/
    aflevering: https://www.vrt.be/vrtmax/a-z/<programmaslug>/<seizoen>/<afleveringsslug>-s<seizoen>a<aflevering>/

Two different slugs: the programme slug leaves out full stops
(`F.C. De Kampioenen` -> `fc-de-kampioenen`), the episode slug turns every
character into a hyphen without merging (`f-c--de-kampioenen`). Both are
tried, with and without "&"->"en", first the episode and then the programme page.
If neither exists -> the search page with `?q=` (always works).

Only the systemd refresh does that check (`Environment=NIEUW_RESOLVE=1` in
`verderkijken-refresh.service`, 4 checks in parallel); the widget itself reads the
cache and therefore stays fast (13 s). Result on the first run: 9 of the 12
VRT cards got an episode link, 3 fall back to the search page (incl.
"EERLIJK!?" isn't in the VRT A-Z). Backups: `nieuw-json.bak-vrtepisode`,
`.bak-vrtcache`, `verderkijken-refresh.service.bak-resolve`.

## 6 December 2026 - Flemish broadcaster apps in "Continue watching"

Same idea as with YouTube (`vt-history`), but for the broadcasters' webapps:
`verderkijken-json` reads the **Chromium history** (title + URL, so no extra APIs
needed) and extracts the watched episodes from it.

- Only real watch pages count (`WATCH_PATTERNS`):
  - VTM GO  `vtmgo.be/vtmgo/afspelen/<uuid>`
  - VRT MAX `vrt.be/vrtmax/a-z/<programma>/<seizoen>/<aflevering>/`
  - Play    `play.tv/video/<programma>/<programma>-sX/<programma>-sX-aflevering-N`
  Start pages, search results, login URLs and live streams are dropped.
- One card per programme (only the most recently watched episode), and **at most
  2 programmes per app** (`VERDERKIJKEN_WEB_PER_APP`, default 2) - otherwise
  the row becomes one long channel list.
- Watch window: 72 hours (`VERDERKIJKEN_WEB_HOURS`), `VERDERKIJKEN_WEB=0` turns the
  whole source off.
- Poster: first the page's `og:image` (works with Play), otherwise TVmaze
  (`api.tvmaze.com/search/shows`, free, cache
  `~/.cache/verderkijken/tv-images.json`), otherwise the app favicon.
- `episode_label()` now also recognises the VTM format `S2 A14` and `-s2a14`.

Result in the row: "Gover zoekt Vrienden S01E02" and "Community S02E14" (VTM GO)
with real posters. `VERDERKIJKEN_LIMIT` is set to 16 so that Stremio (4),
YouTube (4
VacuumTube cards) and the broadcaster apps fit in the row together.
Backup: `verderkijken-json.bak-webhistory`.

### Addendum: episode labels

`episode_label()` now also knows the Play format (`...-s4/...-aflevering-5`) and
`episode_label(url, titel)` gets the URL first: the VRT title says
"FC De Kampioenen - 6 (14)" (episode 6 of season 14), while the URL
`...-s14a6` is unambiguous. Tested with the three broadcasters:

    Play     Over De Oceaan       S04E05  (og:image from Play itself)
    VRT MAX  FC De Kampioenen     S14E06  (TVmaze poster)
    VTM GO   Gover zoekt Vrienden S01E02  (TVmaze poster)
    VTM GO   Community            S02E14

Backup: `verderkijken-json.bak-labels`.

## 6 December 2026 - wrap-up: duplicate titles and KWallet

**Duplicate titles** - `verderkijken-json` merges cards with the same title from
different sources (normalisation: lowercase, accents and punctuation stripped,
article "de/het/the/a" removed). The card of the **most recently watched
source** stays; with equal time the source with progress wins (Stremio).
That way you don't get "Community" twice if you have it both in Stremio and on
VTM GO.

**KWallet** - Chromium now starts with `--password-store=basic`:
- in `webapp-open` via `PW_FLAG` (YouTube webapp and the ordinary webapp windows);
- in the three PWA desktop files (`chrome-*-Default.desktop`).

With that there is no KWallet dialogue over the webapp any more. Note: this is
only about the *saved passwords*; your existing logins (cookies) keep
working as usual. A Chromium that was already running uses the old setting until it
restarts.

Backups: `verderkijken-json.bak-dedupe`, `webapp-open.bak-pwstore`,
`chrome-*.desktop.bak-pwstore`.


## 6 December 2026 - radio: own channel picker with direct streams

**Button** - In the header there is now, between *Live TV* and *Favorites*, a
**Radio** indicator (`indicators/Radio.qml`, `radio-symbolic`). It opens
`live/RadioOverlay.qml`: 16 Flemish channels in a 4x4 grid, the same tile
style as the Live TV picker (arrows + Enter, Escape closes).

**Why not belgie.fm** - That was the first attempt (one button that
opens <https://www.belgie.fm/>), but that page is full of adverts; with an
ad blocker you don't notice. That's why we built our own picker anyway, but with
the *direct audio streams* instead of the broadcasters' websites.

**Streams** (all 16 tested, HTTP 200/206 `audio/mpeg`):

- VRT: `https://icecast.vrtcdn.be/<naam>-high.mp3`
  (radio1, ra2vlb = Radio 2 Vlaams-Brabant, klara, stubru, mnm, ketnetradio,
  radio1_classics, klaracontinuo, stubru_tijdloze).
  The list of all VRT streams is at
  <https://www.vrt.be/nl/ons-aanbod/streamingslinks-radio>.
  *VRT NWS has been left out*: `vrtnws-high.mp3` points to a fixed news snippet,
  not a live stream.
- DPG: `https://streams.radio.dpgmedia.cloud/redirect/<zender>/mp3`
  (qmusic_be, joe_fm, willy_be) and Nostalgie via
  `https://playerservices.streamtheworld.com/api/livestream-redirect/NOSTALGIEWHATAFEELING.mp3`.
- TOPradio `https://str.topradio.be/topradio.mp3`, Club FM
  `https://www.clubfmserver.be/radioclubfm.mp3`, VBRO
  `https://streams.radiohuis.com/vbro` (the old `stream.vbro.be:9100` is http only
  and doesn't work in an https context).

**Player** - `~/.local/share/verderkijken/radio-player.html`: local,
standalone player page (no external requests, so no adverts and no
login). Big channel name in its own colour, LIVE badge, play/pause, volume,
channel pills. Keys: `<-`/`->` channel, `^`/`v` volume, space play/pause,
`m` mute, `esc` closes the window (`window.close()`).

**Starting** - `~/.local/bin/radio-open <id>` does the real work: first
`pkill -f 'webapps/radi[o]'` (otherwise two streams play at once), then
Chromium with its *own* profile `~/.local/share/webapps/radio`,
`--autoplay-policy=no-user-gesture-required` (needed: autoplay without a click),
`--ozone-platform=wayland`, `--start-fullscreen --class=webapp-radio`.

The QML only calls `radio-open <id>`. Reason: the `executable` engine of
Plasma5Support splits the command as an argument list - `$HOME`, `;` and
pipes don't work there, and with our own script we keep all quoting outside
QML. (Without `--ozone-platform=wayland` Chromium starts via XWayland and complains
about a missing X server.)

Backups: `RadioOverlay.qml.bak-belgiefm`, `main.qml.bak-belgiefm`.

## 6 December 2026 - free streaming services ("Gratis streaming" / "Free streaming" section)

Nine free services that work in Belgium, added in the same style as the
existing Favorites (VRT MAX, VTM GO, Play, PBS, Red Bull TV, YouTube).

**Where** - New section `Gratis streaming` ("Free streaming") in
`launcher/LauncherHome.qml`, between *Favorites* and *Recent*. It is exactly the
same `DelegateListView` as the other rows: horizontally scrolling
tile row, `Kirigami.Heading` of 32 px, `IconDelegate` tiles, the same
arrow navigation (left/right within the row, up to Favorites, down to
Recent) and the same `launcherHomeColumn.currentSection` scroll animation. The
existing rows (Continue watching, New, Favorites, Recent, Applications, Games)
have not changed in content; only `favAppsView.navigationDown` and
`recentView.navigationUp` now point past the new row.

**Launch method** - New tile component
`launcher/delegates/StreamingDelegate.qml` (subclass of `IconDelegate`) calls
`Plasmoid.applicationListModel.runApplication(storageId)` just like `FavDelegate`,
with `showAppLaunchScreen()` and `maximizeApplication()` if the app is already
running. So there is no second launch path: the tiles use the same
KService/app list as the Favorites and the Applications section.

**Native vs. webapp**

| Service | Form | Entry |
|---|---|---|
| Plex | **native** | flatpak `tv.plex.PlexHTPC` (Plex HTPC, TV client with remote control) |
| ARTE | webapp | `WebApp-ARTE.desktop` -> `webapp-open https://www.arte.tv/en/` |
| RTBF Auvio | webapp | `WebApp-RTBFAuvio.desktop` -> `https://auvio.rtbf.be/` |
| Rakuten TV Free | webapp | `WebApp-RakutenTVFree.desktop` -> `https://www.rakuten.tv/be/gardens/free` |
| wedotv | webapp | `WebApp-wedotv.desktop` -> `https://www.wedotv.com/` |
| NASA+ | webapp | `WebApp-NASAPlus.desktop` -> `https://plus.nasa.gov/` |
| Internet Archive | webapp | `WebApp-InternetArchive.desktop` -> `https://archive.org/details/movies` |
| Filmzie | webapp | `WebApp-Filmzie.desktop` -> `https://filmzie.com/` |
| Rakuten Viki | webapp | `WebApp-RakutenViki.desktop` -> `https://www.viki.com/` |

Only for Plex does a real Linux TV app exist (Flathub, installed as a
user flatpak). For ARTE, Auvio, Rakuten TV, wedotv, NASA+, Archive.org, Filmzie
and Viki there is no native Linux client; they run via `webapp-open` (same
Chromium, same `Default` profile, `--app` + `--start-fullscreen` +
`--password-store=basic`). As a result the webapps also end up in *Applications* and
*Recent* and share login/history with the ordinary browser.

**Icons** - `~/.local/share/icons/hicolor/{512x512,128x128}/apps/webapp-*.png`,
made from the official logos (Wikimedia/official press kit) on a
brand-coloured rounded tile; filmzie/archive.org in their own black-and-white
house style. Plex uses the icon from the flatpak (`tv.plex.PlexHTPC`).

**Live badge** - Services with live channels (Plex, RTBF Auvio, Rakuten TV Free,
wedotv, NASA+) have a red `LIVE` badge at the top right of the tile; ARTE, Archive.org,
Filmzie and Viki are purely on-demand and don't have one.

**Live TV picker** - In `live/LiveOverlay.qml` there are five extra channels after
PBS: Plex (`watch.plex.tv/live-tv`), RTBF Auvio (`auvio.rtbf.be/direct`), Rakuten TV
Free (`rakuten.tv/be/live`), wedotv (`wedotv.com`) and NASA+ (`nasa.gov/live`).
Backup from before the change: `LiveOverlay.qml.bak-streaming`.

**Backups** - `LauncherHome.qml.bak-streaming`, `LiveOverlay.qml.bak-streaming`.
New file: `launcher/delegates/StreamingDelegate.qml` (no original).

**Still to check on the TV** - Visibility of the new section after
`systemctl --user restart plasma-plasmashell.service`, and whether the LIVE badge
doesn't fall over the title. The Plex HTPC start still needs to be tested once with
the remote control (first start asks for login/plex.tv/link).
### Addendum after testing on the TV

- Section appears correctly between *Favorites* and *Recent*; all 9 tiles
  render with logo, title and (where applicable) red LIVE badge.
- `Plasmoid.applicationListModel.runApplication()` works for the new
  storageIds: tile *Internet Archive* -> Enter opened Chromium fullscreen on
  `archive.org/details/movies` (same window/profile as the other webapps).
- Plasmashell **reloads QML automatically** as soon as a file in the plasmoid
  changes (the errors of the first version appeared in the journal without a
  restart). So a restart is only needed to be sure.
- The first version gave `LauncherHome.qml:191: Unable to assign [undefined] to
  QString` when creating the delegates; fixed with
  `text: model.name || ""` (likewise for `iconName`/`appId`, and
  `live: model.live === true`). No more messages in the journal.
- For the linting, `qt6-qtdeclarative-devel` was installed (provides
  `qmllint-qt6`; it wasn't on the machine). That took qt6 from 6.11.2-2 to
  -3; plasmashell runs on it without problems.


## 6 December 2026 - visualisations in the radio player (WMP style)

Four presets in the spirit of Windows Media Player, in `radio-player.html`:

| key | preset | what you see |
|---|---|---|
| 1 | **Alchemy** | swirling ink blobs, mirrored, ring that breathes on the bass |
| 2 | **Battery** | segments that climb like battery cells (green -> yellow -> red) |
| 3 | **Bars and Waves** | spectrum bars with a waveform line running through them |
| 4 | **Plenoptic** | expanding ripples + radial rays from the disc |

`v` (or clicking the mode name at the top right) switches preset. The digits
work on `e.code`, not on `e.key`: on a Belgian azerty keyboard the number
row gives `&`, `é`, `"`, `'` instead of 1-4.

**Real audio analysis** - All 16 streams send `Access-Control-Allow-Origin`
(`*` or `null`). Because of that the page can set `audio.crossOrigin = "anonymous"`
and use the real frequencies and waveform via `createMediaElementSource` +
`AnalyserNode` - no fake animation.

Two safety nets:
- Without CORS the page uses synthesised data (looks the same,
  only doesn't react to the music).
- Once an audio graph has been made you can't undo it; if you pick a
  channel without CORS while the graph already exists, the page reloads with
  `#<zender>&plain` and plays the stream without analysis. That way there is always
  sound.

**Frugal** - canvas at 62% resolution (gets scaled up, immediately looks a bit
softer), 30 fps, and drawing nothing when the window is hidden. Measured on the test
machine: ~73% of one core for the whole radio player.

**Readability** - The channel name, subtitle and LIVE badge get a dark
radial scrim plus text shadow, so they stay readable above the effects. The
disc is half transparent (52%) so the visualisation comes through it.


## 6 December 2026 - radio in the side menu, channel logos and two extra visualisations

### 1. Radio in the left side menu (home overlay)

Until now Radio was only in the top indicator row. Now it is also in
the overlay's side menu (Meta+O / Meta+D), directly under **Live TV**:

- `homeoverlay/MainColumn.qml` - new `radioRequested()` signal and a
  `Bigscreen.ButtonDelegate` with `radio-symbolic` between *Live TV* and *Tasks*.
  The focus chain has been adjusted too: `Search -> Live tv -> Radio -> Tasks/Controller`,
  so reachable with just arrows + Enter.
- `homeoverlay/HomeOverlayWindow.qml` - `signal radioRequested()` plus
  passing it on from `MainColumn` (and afterwards `hideOverlay()`).
- `main.qml` - `onRadioRequested: radioOverlay.showOverlay()`.

Backups: `MainColumn.qml.bak-radio`, `HomeOverlayWindow.qml.bak-radio`,
`main.qml.bak-sidebarradio`.

### 2. Channel logos in the radio player

The official logos turned out not to be reliably fetchable (VRT MAX serves only
an SPA shell, willy.be is a parked domain, Wikimedia has only half of them
and in different vintages). That's why there is our own, consistent set in
`~/.local/share/verderkijken/radio-logos/<id>.svg`: a round badge in the
house colour with a typographic wordmark (Qmusic = big Q, StuBru =
lowercase, Willy = black with wide letter spacing, Radio 1 = "RADIO 1", ...).

- The logo is shown large in a circle in the middle (replaced the initials).
- Every small channel in the tight pill menu now has a mini logo (19 px).
- The pills have been made slightly more compact so that all 16 channels fit in
  two rows (the menu stays a list, not tiles).

### 3. Two extra visualisations

The presets are now 1-6 (previously 1-4), `v` keeps cycling through them:

| key | preset |
|---|---|
| 1 | Alchemy |
| 2 | Battery |
| 3 | Bars and Waves |
| 4 | Plenoptic |
| 5 | **Geblurde achtergrond** ("Blurred background") - the logo large and blurred
       (blur 64 px) behind the centred circle, with a slow drift and a colour cast in
       the channel tint (needed for almost-black channels like StuBru and Willy) |
| 6 | **Uit** ("Off") - calm, static display (only the colour glow) |

The choice is remembered in `localStorage` (`radio.viz`) and has been tested across a
restart of the window. Works because the player always runs with the same
Chromium profile (`webapps/radio`).

In modes 5 and 6 the canvas draws nothing: the render loop skips the drawing,
so that is also the most frugal mode.

## 6 December 2026 - memory: one TV app at a time

**Problem** - All the webapps (VRT MAX, VTM GO, Play, PBS, Red Bull, WTV, YouTube
and the nine new streaming services) run in the same Chromium profile.
Every window is its own renderer that keeps working and holding on to memory,
even when you no longer see it: five apps open = five renderers + GPU + utility
processes. On top of that, Plex HTPC (~180 MB) stayed around too.

**Solution** - Three new helpers in `~/.local/bin`:

| Script | Role |
|---|---|
| `tvapp-lib.sh` | classification of windows (webapp recognition) |
| `tvapp-close-others` | closes all TV windows except the radio window and ordinary browser windows |
| `tvapp-focus` | brings an already open app to the front instead of opening a second window |

Classification on the KWin class: `chrome-*-Default` (webapp/PWA), `webapp-*` /
`WebApp-*` (explicit `--class` of Play/Red Bull/WTV), `Plex HTPC`. An ordinary
browser window has an empty class and therefore always stays; the
radio window (`*radio-player.html*`) is never closed.

**Where it is hooked in**

- `webapp-open` (YouTube + the nine new services + everything from "New"/"Continue
  watching"): first `tvapp-focus`, then `tvapp-close-others`. Deep links (query/
  hash or a path > 1 segment, so an episode) are never "focused" but
  really opened.
- The existing launchers (VRT MAX, VTM GO, PBS, Play GO, Red Bull TV, WTV):
  `Exec=sh -c "tvapp-close-others; exec <origineel>"` (backups `.bak-tvapp`).
- `plex-htpc` (new) + `~/.local/share/applications/tv.plex.PlexHTPC.desktop`
  that *overrides* the flatpak desktop file (same storageId, so the tile
  in "Free streaming" keeps working): closes the rest, brings a running
  instance to the front, and sets `DISPLAY`/`XAUTHORITY` because the flatpak only
  has the x11 socket (without DISPLAY: `Aborted (core dumped)`).
- `radio-open`: `tvapp-close-others` after the `pkill`, so that an open video app
  closes when you start radio (the radio window itself is skipped).

**Chromium flags** (in `webapp-open`): `--renderer-process-limit=3
--process-per-site` on top of the existing `--password-store=basic`. That keeps
the number of renderers per app small.

**Measured (PSS, not RSS)**

| Situation | Memory |
|---|---|
| Plex HTPC open | ~180 MB (1 process) |
| one webapp open (ARTE) | ~415 MB (13 processes) |
| radio player, freshly started | ~203 MB (1 process) |
| radio player after many restarts (old) | ~618 MB (12 processes) |

**Tested** - ARTE open -> start Plex: ARTE closes, Plex opens. Plex open ->
start ARTE: Plex closes. Red Bull TV open -> start NASA+: Red Bull closes.
Pressing a tile twice: 83 ms, no new process (only bringing it to the front).
Starting radio with ARTE open: ARTE closes, radio plays. The radio window stays in
all cases. The PWAs (VRT MAX) fall under the same rule.

**Backups** - `webapp-open.bak-tvapp`, `radio-open.bak-tvapp`,
`*.desktop.bak-tvapp` (six of them), `LiveOverlay.qml.bak-streaming`.

**Not included** - Stremio and Kodi are native players with their own
class; they keep running when you open a webapp. If you want that too, it's
the same two lines in `tvapp-lib.sh` + a wrapper per app.


## 6 December 2026 - no pause button any more, but title and artist

### Pausing is no longer possible

The play/pause button is gone (the disc is no longer clickable either and space does
nothing any more), because a radio stream should just keep playing. What is still
there: previous/next channel, volume and the counter.

Why it sometimes went into pause by itself: a media key or a stray
space/disc click. Three safety nets:

- `keepPlaying()` - a `pause` event we didn't cause ourselves is automatically
  resumed after 400 ms (the `switching` flag prevents this from working against us
  when changing channel).
- `navigator.mediaSession` handlers for `pause`/`stop` are no-ops, `play`
  resumes - so the remote control can't silence the radio.
- The "Gepauzeerd" ("Paused") status no longer exists in the UI.

### Title and artist

The browser isn't allowed to send an `Icy-MetaData` header itself (CORS preflight
fails with most stream hosts), so a small helper reads it on the box:

- `~/.local/bin/nowplaying.py` - reads `nowplaying.state` (which channel is playing),
  pulls the `StreamTitle` out of the ICY stream and writes
  `~/.local/share/verderkijken/nowplaying.js` with
  `window.__RADIO_NP = {id, text, ts}`. Runs as
  `radio-nowplaying.service` (systemd --user; read loop every 2 s, read round
  up to 26 s).
- `~/.local/bin/radio-open` writes the chosen channel into
  `nowplaying.state`.
- `radio-player.html` polls `nowplaying.js` every 5 s with a `<script>` tag
  (that works on a `file://` page, unlike `fetch`) and shows
  "Artist - Title" in a dark pill under the subtitle's channel.
  Artist is bold, title lighter.

Limitation (fixed on 6 December, see the last section): at the time it looked as if
the VRT streams only put the channel name in `StreamTitle`. They do that, but
alternately with the real title; with a longer read round it does come out.

Backups: `radio-open.bak-nowplaying`.

## 6 December 2026 - VRT titles found after all + title to the right of the volume slider

**VRT now-playing does work now.** The VRT streams (icecast -> quantumcast,
`icy-metaint` 8192) send in `StreamTitle` alternately the channel name, sometimes a
slogan and then the real title. The old reader stopped at the first block and therefore
only saw "VRT Radio 1". New:

- `~/.local/bin/nowplaying.py` now reads on for up to 26 s, ignores noise blocks
  (channel name, "VRT ...", slogan like "Alles begint bij luisteren" or
  "MAKE LIFE SING", "De Tijdloze") and keeps the last usable title.
- The last title found stays for 5 minutes (`KEEP_SECONDS`), because the
  metadata blocks only come every few seconds; the loop runs every 2 s.
- Tested and confirmed: Radio 1 (INXS - Beautiful girl, "Radio 1 - Alles begint
  bij luisteren" is ignored), Radio 2 (AXELLE RED feat. RENAUD), Klara
  (composer performer), Studio Brussel (PEARL JAM - Even flow), MNM
  (CLOUSEau - VANBINNEN), Ketnet Hits (USED & JUDITH - I FOUND YOU),
  Radio 1 Classics (ABBA - The day before you came), Klara Continuo, De Tijdloze
  (NICK CAVE & THE BAD SEEDS - The weeping song).
- What the VRT gives as "title" is sometimes a composer/performer without a
  song name (Klara) - we just show it, it's the only info in the stream.

**Title also to the right of the volume slider.** In `radio-player.html` the
now-playing text is now in two places:

- the existing dark pill under the subtitle;
- new `#npinline` in the footer, directly to the right of `#volpct` (before the
  "n / 16" counter), same styling: artist bold, title lighter, ellipsis for long
  titles, and `:empty { display: none }` so nothing shows when a channel
  gives no title.

Both places are filled by one function `fillNowPlaying(box, raw)` that splits the
`window.__RADIO_NP` data from `nowplaying.js` on " - ".

Changed files:

| File | Change |
|---|---|
| `~/.local/bin/nowplaying.py` | longer read round, noise filter, 5 min cache |
| `~/.local/share/verderkijken/radio-player.html` | `#npinline` + `fillNowPlaying()` |

Checked with screenshots: Qmusic shows "ADELE — Skyfall" and Studio Brussel
"PEARL JAM — Even flow", both under the channel and to the right of the volume slider.

Afterwards cleaned up on request: the subtitle ("VRT · alternatief" / "VRT ·
alternative") and the now-playing pill under the channel have disappeared from the
centre. Only the big channel name with the LIVE badge is left there; title/artist
is now only to the right of the volume slider (`#npinline`). The CSS of the old pill
was removed too, and so were the markup lines `#sub` and `#nowplaying`.

## Radio - cheat sheet for the next session

**Status:** works and has been tested on 6 December 2026 (05:50). Player, channel
picker, visualisations and title/artist are all in use.

### Files

| File | Role |
|---|---|
| `~/.local/share/verderkijken/radio-player.html` | the whole player: 16 channels, Web Audio analysis, 6 visualisations, logos, now-playing polling |
| `~/.local/bin/radio-open <id>` | starts the player in kiosk Chromium with its own profile `~/.local/share/webapps/radio`; writes the channel into `nowplaying.state` |
| `~/.local/bin/nowplaying.py` | reads the ICY metadata and writes `nowplaying.js` (`window.__RADIO_NP = {id, text, ts}`) |
| `~/.config/systemd/user/radio-nowplaying.service` | keeps `nowplaying.py --loop` running (enabled + active) |
| `~/.local/share/verderkijken/nowplaying.state` | which channel is playing (written by `radio-open`) |
| `~/.local/share/verderkijken/nowplaying.js` | the title/artist the player polls |
| `~/.local/share/verderkijken/radio-logos/<id>.svg` | 16 self-made round channel logos |
| `contents/ui/live/RadioOverlay.qml` | channel picker in the PWA (4 columns, arrows + Enter) |
| `contents/ui/indicators/Radio.qml` | Radio icon in the header |
| `contents/ui/homeoverlay/MainColumn.qml` | Radio button in the side menu, directly under *Live TV* |
| `contents/ui/main.qml`, `HomeScreen.qml`, `HomeHeader.qml`, `homeoverlay/HomeOverlayWindow.qml` | passing on the `radioRequested()` signals |

### Restarting

```bash
systemctl --user restart radio-nowplaying.service   # metadata-hulpje
~/.local/bin/radio-open stubru                      # speler (of een andere id)
systemctl --user restart plasma-plasmashell         # QML: zijmenu/overlay herladen
```

Channel ids (16): `radio1 radio2 klara stubru mnm ketnet radio1classics
klaracontinuo tijdloze qmusic joe nostalgie willy topradio clubfm vbro`.

### How title/artist works

1. The browser isn't allowed to send an `Icy-MetaData` header (CORS preflight
   fails), so `nowplaying.py` reads the stream itself.
2. The VRT streams (icecast -> quantumcast, `icy-metaint` 8192) send in
   `StreamTitle` alternately the channel name, sometimes a slogan and then the real
   title. Hence: read round up to 26 s, noise filter (`NAMES`/`SLOGANS` in the
   script) and the last title found stays for 5 minutes (`KEEP_SECONDS`).
3. The result goes as a JS file to `nowplaying.js`; the page polls that
   every 5 s with a `<script>` tag (a `file://` page isn't allowed to use `fetch`).
4. Display: only to the right of the volume slider now (`#npinline`, artist bold,
   title lighter, ellipsis). The centre of the screen shows only the big
   channel name + LIVE badge; subtitle and now-playing pill have been removed.

### Keys

`←` `→` channel - `↑` `↓` volume - `v` next visualisation - `1`-`6` preset -
`m` mute - `esc` (also Backspace / XF86Back) closes. The digits work on
`e.code` (`Digit1`...), because on azerty the number row gives `& é " '`.
Visualisations: Alchemy, Battery, Bars and Waves, Plenoptic, Blurred
background, Off - the choice is remembered in `localStorage` (`radio.viz`).

### Checking that everything is running

```bash
cat ~/.local/share/verderkijken/nowplaying.state
cat ~/.local/share/verderkijken/nowplaying.js
systemctl --user status radio-nowplaying.service
journalctl --user -u radio-nowplaying.service -n 20
pgrep -af 'webapps/radi[o]'
DISPLAY=:0 XAUTHORITY=/run/user/1000/xauth_DkPQZH spectacle -b -n -o /tmp/s.png
```

(the xauth path can differ per session: `ls /run/user/1000/xauth_*`.)

### Known quirks

- Pausing deliberately doesn't exist: no pause button, space does nothing, an
  unexpected pause is resumed after 400 ms and `mediaSession` pause/stop are
  no-ops.
- Klara/Klara Continuo sometimes send only composer/performer instead of
  a song title.
- Radio 1 and De Tijdloze sometimes need a few read rounds before there is a
  title (max ~30 s, after that it stays visible for 5 minutes).
- VRT MAX has no usable public now-playing API; everything comes from
  ICY metadata of the streams themselves.
- CPU: canvas at 62% resolution, 30 fps, drawing nothing while the window is hidden
  (~73% of a core for the whole player).

### Fix: no focus in the radio overlay when you open it from the side menu

Symptom: choosing Radio in the left side menu did open the channel picker, but the
arrows did nothing - the focus stayed on the background (the same applied to
Live TV).

Cause: the side menu (`homeoverlay/HomeOverlayWindow.qml`) is a **separate
LayerShell window**. As soon as it closes the compositor gives the focus back to the
main window and Qt puts the active focus back on the item that had focus before
- so on the background. A single `forceActiveFocus()` on opening is therefore a
race; often the background won.

Solution in `live/RadioOverlay.qml` and `live/LiveOverlay.qml`:

- `grabGridFocus()` asks the grid for focus and activates the window if it
  isn't active yet (`Window.requestActivate()`).
- `gridFocusTimer` repeats that every 110 ms, up to 30 times (~3,3 s) after opening.
- A `Connections` on `root.Window.window` intervenes again on
  `onActiveChanged` and `onActiveFocusItemChanged`, as long as the overlay is open.

Tested with key injection: `esc` on the homescreen opens the side menu, `down` x3 +
`enter` opens the radio overlay, and `right`/`down` visibly move the selection
(Klara, Radio 1 Classics, De Tijdloze), `enter` starts the channel.

Handy to know: you open the side menu with the **Back/Esc key** on the
homescreen (line in `main.qml`: `Bigscreen.BackHandler.onActivated`), and on the
homescreen `esc` is therefore not "nothing": first it closes the overlay, then it
opens the side menu. Backups from before this fix: `live/RadioOverlay.qml.bak-belgiefm`
and `live/LiveOverlay.qml.bak-radio`.

## 6 December 2026 - free streaming services in "Continue watching" and "New"

The nine tiles from the *Free streaming* section didn't take part in the two
rows yet. Now they do: "Continue watching" reads the Chromium history, "New" fetches
each service's own "new" list.

### 1. Continue watching (`~/.local/bin/verderkijken-json`)

Eight hosts added to `WEB_SOURCES` + `WATCH_PATTERNS` (source name in
brackets):

| Host | What counts as "watched" (source) |
|---|---|
| `arte.tv` | `/xx/videos/123456-001-A/<slug>/` — series (`RC-…`) not (ARTE) |
| `auvio.rtbf.be` | `/media/<slug>-<id>` and `/emission/<slug>-<id>` (RTBF Auvio) |
| `rakuten.tv` | `/be/player/<movies|tv_shows>/stream/<slug>` + `/be/movies/<slug>` (Rakuten TV) |
| `wedotv.com` | `/nl-be/<slug>` except category/info pages (wedotv) |
| `plus.nasa.gov` | `/video/<slug>` (NASA+) |
| `archive.org` | `/details/<identifier>` except the collection pages (Internet Archive) |
| `filmzie.com` | `/content/<slug>` (Filmzie) |
| `viki.com` | `/videos/<id>v` (episode) and `/tv/<id>c-<slug>` (programme) (Rakuten Viki) |

- `NOT_WATCHABLE` + `watchable()` filter out the pages that look like a watch URL
  but aren't: `wedotv.com/nl-be/new-movies`, `archive.org/details/movies`,
  `rakuten.tv/be/gardens/free`, and so on. Without that filter "new-movies" came
  into the row as a film.
- `program_of(title, path, host)` now has a cleanup rule per site, because every
  service writes the title differently:
  `"The Cash Collector - Films - Gratis kijken - Rakuten TV"` -> *The Cash Collector*,
  `"Kijk Versier de Halls online gratis | wedotv"` -> *Versier de Halls*,
  `"Edge of tomorrow : … - Auvio"` -> *Edge of tomorrow*,
  `"Naked Above Berlin (1/6) - … | ARTE in English"` -> *Naked Above Berlin*,
  `"Filmzie - Wedding Swingers (2018)"` -> *Wedding Swingers*.
- `episode_label()` knows two forms more: ARTE's `(1/6)` -> `1/6` and Viki's
  `… - Episode 3` -> `E03`.
- `type` is `movie` for Rakuten/ Filmzie/ Archive/ NASA+/ wedotv, `episode`
  for the rest (`kind_of()`).
- The existing rules still apply: max. 2 cards per app
  (`VERDERKIJKEN_WEB_PER_APP`), 72 hour window (`VERDERKIJKEN_WEB_HOURS`),
  16 cards in total (`VERDERKIJKEN_LIMIT`), and sorting on `lastWatched` —
  so the newest viewing experience comes first.

Measured on the box: first run 5,2 s (posters are fetched), then 0,2 s
(og:image and TVmaze posters are in `~/.cache/verderkijken/`).

### 2. New (`~/.local/bin/nieuw-json`)

New source `stream_items()`, with at most 2 cards per service and 12 in total,
distributed round-robin so that one service doesn't fill the row. The cards
come right after the Stremio follow-up cards, so before the TVmaze broadcasters.

| Service | Source | Poster |
|---|---|---|
| ARTE | HTML of `arte.tv/en/` (tile links + `alt`) | `api-cdn.arte.tv` |
| RTBF Auvio | public BFF: `bff-service.rtbf.be/auvio/v1.24/widgets/18601?_embed=content` (sort on `publishedFrom`) | `static-content.rtbf.be` |
| NASA+ | WordPress REST: `plus.nasa.gov/wp-json/wp/v2/video?_embed=1` | featured media |
| Internet Archive | `advancedsearch.php` with `collection:(feature_films OR film_noir OR classic_tv OR silent_films)`, sort `publicdate desc` | `archive.org/services/img/<id>` |
| wedotv | HTML of `/nl-be/new-movies` | `cdn-images.watch4.com` |
| Rakuten TV | headless DOM of `/be/gardens/free`; link is converted to `/be/player/<soort>/stream/<slug>` | `images-*.rakuten.tv` |
| Rakuten Viki | headless DOM of `/viki.com/tv` | `1.vikiplatform.com` |
| Filmzie | headless DOM of `filmzie.com/home` | `img.filmzie.com` |

**Why headless, and why not in the widget** — Rakuten TV, Viki and Filmzie
are SPAs; server-side HTML contains no titles. `headless_dom()` renders them with
Chromium (`--headless=new --ozone-platform=headless --virtual-time-budget=25000`)
and keeps the DOM for 12 hours in `~/.cache/verderkijken/headless/<sha1>.html`.
Only renders if `NIEUW_HEADLESS=1`; without that flag only an
existing snapshot is read. So the widget never starts a browser, the
background refresh (`verderkijken-refresh.service`, now with
`Environment=NIEUW_HEADLESS=1`) does.

Caches and windows:

| What | Where | Valid |
|---|---|---|
| fast sources (5 services) | `~/.cache/verderkijken/streaming-new.json` | 6 hours (`NIEUW_STREAM_TTL`) |
| DOM snapshots (3 SPAs) | `~/.cache/verderkijken/headless/` | 12 hours (`NIEUW_HEADLESS_TTL`) |
| the whole "New" list | `~/.cache/verderkijken/nieuw.json` | 30 min (`NIEUW_CACHE_MIN`) |

Measured: widget refresh 0,1-0,2 s (everything from cache), background refresh
with render 34 s, then 12 s without render. `NIEUW_STREAM=0` turns the whole source
off, `NIEUW_STREAM_PER_SOURCE` / `NIEUW_STREAM_MAX` control the number of cards.

### 3. Backups

`verderkijken-json.bak-streaming`, `nieuw-json.bak-streaming`,
`verderkijken-refresh.service.bak-streaming`.

### 4. Widevine (Rakuten TV)

On the box Widevine *is* installed for the profile all the webapps
use: `chromium-widevine-helper` (Fedora package) + CDM
`~/.config/chromium/WidevineCdm/4.10.3112.0/` with
`libwidevinecdm.so` (21 MB), state `{"enabled": true, "installed": true}`.
So not "no Widevine", but a CDM from October 2023.

What I couldn't test: whether Rakuten plays with it. In headless Chromium
`requestMediaKeySystemAccess('com.widevine.alpha')` always gives
"Unsupported keySystem" (headless deliberately doesn't load the CDM), so that says
nothing. Which of the two Rakuten tiles caused the problem also can't be got from
the logs; "Rakuten TV Free" and "Rakuten Viki" are two separate webapps.

To try: refresh the CDM with `chromium-widevine --update` (or
restart `~/.local/bin/webapp-open` once — a Chromium that was already running
uses the old CDM until it restarts). If it still doesn't work then, the next
suspect is that this Chromium build lacks the codecs Rakuten demands alongside
Widevine.

## 6 December 2026 - Widevine definitively tested + Flemish channels get priority

### 1. Widevine: works — Rakuten TV refuses itself

**Setup** - `~/.local/bin/webapp-open` starts the webapps with the profile
`~/.config/chromium` and CDM `4.10.3112.0` (that is the newest:
`chromium-widevine --update` says `"latest": true`). To prove that EME
works, a test page was loaded in a **real window** (headless Chromium deliberately
doesn't load the CDM, there you always get "Unsupported keySystem" — so such a test
says nothing). The page runs on `http://127.0.0.1:8766` because EME is refused on a
`file://` origin ("EME use is not allowed on unique origins"), and reports every
result via a beacon to a local log.

**Result in the real profile:**

| Config | Result |
|---|---|
| `avc1.640028` (High) + `SW_SECURE_DECODE` | OK |
| `avc1.640028` (High) + `SW_SECURE_CRYPTO` | OK |
| `avc1.42E01E` (Baseline) + `SW_SECURE_DECODE` | OK |
| `persistentState: required` | OK |
| `distinctiveIdentifier: required` | **FAIL** (hardware ID; no desktop Chromium has that) |
| `HW_SECURE_ALL` | FAIL (no hardware DRM) |
| H.264 / AAC / VP9 in `MediaSource` | all three `true` |

So: CDM loaded, creating keys works, codecs are there. The popup
"Deze site vereist Google Widevine plugin … Herstart browser" ("This site requires
the Google Widevine plugin … Restart browser") does **not** come from
Rakuten but from the Fedora extension `Chromium Widevine`
(`/usr/share/chromium-widevine/extension/`) — it hooks into
`requestMediaKeySystemAccess` and pops up as soon as a page asks for a config that
this build rejects (Rakuten asks for `distinctiveIdentifier: required` among other
things).

**What Rakuten itself does** (tested with the real webapp + `spectacle` screenshots):

1. With the normal user agent: "Afspelen op GNU/Linux — je kunt geen films
   afspelen op GNU/Linux" ("Playback on GNU/Linux — you can't play films on
   GNU/Linux"). That is a UA block, not a DRM problem.
2. With `--user-agent` of Windows + `--disable-features=UserAgentClientHint`:
   the block disappears, but the player gives "Fout" ("Error") and in the journal it
   says `SHAKA_ERROR: LICENSE_REQUEST_FAILED` — the **licence request is refused by
   Rakuten's DRM server**, after a successful EME handshake. That is
   server-side (VMP signing of this Chromium build / their device policy)
   and cannot be solved locally. The UA trick is therefore **not** built in.

Rakuten Viki, Filmzie and the rest don't suffer from this.

### 2. Flemish channels get priority in both rows

The new streaming services pushed VRT MAX/VTM GO/Play off the first screen
(you only saw STROBE EDGE, Wedding Swingers, …). Now the Flemish
channels get priority:

- **Continue watching** (`verderkijken-json`): after merging, the cards are
  cut into two groups — first the sources from `VERDERKIJKEN_PRIORITY`
  (default `VRT MAX,VTM GO,Play,WTV`), then the rest. Within each group the order
  stays on `lastWatched`, and the existing rules (2 per app,
  `VERDERKIJKEN_LIMIT`) apply unchanged.
- **New** (`nieuw-json`): `NIEUW_PRIORITY` (default `VRT MAX,VTM GO,Play`) with
  `NIEUW_PRIORITY_MAX` (default 6) — the first 6 Flemish TVmaze cards come
  before the streaming services, the rest of TVmaze after them. Stremio
  follow-up cards stay at the front.

Both lists can be emptied (`VERDERKIJKEN_PRIORITY=`,
`NIEUW_PRIORITY=`) to get the old behaviour back.

Checked on the TV (screenshot): the row now begins with *FC De Kampioenen*
(VRT MAX), *Over De Oceaan* (Play), *Gover zoekt Vrienden* and *Community*
(VTM GO) — only after that Rakuten/Viki/Filmzie/NASA+/wedotv/Auvio/ARTE.

Small remaining points: Rakuten cards in "Continue watching" show the R favicon
(the player address has no `og:image`, and TVmaze doesn't know the title); ARTE,
Viki, Auvio, Filmzie, NASA+ and wedotv do have a real poster.

### Backups

`verderkijken-json.bak-priority`, `nieuw-json.bak-priority`.

## 6 December 2026 - Rakuten TV out, LIVE badges gone, section "Lokale streaming" ("Local streaming")

### 1. Rakuten TV Free removed

Rakuten TV can't play on this machine (see the Widevine section above:
the licence server refuses), so the tile is gone:

- `~/.local/share/applications/WebApp-RakutenTVFree.desktop` ->
  `…desktop.disabled` (stays in place so it can be restored, is no longer
  shown).
- Out of the `streamingModel` in `launcher/LauncherHome.qml`.
- Out of the Live TV picker (`live/LiveOverlay.qml`): the channel "Rakuten TV —
  Free live" has been scrapped. The Live button itself (sidebar + top bar) is unchanged.
- Out of the data: `rakuten.tv` is gone from `WEB_SOURCES`/`WATCH_PATTERNS`/
  `MOVIE_HOSTS` of `verderkijken-json`, and `rakuten_new()` + the
  `STREAM_PAGES` entry have disappeared from `nieuw-json`. The old card in
  `nieuw-seen.json` has been cleaned up (otherwise it would have stayed in the row for 36 hours).

Rakuten **Viki** just stays — that is a different app and does work.

### 2. LIVE badges gone

`launcher/delegates/StreamingDelegate.qml` had a small red "LIVE" label in the
top right corner of the tile. It has been removed, together with the `live` property
and the `live:` fields in the model. The tiles are now the same as in
Favorites; which services have live channels is in the Live TV picker.

### 3. New "Local streaming" section

Between *Favorites* and *Free streaming*, in the same style and with the same
`StreamingDelegate`/launch path as the other rows:

| App | storageId | Icon |
|---|---|---|
| VRT MAX | `chrome-jdffbihfapdigojeipgcfjkghofemlno-Default.desktop` | `webapp-vrt-max` |
| VTM GO | `chrome-jjnfciploiicolbgipgmhecahbaihdec-Default.desktop` | `webapp-vtm-go` |
| Play | `WebApp-PlayGO6443.desktop` | `webapp-play-go` |
| WTV | `WebApp-WTV2056.desktop` | `webapp-wtv` |
| RTBF Auvio | `WebApp-RTBFAuvio.desktop` | `webapp-rtbf-auvio` |

- Auvio has moved from *Free streaming* to *Local streaming* (Belgian
  broadcaster); *Free streaming* keeps Plex, ARTE, wedotv, NASA+, Internet Archive,
  Filmzie and Rakuten Viki.
- Icons: VRT MAX and VTM GO come from the PWA manifest of Chromium
  (`Web Applications/Manifest Resources/<id>/Icons/`), Play and WTV from
  `~/.local/share/ice/icons/`. Everything has been put as `webapp-*.png` in 512/256/128 in
  `~/.local/share/icons/hicolor/` (magick), so that the tile can use `icon.name`
  instead of an absolute path.
- Focus chain: `Favorieten -> Lokale streaming -> Gratis streaming -> Recent`
  (`navigationUp`/`navigationDown` and the `currentViewUpwards` cascade have been
  adjusted too).

Checked on the TV with screenshots: the "Local streaming" row shows the five
logos, "Free streaming" begins with Plex and no longer has Rakuten TV or a
LIVE badge, and the rows above (Continue watching / New) still
begin with the Flemish channels.

### Backups

`LauncherHome.qml.bak-lokaal`, `StreamingDelegate.qml.bak-lokaal`,
`LiveOverlay.qml.bak-norakuten`, `verderkijken-json.bak-norakuten`,
`nieuw-json.bak-norakuten`.

## 6 December 2026 — Nick Jr. + Cartoon Network (kids livestreams)

### 1. Why no "real" app

The kids channels are unusable here for the same reason as Rakuten: not a
single route to a working stream in Belgium.

| Route | Result of the test on the box |
|---|---|
| `nickelodeon.be` / `.nl` | redirects to `nick.com/global` (US-only) |
| `nick.com` | loads, but the videos are geo-blocked |
| `cartoonnetwork.be` | no answer (000) |
| `cartoonnetwork.nl` / `.com` | forwards to `hbomax.com/nl/nl/channel/cartoon-network` |
| `hbomax.com/be` | 404 — HBO Max is not available here |
| `boing.be` | no answer (000) |
| `pluto.tv` (Nick/CN channels) | "not available in your region" |
| `vtm.be/vtmgo/kids` | works, but is an SPA without titles in the HTML (and VTM GO is already in Local streaming) |

What **does** work: the YouTube livestreams of the channels themselves. Checked by
hand from the TV's IP (`isLive=true`, `playabilityStatus=OK`,
both with the TV user agent and with a desktop UA):

- `https://www.youtube.com/@NickJr/live` — *🔴 LIVE: Happy Holidays From PAW Patrol!*
- `https://www.youtube.com/@CartoonNetworkUK/live` — *🔴 LIVE: FULL EPISODES MARATHON*
  (Teen Titans Go!, Gumball, Regular Show)

`@cartoonnetwork` (the worldwide handle) has **no** livestream; `@cartoonnetworkmena`
works but is in Arabic. `@nickelodeon/live` doesn't return a livestream.

### 2. What has been built

**Two tiles in *Free streaming*** (`launcher/LauncherHome.qml`), with real
channel logos from the channel avatar (magick → `webapp-nick-jr.png`,
`webapp-cartoon-network.png` in 512/256/128):

```qml
ListElement { name: "Nick Jr.";         iconName: "webapp-nick-jr";         appId: "WebApp-NickJr.desktop" }
ListElement { name: "Cartoon Network";  iconName: "webapp-cartoon-network"; appId: "WebApp-CartoonNetwork.desktop" }
```

New desktop files `~/.local/share/applications/WebApp-NickJr.desktop` and
`WebApp-CartoonNetwork.desktop`, both `Exec=webapp-open https://www.youtube.com/@<kanaal>/live`.

**Two channels in the Live TV picker** (`live/LiveOverlay.qml`), under NASA+:

```qml
{ name: "Nick Jr.",         sub: "Live", color: "#f9a01b", url: "https://www.youtube.com/@NickJr/live" },
{ name: "Cartoon Network",  sub: "Live", color: "#1c1c1c", url: "https://www.youtube.com/@CartoonNetworkUK/live" }
```

That makes 19 channels; the grid (5 per row) still fits in four rows, just.

### 3. `webapp-open`: channel livestreams didn't work

The YouTube branch of `webapp-open` only recognises `youtu.be/…`, `/shorts/…` and
`?v=…`. So a URL like `/@NickJr/live` fell back to `https://www.youtube.com/tv`
— with as a result the **TV start page instead of the stream**. Fixed:

```bash
        vid=""
        is_live=0
        case "$url" in
            ...
            */live*)      # kanaal-livestream: de video-id wisselt, dus opzoeken
                          is_live=1
                          if command -v curl >/dev/null 2>&1; then
                              vid="$(curl -sL --max-time 12 -A "$TV_UA" "$url" 2>/dev/null \
                                     | grep -oE 'watch\?v=[A-Za-z0-9_-]{11}' | head -1 \
                                     | sed -E 's#.*v=##')"
                          fi
                          ;;
        esac
```

and the `vt-history add` is skipped for livestreams (`if [ "$is_live" -eq 0 ]`),
because a livestream doesn't belong in *Continue watching*.

Tested with a real start from the tile: first the YouTube profile picker
(one Enter, just like with the ordinary YouTube tile — that is inherent to the
TV interface), then the stream plays fullscreen straight away. Nick Jr. → PAW Patrol,
Cartoon Network → FREDERATOR/Teen Titans Go. Both with the existing
YouTube profile, so with the Premium Lite login (no adverts).

**Side effect:** the TV interface puts the watch URL into the Chromium history of
`~/.local/share/webapps/youtube`, so that the two livestreams now appear as a card
(*🔴 LIVE: Happy Holidays Fro…*, *🔴 LIVE: FULL EPISODES M…*) in *Continue watching*.
That is actually quite handy (back to the channel), but if you want them gone,
filter in `verderkijken-json` on titles that start with `🔴 LIVE`.

### Backups

`LauncherHome.qml.bak-pawpatrol`, `LiveOverlay.qml.bak-pawpatrol`,
`webapp-open.bak-live`.

## 6 December 2026 — tidied up into the `CleanBigscreen` repo

The whole setup (plasmoid overrides, launchers, radio, streaming lists,
systemd units, icons) has been brought together in one fork-friendly repo with an
`install.sh` for x86_64 and ARM64. Goal: on a fresh Fedora/Nobara or
Raspberry Pi OS image it's one command, and anyone who wants to do their own country
only adjusts JSON.

### Structure

```
CleanBigscreen/
├── install.sh / uninstall.sh
├── config/{channels,radio,tiles,settings}.json
├── pwa/bin/…            (webapp-open, tvapp-*, radio-open, *-json, cbs-json)
├── pwa/html/radio-player.html (+ radio-logos/)
├── pwa/plasmoid/…       (homescreen-override + org.cleanbigscreen.verderkijken)
├── desktop-files/*.desktop.in
├── systemd/…            (verderkijken-refresh, cleanbigscreen-update, radio-nowplaying, dvd-play)
├── icons/…
├── docs/STATUS.md       (this file, anonymised)
└── README.md
```

Installed: repo in `~/.local/share/cleanbigscreen`, and **symlinks** from
`~/.local/bin/*`, `~/.local/share/plasma/plasmoids/*`, `~/.config/cleanbigscreen` and the
systemd units to that checkout. The `.desktop` files are rendered
(`@BIN@` → `~/.local/bin`) in `~/.local/share/cleanbigscreen/generated/applications` and
then symlinked, so that a `git pull` + `install.sh --update` is active straight away.

### Channels in JSON

`LiveOverlay.qml` and `RadioOverlay.qml` had their channel list in QML; it
now comes from `cbs-json channels|radio|tiles`, read with the existing
Plasma5Support "executable" engine, with a small built-in fallback so that a
broken JSON file never gives an empty screen. `LauncherHome.qml` fills
`localModel`/`streamingModel` in the same way from `tiles.json`.
`radio.json` now also contains the streamURLs: `install.sh` generates
`radio-player.generated.html` from it (marker `/*CBS_STATIONS*/`), so that the
channel list lives in one place.

### Two pitfalls that cost money/time

1. **`StandardPaths` gives a URL, not a path.** `QtCore.StandardPaths
   .writableLocation(HomeLocation)` delivers `file:///home/<user>`, so
   `helperScript` became `file:///home/…/verderkijken-json` and the executable engine
   gave exit 127 ("Bestand of map bestaat niet" / "File or directory does not
   exist") → the "Continue watching" row silently disappeared. Fixed with
   `String(…).replace(/^file:\/\//, "")`. Symptom in the journal: no error in
   the QML, only an empty row.
2. **`chmod +x` and git.** `install.sh` was committed without the exec bit; the
   systemd service failed with `203/EXEC`. Now the unit starts `/bin/bash
   <repo>/install.sh` and the modes are correct (100755).

### Platform differences

* `chromium-lib.sh` finds the binary (`/usr/lib64/chromium-browser/…` on Fedora,
  `/usr/bin/chromium` on Debian) and on `aarch64` automatically sets
  VAAPI/V4L2 flags. `webapp-open` and `radio-open` use that lib.
* `plex-htpc` falls back to the Plex webapp on ARM (or without flatpak).
* Widevine: Fedora/Nobara → `chromium-widevine-helper`; Pi OS →
  `libwidevinecdm0` (non-free). `plasma-remotecontrollers` isn't in
  the standard repos on Fedora (COPR) and is therefore optional.
* VRT MAX/VTM GO/Plex tiles now point to their own `WebApp-*.desktop`
  launchers instead of the Chromium PWA ids (`chrome-<hash>-Default`),
  which differ per machine. `webapp-open` still uses the PWA if it is
  installed (`app_for_startpage`).

### Automatic updates

`cleanbigscreen-update.timer` (2 min after boot, then every 6 hours) → `cleanbigscreen-update.service`
→ `git pull --ff-only` + `install.sh --update`, with `Nice=15` and idle I/O so that
Plasma Bigscreen doesn't notice anything. If the pull fails (dirty checkout, no network),
the box just keeps running.

### Privacy

`.gitignore` blocks profiles, cookies, `Login Data`, caches, tokens,
service-account JSON, wifi profiles and backups. There is no
`/home/<user>` path left anywhere in the code; API keys come from the environment or
`~/.config/verderkijken/*.json`. `docs/STATUS.md` in the repo is anonymised
(ip, user and password are placeholders).

### Backups on this machine

On the first `install.sh` the original files were preserved once as
`*.bak-cbs-<datum>`; `uninstall.sh` puts them back. The old plasmoid
`org.<user>.verderkijken` has been replaced by `org.cleanbigscreen.verderkijken`.

## 6 December 2026 — three own games instead of native Linux games

### 1. Why not native

* **Emilia 3D pinball** (SDL): opens a 427x320 window and `--fullscreen`/`-f`
  does not change that. Forcing `SDL_VIDEODRIVER=x11` fails with
  `Couldn't initialize SDL video: x11 not available` (there is no X11 under the
  Wayland session), and the default Wayland path gives
  `Couldn't initialize SDL video: No available video device`.
* The KDE games (`kdegames`) are not installed and would each need their own
  focus/remote handling; the plasmoid's Application row already lists them when
  they are installed (that is the stock `appGamesView`, see below).
* The web portals that offer pinball/snake/minigolf come with ads, cookie walls
  and a login — not something you want to open with a TV remote.

### 2. What was built

| File | What |
|---|---|
| `pwa/games/pinball.html` | pinball table with 3 bumpers, 4 targets, 2 slingshots, 2 flippers, 3 balls, plunger, multiplier/jackpot/extra ball, best score |
| `pwa/games/snake.html` | 26x18 wrapping snake, combo chain, golden apple, top-5 scores |
| `pwa/games/minigolf.html` | 5 holes (par 2/2/3/3/4) with blocks, 1-4 players in turns, click-to-aim (airmouse), streaks, scorecard |
| `pwa/bin/game-open` | starts a game in kiosk Chromium in its own profile |
| `desktop-files/Game-*.desktop.in` | the three tiles (`Exec=@BIN@/game-open <game>`) |
| `icons/game-{pinball,snake,minigolf}.png` | 512x512 icons, rendered by `install.sh` in 256/128/64 too |

All three are one self-contained HTML file: canvas 2D, `requestAnimationFrame`,
`localStorage` for the best score, no network, no fonts to download. Keys:
`←`/`→` and `Enter`/`N` (pinball), arrows/WASD, `Enter`, `Space` (snake), move +
click + click with the airmouse, `←`/`→`, `Enter`, `R` (mini golf).

### 3. How a game gets on screen

`game-open` is `webapp-open`'s little brother: same `chromium-lib.sh`, same
`--ozone-platform=wayland --start-fullscreen --class=webapp-game`, but
`--app="file://…/pwa/games/<game>.html?lang=$(cbs_lang_tag)"`. It first runs
`tvapp-close-others`, so a game never sits behind (or in front of) a streaming
web app — the radio window is left alone and keeps playing. The games have their
own profile (`~/.local/share/webapps/games`), so the streaming logins in
`~/.config/chromium` are never touched.

The row itself is a `DelegateListView` with `id: cbsGamesView` between "Free
streaming" and "Recent". Two things that mattered there:

* the stock Bigscreen homescreen **already has** a row with `id: gamesView`
  (the Application-category row that filters `ApplicationCategoriesRole` for
  `Game`). It was renamed to `appGamesView`; two identical ids make the whole
  plasmoid fail to load.
* that stock row also *showed* our three tiles a second time, because
  `Game-*.desktop` carries `Categories=Game;…` (which it must, for menus and
  KRunner). The row has since been removed altogether — see the next section.
* the tiles are data: `config/tiles.json` → `"games": [...]`, read through
  `cbs-json tiles` (which now also passes the `games` key through). Without the
  file the `ListModel` in the QML is the fallback, exactly like the other rows.

### 4. Language and Chromium's translate bubble

The games read `?lang=` from the URL first and fall back to `navigator.language`
— same trick as the radio player, because Chromium remembers its language in the
profile (a game started while the desktop was Dutch stayed Dutch after switching
to English). `title`, HUD labels and hints are all `T("English", "Nederlands")`.

The "wil je deze pagina vertalen?"-bubble turned out **not** to be disabled by
`--disable-features=Translate,TranslateUI` on Fedora/Nobara: the distribution
wrapper (`/usr/lib64/chromium-browser/chromium-browser.sh`) already adds its own
`--disable-features=…` and only one list survives. Fix:
`cbs_chromium_disable_translate <profile>` in `chromium-lib.sh` sets
`translate.enabled=false` (and `blocked_languages="en"`) in the profile's
`Preferences` — idempotent, does nothing if python3 or the file is missing. It
is called by `game-open`, `radio-open` and `webapp-open` (both the YouTube and
the default profile).

### 5. Verified on the box

* Home screen (Dutch desktop): "Spellen" row with the three icons, focus works,
  `Enter` on Pinball opens the game fullscreen.
* Session set to `en_GB.utf8`: row reads "Games", the games say
  "Press Enter"/"BALLS"/"launch"/"new game", no translate bubble.
* Gameplay: mini golf drag-to-aim works with `dotool` pointer injection
  (`mouseto`/`buttondown`/`buttonup`); ball sunk, hole 2 with its block renders,
  strokes/total update.
* Screenshots: `docs/screenshots/10-games-en.jpg` … `13-minigolf-en.jpg`.

## 6 December 2026 (later) — games polished, and one Games row instead of two

### 1. Two "Spellen" rows

After the games were installed the home screen showed two rows called "Spellen":
`cbsGamesView` (our tiles) and the stock `appGamesView` (every application with
`Categories=Game`, which includes our three desktop files *and* the Steam games
on this box).

First attempt — filter our three storage ids out of `appGamesView` — removed the
duplicate tiles but left two rows with the same title, which still reads as a
bug on a TV.

What it is now:

* the stock `appGamesView` is gone (it was a copy of the stock homescreen and
  only existed for the Game category);
* `cbsGamesView` is the only row called "Games";
* `appsView` ("Applications") no longer filters `Game` out; it only hides our
  own three storage ids (`ApplicationStorageIdRole`), so Steam and other
  installed games stay reachable in one alphabetical row instead of getting a
  second "Games" row.

`Categories=Game…` stays in `Game-*.desktop`: menus, KRunner and the
applications list still want it.

### 2. Mini golf and the airmouse

Drag-to-aim assumed a mouse that stays put while the button is held. An airmouse
does the opposite: the pointer keeps moving with every wobble of your hand, so
the drag length (the power) changed all the time and the shot went anywhere.

The new scheme never needs a drag:

1. the aim line follows the pointer (ball → cursor),
2. click: the aim is frozen and the power meter starts sweeping,
3. click again: the shot goes with the power of that moment.

`←`/`→` turn the aim, `Enter`/`Space` work the meter the same way, `R` replays
the hole. The ball is drawn with a trail, the hole glows when the ball gets
close, and the flag waves; a hole in one bursts confetti and plays an arpeggio.
Streaks (par or better in a row), holes in one, the best streak and the best
round (`cbs-minigolf-best`, lowest total strokes) are kept.

### 3. Snake: combo instead of one apple at a time

* Eating within 2,2 s after the previous apple keeps a combo alive: ×2 … ×5,
  the score per apple and the pitch of the beep go up with it. A bar under the
  score shows how long the combo still lasts.
* Every fourth apple there is a chance of a golden apple (+50 × combo, two
  segments of growth) that disappears after 8 s.
* Score popups, particles, a red flash and a screen shake on death, and the
  top-5 scores in `localStorage` (`cbs-snake-scores`) next to the single best
  score that was there before.
* Direction changes are buffered (two deep), so a quick double turn on a remote
  no longer eats an input; the board got a checker pattern and the snake a
  tongue.

### 4. Pinball: multiplier, jackpot, extra ball

* Bumpers, targets and slingshots score, and every hit within 2,6 s keeps a
  combo counter alive: 3 hits is ×2, up to ×5. The panel shows the multiplier
  and a bar that drains when you stop hitting.
* All four wall targets in one run is a JACKPOT (2 000 × multiplier) and resets
  the targets.
* 5 000 points gives one extra ball (once per game).
* Two slingshot triangles and two posts were added next to the flippers,
  physics runs in substeps (a 2 600 px/s ball would otherwise tunnel through a
  bumper) and the launch is strong enough (-1 720 px/s) to actually reach the
  bumpers — the old -1 250 died halfway up the table.
* A ball that sits still for 3 s gets a small nudge, so a game can never hang.

### 5. Sound

No audio files: every game synthesises its own sound with the Web Audio API
(`OscillatorNode` + a noise buffer for the mechanical bits): putt, wall tap,
sink arpeggio, bumper, flipper clack, drain, jackpot fanfare. If the browser
refuses to start an `AudioContext` (no user gesture yet), everything simply
stays silent — no error, no broken game.

### 6. Tested

* `node --check` on the three scripts, then a logic harness in node with stubs
  for canvas/DOM/audio: snake eats/grows/chains combos and dies against the
  wall with the high score stored; pinball launches, scores, multiplies ×2,
  pays the jackpot and resets the targets; mini golf charges, shoots at exactly
  `power × 1 500`, rolls out and sinks.
* Headless Chromium on the box (`--headless=new --screenshot`) for the three
  layouts, plus a pointer-event test for the new mini golf flow (pointermove →
  aim, pointerdown → charge, pointerdown → shot with `strokes = 1`).
* Not yet verified on the TV itself: the plasmoid change needs a plasmashell
  restart, and the airmouse needs a human hand.

## 6 December 2026 (third round) — wrapping snake, plunger, multiplayer mini golf

### 1. Snake wraps around

`tick()` no longer treats the board edges as death: the new head is
`(x + dx + COLS) % COLS`, same for rows. Only the snake itself kills you now.
The board edges got four faint ticks and the line under the board reads
"edges wrap" ("randen lopen door"), otherwise the first wrap looks like a bug.

### 2. Pinball has a plunger (Space Cadet style)

`Enter`/`Space` used to launch with a fixed speed. Now it is held: the spring
under the ball compresses, the vertical meter on the right sinks from 0 to
100 %, and releasing fires with that power — `vy = -(1050 + power × 750)`.

A *minimum* of 22 % is enforced. With the old fixed -1250 px/s the ball died
halfway up the table; with a free plunger a tap would do the same and the ball
would drop straight into the drain, which is a lost ball for nothing. So even
the weakest shot reaches the middle of the table and stays playable.

The spring is drawn at x = ball, from y 772 to 826 — below the flipper tips
(y ≈ 829) and after them in the draw order, so it never covers the flippers.
The meter sits on the right wall (y 200…420, between the target at 470 and the
bumper at 300) with its label underneath, outside the playfield decoration.

### 3. Mini golf: 1-4 players, turns, colours, shot effects

Setup screen when the game opens: "How many players?" with four coloured
buttons (click, or press `1`-`4`; `Enter` = one player). Every player has a
colour (`#ff6b6b`, `#7dffb3`, `#ffd166`, `#7ec8ff`) and its own ball, aim line,
trail and strokes.

Flow: players take turns on the *same* hole until everyone has holed out, then
a results panel shows the strokes per player (winner marked) and the next hole
starts. Only one ball is ever in play, so nobody's ball gets pushed around. The
players who already holed out show as small coloured dots next to the cup.

Scoring: per player per hole, and the end table shows every hole next to the
total with the winner highlighted (a tie is possible). The "best round" record
(`cbs-minigolf-best`) is only kept for a single player — a multiplayer total is
not comparable.

Shot effects: an expanding ring, a cone of particles in the shot direction, a
screen shake proportional to power, and the existing putt/wall/sink sounds.

One real bug found while testing: `p.strokes` was only reset in `startHole()`,
not in `beginTurn()`, so player 2 started the hole with player 1's stroke count.
Fixed in `beginTurn()` — and that is exactly what the node harness checks now.

### 4. The Plasma wallpaper behind the games

`game-open` now passes `&bg=file://…` with a small blurred copy of the current
wallpaper (`cbs_games_background` in `chromium-lib.sh`):

* the image comes from `Image=` in `plasma-org.kde.plasma.desktop-appletsrc`
  (last occurrence wins, because the file has a block per containments);
* a wallpaper *package* is a directory, so then the first jpg/png/webp inside it
  is used;
* `convert` (ImageMagick) resizes to 640x360, centre-crops and blurs (`-blur 0x4`)
  and lifts brightness/saturation (`-modulate 130,150`) — the first version only
  blurred, but the default Nobara wallpaper is so dark that the result was an
  invisible dark smudge on the TV; now the colour of the background still reads;
* the result is cached in `~/.cache/cleanbigscreen/games-background.jpg` and
  only rebuilt when the source is newer;
* no config, no file, no ImageMagick → nothing is passed and the game keeps its
  own dark background. The feature can never break a game.

The games paint that image as the page background and lay a 58 % dark scrim over
the canvas, so the wallpaper is visible around and faintly through the playfield
while the HUD stays readable. The mini golf setup screen skips the scrim: it is
the best-looking proof that the TV background is still there.

### 5. Tested

`node tools/game-selftest.mjs` — 40 checks now:
* snake: wrap right→left and top→bottom, self-collision still fatal, combo and
  top-5;
* pinball: full plunger launch (-1800), ball reaches the bumpers, multiplier,
  jackpot payout, targets reset;
* mini golf: charge → shot at exactly `power × 1500`, shot effects present,
  sinking, hole end after the last player, two players alternating with their
  own stroke counts, winner of a hole, round end with the right winner, and the
  single-player record.

Screenshots 11-14 regenerated with headless Chromium including `?bg=`
(1280x720, the same window size the TV sees).

---

## 6 December 2026 (fourth round) — a real graphical overhaul

The three games played fine after the previous round but they looked like a
programmer's sketch: flat outlines, no depth, mini golf like a green rectangle.
This round is only about how they look (and one drawing bug that made the wrap
look broken), plus arrow keys on the mini golf player select.

### 1. Snake: the wrap bug was in the drawing, not the rules

The wrap-around itself was correct — the head really did come back on the other
side. What looked like a bug was the body: it was drawn as one polyline through
the cell centres, so when the head jumped from column 25 to column 0 the line
was drawn straight across the whole board. One long diagonal streak, every time
you passed an edge.

Fixed in `drawSnake()`: a segment that is more than one cell away from its
neighbour is split into two halves, and each half is shifted a full board width
towards its neighbour (`shifted(a, b)`). The body is clipped to the board, so it
now visibly runs off one edge and comes in on the other. The same fix is what
the harness checks (`wrap right→left`).

While in there the body became a proper serpent instead of a chain of blobs:

* the outline is one ribbon that tapers from head to tail (`width(k)`), filled
  per segment with a gradient so the colour runs from mint at the head to deep
  green at the tail — no more beads where two segments meet;
* vertices and the tail get a round cap, plus one light stroke along the top for
  a wet-shine;
* the head is a rounded shape rotated to the direction of travel, with eyes and
  a flicking tongue.

The board is now painted once into an offscreen canvas: glass panel, faint grid
and dots, a light pool at the top, a vignette, and the two "portals" — a glow
along each edge with chevrons pointing off the board, so it reads as *this edge
continues over there* instead of a wall.

### 2. Pinball: built like Space Cadet

The old table was outlines on a dark rectangle. Now:

* the playfield is painted art (deep navy with a warm glow, painted arcs, a big
  emblem with the play triangle, floor arrows, a spinner between the posts, a
  fine dot texture, corner hatching) — drawn once into `fieldArt`;
* a chrome dome rail across the top, drawn as three stacked strokes (dark, mid,
  highlight) so it reads as polished steel;
* bumpers are 3D: a foot, a coloured body with a radial gradient, a chrome ring,
  lamp feet around the base that light up on a hit, and a small white plastic cap
  with the score printed on it. Each bumper has its own colour (amber, orange,
  blue);
* drop targets sit in metal racks and are bevelled and lit, dark when hit;
* slingshots are frames with a red rubber band that flashes;
* flippers are tapered steel blades with a red rubber edge and a chrome hub,
  picking up the key state;
* the ball has a shadow, a metallic body and a specular dot, plus a tapering
  trail.

The backglass panel is now a dot-matrix screen (amber monospace score with
scanlines), lamp rows for the multiplier and the jackpot, bulb-style ball
indicators, and a real *instruction card* in the bottom corner listing the
controls — like the card stapled into a real cabinet.

The plunger moved into a proper trough at the bottom with a visible coil, a red
knob and a foot plate; the gauge on the right wall got scale ticks, a
needle and a percentage. Four `targets` at the top moved up so the chrome dome
no longer runs through them, and the ball now waits at `y = 800`, between the
flipper tips, instead of on top of them.

### 3. Mini golf: I Love Golf, modernised

* The course is painted once per hole into `courseArt`: turf with soft mown
  stripes, a sun pool at the top, grain, worn patches around the tee and the cup,
  sand bunkers with a rim and pebbles, trees outside the boards, and edging made
  of wooden sleepers instead of a stroked rounded rectangle;
* obstacles are stone planters with a grass top and masonry joints;
* the cup has a rim and a shadow, the pole is chrome with a white ball on top and
  the flag is a two-tone cloth that waves (and is clamped so a hole near the top
  does not put the flag through the score panel);
* the ball is a glossy sphere in the player's colour with a drop shadow, a
  highlight and rolling marks; the aim is a dotted line of 22 fading dots with an
  arrow head, and while charging there is a ring around the ball that fills
  green→amber→red with a little putter swinging round with it;
* the HUD is three glass panels: hole + par, the active player with their stroke
  count, and a scorecard with a colour dot and one dot per hole (green under par,
  white par, red over par);
* the setup screen is a proper start screen: title with a gradient, four cards, the
  chosen one outlined in its colour with an arrow above it, and golf-green glow
  over the Plasma wallpaper.

Bunkers and trees are data on each hole (`sand`, `trees`) so a hole can be
dressed without touching the drawing code.

### 4. Player select and controls with arrows

`←` `→` move the selection on the start screen, `Enter` starts, `1`-`4` still
start straight away, and hovering over a card with the airmouse moves the
selection too. During play the arrow keys keep working next to the pointer
(`←` `→` aim, `Enter`/`Space` charge and shoot), so nothing depends on the
airmouse.

### 5. Cheap on a Raspberry Pi

Only the *static* art is cached (board, table, course); the moving parts are a
few dozen paths per frame. `newCanvas()` returns `null` when `document.createElement`
is missing, in which case the art is drawn straight onto the main canvas — that
is what keeps `tools/game-selftest.mjs` running in node (its stub now also has
`createElement`).

### 6. Tested

`node tools/game-selftest.mjs` still passes all 40 checks (nothing in the physics
changed). The three games were captured with headless Chromium at 1280x720 with
`?bg=` for every state that matters: start screen, mid-game, plunger charging,
wrap, multiplayer scorecard, hole results and the end screen. Screenshots 11-14
in `docs/screenshots/` were regenerated from those.

## 7 December 2026 (fifth round) — home row, death zone, hazards and obstacles

### 1. The second row of games was "Recent"

The Games row was correct, but "Recent" showed Pinball again right below it, so
the home screen still looked like it had two game rows. Our three tiles are now
filtered out of `Recent` as well; they live in the Games row only, and that row
keeps its keyboard/mouse focus behaviour.

### 2. Pinball: the lane is a death zone, and more Space Cadet

The trough used to *catch* a ball that rolled back down — that felt wrong. It is
now a dead end: after the launch grace of 0.8 s, a ball in the lane counts as a
lost ball, exactly like the drain under the flippers. The ball also rests on the
plunger tip instead of being drawn through the rod.

Extra table features, all in the Space Cadet spirit: three B-O-N rollover lamps
above the bumper cluster (light them all for a bonus and a multiplier step), the
spinner between the posts now really scores and spins, and the backglass has a
rank ladder (Cadet → Admiral) with a progress bar that promotes you as the score
climbs. The slingshots were repainted in violet so they no longer look like two
black holes.

### 3. Mini golf: windmills, a slider and a ramp

Holes now carry `obstacles`. A windmill (segments that rotate and bounce the
ball) guards holes 1 and 3, a sliding block with a rail guards holes 2 and 5, and
hole 4 has a booster ramp that kicks the ball along its chevrons (with a 0.7 s
cooldown so it cannot pump the ball). The obstacles are drawn per frame; the rest
of the course is still the cached painting.

### 4. Snake: hazards, and the wallpaper really shows

The board went from opaque navy to a translucent violet (0.30-0.38 alpha) and
the page dim was lowered, so the Plasma wallpaper is visible through the glass.
`cbs_games_background()` now lifts brightness/saturation more
(`-modulate 148,162 -brightness-contrast 6x4`) because the Nobara wallpaper is
nearly black.

New hazards keep it from being boring: a chicken wanders one cell at a time and
a bottle stands still; touching either costs 40 points, resets the combo and
takes two segments off the serpent. They spawn at most two at a time, never on
the snake or the food, and disappear after ~15 s.

### 5. Tested

`node tools/game-selftest.mjs`: 40/40. Headless Chromium on the test box: no JS
errors for the three games, screenshots of the windmill (hole 1), slider (hole 2),
ramp (hole 4), a long serpent with a chicken and a bottle, and the pinball panel
with the rank ladder. Deployed to the test box and `plasmashell` restarted so
the Recent filter is live; nothing was pushed to GitHub.

## 7 December 2026 (sixth round) — natural flippers, 8-bit music, water and absurd holes

### 1. Pinball: flippers that feel like flippers

The flipper angle used to jump to its target in one frame, and the kick was
computed from the tip only. Now the flipper turns with an angular speed (44 rad/s
up, 13 rad/s back) and the speed depends on how far it still has to go, so the
swing accelerates and settles. The collision no longer uses the tip but the
actual contact point on the blade (`|omega| * distance from the pivot`), so a
touch near the base is a soft nudge and a hit on the tip is a full smack.

On top of that there is a "miracle save": if you flip while the ball already
hangs below the pivot and is not yet moving up, its vertical speed is forced
upwards (`-max(520, contactSpeed * 0.55)`) and the table says "What a save!".
Without it there was no way to recover from a ball that had rolled onto the
flipper; now the last split second counts. A 0.9 s cooldown stops it from firing
on every bounce.

The pace was rebalanced with a simulated player (`/tmp/pbstat3.mjs`): median
rally 6.4 s, p25 3.3 s, so the table is playable but not an endless loop.

### 2. 8-bit background music in all three games

New `MUSIC` module per game: a Web Audio step sequencer with a swinging eighth
grid, a look-ahead scheduler (0.24 s), square/triangle voices and filtered noise
for the brush and hats. Master gain 0.055, so it sits under the sound effects.
Nothing is downloaded — the music is generated, so it is royalty-free by
construction. It starts on the first key press or click (autoplay policy) and
`M` mutes it without touching the effects.

Per game: pinball is a cyberpunk loop in A minor (134 BPM, pumping bass, square
arpeggio, hard hats) and snake plus mini golf share a loungy F major vamp
(94/88 BPM, Fmaj7 → Em7 → Dm7 → G7, walking bass, soft chord stabs, brush).
The hint line of every game shows `M music`.

### 3. Mini golf: water, bridges, ferries, portals and a vortex

Three new holes (6-8) plus new physics:

* **Water** (`h.water`): a ball that enters gets a splash, one penalty stroke and
  a respawn on the last dry spot (or the tee). `lastDry` is remembered every
  frame, so you never lose more ground than the shot that went in.
* **Bridges** (`h.bridges`): wooden planks that count as dry land, drawn with a
  shadow on the water.
* **Ferry**: a bridge that sails up and down over the lake on a sine curve.
* **Conveyor**: a belt with moving chevrons that pushes the ball along.
* **Vortex**: pulls the ball in and spits it back to the shore (one stroke).
* **Bumper**: pinball-style, launches the ball away with a ring.
* **Portals**: two rings; rolling into one drops you out of the other, which makes
  a shortcut possible on the last hole.
* A `toast` near the ball explains what just happened ("Splash! +1 stroke").

The hole order now grows: windmill, slider, ramp, slider maze, then the canal
with two islands, the lake with the ferry and the vortex, and an absurd finale
that combines the vortex, a portal, a windmill, a conveyor, a ramp and a lake.

### 4. Cached course art was 50 px off

Redrawing the course into the offscreen canvas used the same offset twice
(`translate(-(ROOM - PAD))` while `drawField` already places the image at
`ROOM - PAD`), so the painted grass, sand and tee markers sat ~50 px above the
real playfield: the ball bounced off walls that were not where the grass ended.
The translate is gone (and the fallback path translates the other way), so the
painting now lines up with the physics.

### 5. Tested

`node tools/game-selftest.mjs`: 52/52 (12 new checks: bridge is dry, canal is
wet, splash costs a stroke and respawns, portals teleport, the ferry moves, every
tee and hole is dry and inside the course). A reachability search
(`/tmp/golfreach.mjs`, 24 directions × 5 powers per position, breadth-first)
finds every hole including the three new ones, and headless Chromium shows no JS
errors. Screenshots 11-13 regenerated. Nothing was pushed to GitHub.

## 7 December 2026 (seventh round) — Steam games back, no plunger, and a settings app

### 1. The Games row had lost the Steam games

When the fork replaced KDE's `Games` row with its own list, it fed that row from
`config/tiles.json` — only the three bundled HTML5 games. Every Steam title that
the stock plasmoid used to show was gone, which was never the intention.

The row is now built the way the stock plasmoid does it, from
`Plasmoid.applicationListModel`, with a `KSortFilterProxyModel` that keeps every
application whose `ApplicationCategoriesRole` contains `Game` and drops the
blocklisted ones. So the row is: Pinball, Snake, Mini golf **plus** Deponia,
Disco Elysium, Down the Rabbit Hole, Lost in Play, Putt-Putt, Spy Fox, Broken
Sword, … — whatever is installed, and new installs appear by themselves.

The `Applications` row got the opposite filter (`cats.indexOf("Game") === -1`),
so no game is listed twice. On top of that a `hiddenIds` array from the tiles
config removes games the settings app switched off. `config/tiles.json` keeps a
`games` list only as the canonical names/desktops for the three bundled games.

### 2. Pinball: the plunger is gone, the table launches

The charge-and-follow plunger was the most annoying thing on the table: the
spring was drawn relative to the ball, the ball sat in a channel that ate it when
it rolled back, and you had to hold a key before every ball.

All of it is removed:

* `state.charge` / `state.charging` no longer exist. `resetBall()` puts the ball
  at `y = 830` in the lane and sets `state.ready = 1.1`; `update()` counts that
  down and calls `launch()`, which fires the ball up the lane with
  `vy = -(1420 … 1600)` and a small random `vx`.
* `Enter` / `Space` / a click on the table skip the wait (`state.ready = 0`), `N`
  still starts a new game.
* The lane is now a plain return channel drawn as a violet trough with a fixed
  spring at the bottom (`LANE.x + 4, LANE.top - 34, 20, …`), not a rod glued to
  the ball. Falling back into it is still a death zone, as before.
* The gauge column shows five pulsing lamps ("auto launch") instead of a power
  meter, and the backglass says **AUTO LAUNCH / next ball coming up**.
* A 5 s saver plus a 0.9 s `laneGrace` after launch, so the automatic shot can
  never instantly cost the ball.

The instruction card gained an `M — music` row. `tools/game-selftest.mjs` was
rewritten for the new flow: "bal wacht op de automaat" (ready = 1.10) and "kast
schiet zelf af" (after 1.5 s the ball is alive at y ≈ 504); the whole suite exits
0 again.

### 3. A settings app, built for the couch

`CleanBigscreen settings` (new row between *Free streaming* and *Games*, and in
the Applications row) is a full-screen HTML page in kiosk Chromium, driven by the
remote:

```
pwa/bin/cbs-settings-serve   # 127.0.0.1 only, token in the path, writes tiles.json
pwa/bin/cbs-settings         # starts the server, opens Chromium, kills it on exit
pwa/settings/index.html      # the UI (rows, tiles, real icons, add overlay)
desktop-files/CleanBigscreen-Settings.desktop.in
```

* **Rows as tabs**: Local streaming, Free streaming, Games. Each tab shows the
  real icons at TV size; `←→↑↓` move, `↑↓` also reorder, `Delete` removes,
  `A`/`+` opens a searchable list of all installed apps, `Enter` on the Games tab
  shows/hides a game, `Tab` goes to the next row, `R` restarts the home screen,
  `Esc` saves and closes.
* **Server**: `cbs-settings-serve` serves the page and the icons
  (`ROOT/icons`, `~/.local/share/icons`, flatpak exports, `/usr/share/icons`,
  pixmaps, with a theme-glob fallback), scans the `.desktop` files for the add
  list (~166 apps, 41 of them games on this box) and writes `tiles.json` with a
  timestamped `.bak-cbs-<date>` next to it. Every request needs the random token
  in the URL; nothing is reachable from outside the box.
* **Games cannot be added by hand** (the row is installed applications), so that
  tab toggles a `hidden` list instead — added to `cbs-json tiles` output and
  consumed by the launcher.
* `cbs-settings` closes other TV apps first (the radio keeps playing) and opens
  Chromium with `--class=webapp-settings`, `--start-fullscreen`.

`install.sh` needed no change: `pwa/bin/*` is symlinked wholesale and the
`.desktop.in` glob picks up the new launcher.

### 4. Tested

`node tools/game-selftest.mjs` → exit 0, no FAIL; `node --check` on the games and
the QML/journal shows no new warnings. The server was tested against a scratch
config (`CBS_CONFIG_HOME=/tmp/cfgtest`): a save preserved the `system`/`games`
rows, wrote `hidden: ["Game-Snake.desktop"]` and produced a backup; `/api/state`
reported 166 apps / 41 games. Deployed to the TV with md5 verification
(games HTML + `LauncherHome.qml` identical to the repo), `plasmashell`
restarted, and `cbs-settings` launched for real — main view, Games view (with a
hidden game) and the add-app overlay all render at 1280×720 (new screenshots
15, 16 and 17). `README.md` got a Settings app section plus the corrected games
row/plunger text. Nothing pushed yet.

### 5. Reachable with the remote, and no Tab anymore

The settings app used to live only in its own row, and switching rows meant
pressing Tab — which a TV remote does not have. Three changes:

* **Top bar**: a new indicator (`ui/indicators/CleanBigscreen.qml`, icon
  `preferences-system-symbolic`) sits right next to Plasma's settings gear and
  starts `~/.local/bin/cbs-settings` through a `Plasma5Support.DataSource`
  (`engine: "executable"`), the same mechanism the channel picker uses. The
  header's KeyNavigation is rewired: Favorites → CleanBigscreen → Settings.
* **Sidebar** (Meta): `CleanBigscreen settings` / *CleanBigscreen-instellingen*
  above *Settings* in `homeoverlay/MainColumn.qml`, with the up/down chain
  updated (keyboard → CleanBigscreen → Settings). The label was added to
  `locale/nl.po` and the catalogue recompiled.
* **The app itself** now has three zones instead of a Tab key: `grid` → `tabs`
  (arrow up on the top row) → `buttons` (arrow right past the last row tab),
  and back down again. Left/right on the tiles wraps, so *Add app* is one press
  away even on the 20-game row. The footer hints say so as well.

Bug found while testing: the sidebar called `cbsRunner.homePath` instead of
`root.homePath`, so the command became `undefined/.local/bin/cbs-settings` and
nothing happened (silently, because the executable engine discards output). With
`root.homePath` it launches. Both entries were tested on the TV with `dotool`
(arrows + Enter on the header icon and in the sidebar), and screenshots 15-17
were retaken with the new footer.

## 7 December 2026 (eighth round) — live TV and radio in the app, import/export, logo

### 1. Two more rows in the settings app

`ROWS` in `cbs-settings-serve` now has five entries; `channels` and `radio` are
real editors, not just viewers:

* **Live TV** — `config/channels.json`, tiles drawn as a coloured badge with the
  channel's initial instead of an icon (19 channels, no icon files needed).
* **Radio** — `config/radio.json`, same idea, `stream` instead of `url`.
* `Enter` on a channel or station opens a small form (name / group / url →
  Save → Cancel) that is navigated with `↑` `↓` and `Enter`, so nothing needs a
  keyboard except typing the address. `Delete` removes, `A`/`+`/the *Add* tile
  adds, and a new entry gets a colour from a fixed palette (`colorFor()`).
* The save handler validates (name required, `http(s)://` only, `id` derived
  from the name for radio) and writes each file with its own
  `*.bak-cbs-<stamp>`.

### 2. Export and import, so rows can be shared

* **Export** writes `cleanbigscreen-<stamp>.json` (full snapshot) and `.csv`
  (one line per tile) into `~/Downloads`, and the CSV carries the **URL of every
  webapp** — read back out of the `.desktop` `Exec=` line by `desktop_url()`.
* **Import** picks the newest `cleanbigscreen*.json|csv` (also `tiles*`,
  `channels*`, `radio*`) from `~/.local/share/cleanbigscreen/import/`,
  `~/Downloads`, `~/Desktop` or `$HOME`, and writes back the rows it finds.
* The important bit for sharing: `ensure_webapp()` **creates the missing
  `.desktop`** for an imported tile that has a `url`
  (`Exec=~/.local/bin/webapp-open <url>`, the icon from the CSV, a
  `StartupWMClass`), so a pasted CSV produces working tiles instead of dead
  ones. Tested with a five-line "app pack".

Bugs found while testing: a CSV with an extra comma made `DictReader` hand lists
to `.strip()` (now coerced, and the endpoint returns 400 instead of dropping the
connection); `import_candidates()` used to include `config_dir()` itself, so it
would happily import its own live `radio.json`; and `apply_import()` ran
`ensure_webapp()` on the *cleaned* rows, which had already lost the URL.

### 3. Look: the logo

The app now uses the logo's palette — coral `#F26444`, green `#22C55E`, amber
`#F59E0B` on a warm dark background — and the header shows the TV-and-play mark
from `logo.svg` (same geometry, cropped `viewBox`, white outline for dark mode).

### 4. Screenshots and docs

Retaken on the TV: 15 (Local streaming), 16 (Games with a hidden game), 17
(add-app overlay), plus new 18 (Live TV), 19 (Radio), 20 (edit form) and an
English 05-sidebar (the sidebar now has the *CleanBigscreen settings* entry).
The four game shots were regenerated too — the snake injection had produced a
snake split in two halves over the wrap edge, now one contiguous body.

README: it now opens by saying this is a **mod of Plasma Bigscreen** rather than
a replacement, the gallery has the settings screens, the settings section covers
all five rows and the form, there is a new *Sharing rows with the community*
section with the CSV schema and the import folders, the i18n count went to 10,
and the troubleshooting table knows about Import/No import file/dead tiles.
