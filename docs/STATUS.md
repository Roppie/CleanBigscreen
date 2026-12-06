<!--
  Technisch logboek van het CleanBigscreen-project: waarom bepaalde keuzes gemaakt zijn
  (Widevine, geo-blokkades, SPA-snapshots, prioriteiten, de repo-conversie).
  Documentatie, geen installatie-instructie. Persoonlijke gegevens (ip,
  gebruiker, wachtwoord) zijn vervangen door placeholders.
-->

# CleanBigscreen — status & handoff

Laatst bijgewerkt: 2026-12-06 (repo CleanBigscreen + install.sh voor x86_64/ARM64)
Machine: `<user>@<tvbox-ip>` (hostnaam en wachtwoord weggelaten), plasmoid
`org.kde.bigscreen.homescreen` als **user override** in
`~/.local/share/plasma/plasmoids/`.

## Waar alles staat

| Bestand | Rol |
|---|---|
| `contents/ui/main.qml` | root containment; slikt kale toetsaanslagen in en opent de zoekoverlay; BackHandler-guards |
| `contents/ui/search/SearchOverlay.qml` | transparante zoekoverlay in het widgetvenster (z:1000) |
| `contents/ui/search/SearchTextField.qml` | zoekveld, zwarte plaat 0.55 alpha, witte rand bij focus, 32px |
| `contents/ui/search/SearchListView.qml` | Milou.ResultsView, witte 28px tekst, 18px subtekst op 0.72 alpha |
| `contents/ui/search/SearchWindow.qml` | **oude** losse LayerShell-versie, niet meer gebruikt |
| `contents/ui/live/LiveOverlay.qml` | live-tv zenderkiezer (11 zenders, GridView 5 kolommen) |
| `contents/ui/indicators/Live.qml` | tv-icoontje in de rechterbovenhoek |
| `contents/ui/indicators/Search.qml` | stuurt nu `searchRequested()` i.p.v. `Plasmoid.openSearch()` |
| `contents/ui/HomeHeader.qml` | Search/Live/Favorites-keten + signalen |
| `contents/ui/HomeScreen.qml` | `firstFocusItem` voor focusherstel, `maxHeight` budget |
| `contents/ui/homeoverlay/MainColumn.qml` | zijbalk met "Live tv"-knop, alles transparant |
| `contents/ui/launcher/DelegateListView.qml` | null-guard in `onCurrentIndexChanged` |
| `$HOME/.local/share/verderkijken/VerderKijkenRow.qml` | gedeelde rijcomponent "Verder kijken"/"Nieuw" |
| `~/.local/share/verderkijken/*.py` (verderkijken-json, nieuw-json) | data-helpers + caches |

## Wat opgelost is

### Taal (i18n): Engels is de bron, Nederlands de vertaling

De QML gebruikte hardcoded Nederlandse teksten ("Verder kijken", "Zoeken…"), dus een
Engelse desktop kreeg alsnog Nederlands te zien. Nu is Engels de `msgid`
(`i18nd("cleanbigscreen", "Continue watching")`) en staat de Nederlandse vertaling in
`locale/nl.po` → `~/.local/share/locale/nl/LC_MESSAGES/cleanbigscreen.mo`. Zonder
catalogus voor de actieve taal blijft de Engelse tekst staan; er is dus geen enkele
weg waarlangs een Engelse desktop Nederlands te zien krijgt.

Twee dingen bleken niet in QML te zitten en zijn apart gefixt:

- **Radiospeler (HTML)**: `"Verbinden…"` en `"Stream niet bereikbaar"` stonden hard in
  de JS. Die zitten nu in de `TEXT`-tabel (`en`/`nl`).
- **Chromium**: een webapp onthoudt de taal in zijn profiel. Met de hand getest:
  `LANG=en_GB` + plasmashell-herstart gaf een Engelse UI, maar de radiospeler bleef
  Nederlands én Chromium bood "Dutch → English" aan. Daarom geven `radio-open` en
  `webapp-open` de sessietaal nu expliciet mee (`cbs_lang_tag()` in
  `chromium-lib.sh`): `--lang=nl-NL` en `?lang=nl-NL` in de URL van de speler.
  `--disable-features=Translate,TranslateUI` haalt de vertaalbubbel weg.

De datum in de klok volgt de Plasma-regio-instellingen, niet de UI-taal: een Engelse
UI kan dus "zondag 6 december" tonen. Zendernamen/ondertitels komen uit
`config/*.json` en zijn data, geen UI.

### Zoeken (KRunner-hijack)
`DesktopView::handleKRunnerTextInput()` in plasmashell stuurde elke losse letter naar
`org.kde.krunner` (zwarte KRunner-plaat). Opgelost door:
- root `Keys.onPressed` in `main.qml` slikt platte tekst in en roept
  `searchOverlay.showOverlayWithText(event.text)` — de eerste letter gaat dus niet verloren;
- `indicators/Search.qml` + zijbalk roepen `searchOverlay.showOverlay()` aan via
  `searchRequested` → HomeHeader → HomeScreen → main.qml (geen `Plasmoid.openSearch()` meer);
- geen tweede overlay meer openen als er al één actief is;
- Escape/Back sluit en zet focus terug op `VerderKijkenRow.focusStrip()`.

Bewezen met `dbus-monitor`: `krunner calls: 0`. Door gebruiker bevestigd: "het lijkt te werken".

### Live tv (Vlaamse zenders)
Streams zijn login/geo-walled: VRT MAX via `login.vrt.be`/`sso.vrt.be` (clientId
`vrtnu-site`), VTM GO redirect naar `login.dpgmedia.be?client_id=vtm-go-web`, Play/WTV
ook achter login. `yt-dlp 2026.11.23` kan geen van beide pagina's extraheren
(`Unsupported URL`), ook niet met cookies.

Oplossing: `LiveOverlay.qml` toont 11 zendertjes (Eén, Canvas, Ketnet, Sporza,
VRT NWS, VTM 1–4, Play, WTV) en start bij Enter:

```
/usr/lib64/chromium-browser/chromium-browser.sh --profile-directory=Default \
    --start-fullscreen --app="<live-url van de zender>"
```

Dus het bestaande Chromium-profiel met de bestaande logins, fullscreen (geen `--kiosk`,
F11 blijft werken). Entry points: tv-icoon rechtsboven én "Live tv" in de zijbalk.

## Openstaande puntjes
- Elke zender een keer aanduiden op de echte TV (VRT MAX / VTM GO / Play / WTV).
- "Verder kijken": enkel Stremio hervat betrouwbaar; Kodi is geïnstalleerd maar heeft
  nog geen bibliotheek, dus de Kodi-lezer levert daar nog geen kaarten.
- Controleer of de overige popups (Settings/Volume/Wifi, Shutdown, PairWindow,
  FavoritesManager) geen zwarte platen meer hebben.
- Launcher-raster visueel checken na de IconDelegate-herschrijving.

## Debug-hulpjes op de .34
- `/tmp/rssh` — ssh-wrap met askpass (`SSH_ASKPASS_REQUIRE=force`)
- `/tmp/shot.sh <out>` — spectacle-screenshot (let op: als de TV in standby gaat levert
  de screencast egale zwarte frames, ~10 kB PNG; dat is geen bug in de widget)
- `/tmp/key.sh <key> [n]` — toetsinjectie via dotool (`esc`, `up`, `down`, `left`,
  `right`, `enter`)
- Herstarten na QML-wijzigingen: `systemctl --user restart plasma-plasmashell.service`

## Sessie hervatten
CLI: `goose session -r --name "Plasma Bigscreen widget: zoek + live tv"`
Desktop: Session History → "Plasma Bigscreen widget: zoek + live tv" → Resume.

Volledige transcriptie: `plasma-bigscreen-sessie-20261203_2.md` (zelfde map).

---

## Sessie 2026-12-05 — focus- en controllerfix (goose)

### 1. Controller deed niets meer (o.a. VacuumTube)
`plasma-bigscreen-envmanager` genereert bij elke login `~/.config/plasma-bigscreen/kwinrc`
(dat is een XDG_CONFIG_DIRS-map, entries zijn `[$i]` = immutable) met
`gamecontrollerEnabled[$i]=false`. Dat is de KWin-plugin `gamecontroller.so`; in 6.7.5 zit
controllerafhandeling in KWin, niet meer in de bigscreen-shell zelf. Dus geen enkele gamepad.

Fix: `~/.local/bin/plasma-bigscreen-envmanager` (user-wrapper, staat vóór `/usr/bin/...`
in PATH) draait de echte envmanager en zet daarna `gamecontrollerEnabled[$i]=true`.
Bewezen na reboot: `supportInformation` → *Loaded Plugins* bevat `gamecontroller`,
`grep -c gamecontroller /proc/$(pidof kwin_wayland)/maps` = 4.

### 2. "Typen opent zoeken" én "in VTM-loginveld niets kunnen typen" = één oorzaak
Het user-KWin-script `~/.local/share/kwin/scripts/fullscreen-apps-bigscreen` hing
`workspace.windowActivated` aan `restoreShellFocus()`, en `anyAppVisible()` filterde op
`w.visible && !w.hidden`. Voor een fullscreen app op de screencast-output gaf dat false,
dus bij ELKE activatie sprong de focus direct terug naar plasmashell. Gevolg: geen enkele
app kon focus houden → alle toetsen gingen naar de shell (zoekoverlay), dus ook niets in
het VTM-loginveld. Met `kdotool getactivewindow` zichtbaar gemaakt: actief venster was
plasmashell terwijl VacuumTube fullscreen speelde.

Fix (in dat script): `anyAppVisible()` negeert visible/hidden en slaat plasmashell over;
de `windowActivated`-hook is verwijderd (alleen `windowRemoved` blijft).
Bewezen: VacuumTube/chromium blijft actief (ook 6 s later), typen werkt in YouTube TV-zoek,
in het KWallet-veld en in het VTM-GO e-mailveld; homescreen heeft nog steeds type-to-search.

Defensief ook in `main.qml` van de homescreen-override: `Keys.onPressed` doet niets meer
als `!root.Window.active`.

### 3. Hulpjes & lessen
- `dnf install kdotool`: `kdotool search --name ""`, `getactivewindow`, `getwindowname`,
  `windowactivate` — beste manier om focus te debuggen.
- Toetsinjectie: `printf "typedelay 150\ntype abc\n" | sudo dotool`. Let op: dotool typt
  US-layout, op een AZERTY-remote komen tekens dus anders uit (testartefact, geen bug).
- Screenshot: `WAYLAND_DISPLAY=wayland-0 QT_QPA_PLATFORM=wayland spectacle -b -f -n -o x.png`.
  ~10 kB PNG = TV in standby (egale frames), geen widget-probleem.
- **NOOIT** `systemctl --user restart plasma-kwin_wayland.service`: de service erft
  `WAYLAND_DISPLAY=wayland-0`, KWin start dan genesteld ("automatically choosing Wayland"),
  Kan geen DRM krijgen en de sessie is stuk. Alleen rebooten — autologin staat in
  `/etc/plasmalogin.conf` (User=<user>, plasma-bigscreen-wayland.desktop).
- KWallet vraagt om het wallet-wachtwoord zodra Chromium iets wil opslaan; dat venster
  komt ook op de TV en blokkeert de app tot het weggeklikt is. Openstaand punt.

### Back-ups van vandaag
- `~/.config/plasma-bigscreen/kwinrc.bak-manual`
- `.../bigscreen.homescreen/contents/ui/main.qml.bak-gate`
- `.../kwin/scripts/fullscreen-apps-bigscreen/contents/code/main.js.bak-focus`
- `~/.config/kwinrc` is aangepast (SeparateScreenFocus=false, ActiveMouseScreen=true,
  FocusStealingPreventionLevel=0) — hielp niet voor het focusprobleem, is onschadelijk.

### 4. Live-tv-links en VacuumTube-deeplinks (sessie 2026-12-05, later die avond)
**Live-zenders:** de oude paden waren 404's binnen de SPA ("Deze pagina lijkt verloren").
`LiveOverlay.qml` (backup: `LiveOverlay.qml.bak-urls`) heeft nu geverifieerde URL's:
- VRT 1 `https://www.vrt.be/vrtmax/livestream/video/vrt1/`
- VRT CANVAS `.../livestream/video/vrt-canvas/`
- Ketnet `.../livestream/video/ketnet/`, Ketnet JR `.../livestream/video/ketnet-jr/`
- Sporza `https://sporza.be/nl/live/`
- VTM 1-4 `https://vtm.be/vtmgo/live-kijken/vtm{,2,3,4}` (2-4 vragen VTM-GO-login)
- Play `https://www.play.tv/live-kijken/play` (niet de overzichtspagina)
- Red Bull TV `https://www.redbull.com/int-en/tv`, PBS `https://www.pbs.org/livestream/`
- WTV ongewijzigd; **VRT NWS is verwijderd**: VRT MAX heeft daar geen livestream-pad voor
  (alleen vrt1, vrt-canvas, ketnet, ketnet-jr). Radio/TV-gids bevestigt dit.

**VacuumTube-deeplink:** `webapp-open` herschreef YouTube-links naar
`https://www.youtube.com/tv#/watch?v=<id>`. Dat negeert VacuumTube (startpagina of een
willekeurige video). Bewezen met `https://www.youtube.com/watch?v=qb2ngsLuFd8` →
Iron Man-trailer speelde; met de `/tv#/watch`-vorm niet. Fix: gewone watch-URL doorgeven
(alleen `youtu.be/<id>` wordt omgezet). Backups: `webapp-open.bak-vt`, `.bak-vt2`.
Tweede oorzaak: VacuumTube is single-instance; een tweede `flatpak run` met URL-argument
opent gewoon de bestaande instantie. `webapp-open` killt nu eerst een draaiende instantie.
Getest via het script zelf: `webapp-open ...watch?v=-YEo4K3UcRk` → juiste video.

**Valvallen voor testen op afstand:** VacuumTube start alleen mét `DISPLAY=:0` én
`XAUTHORITY=/run/user/1000/xauth_*` (anders geen X11-venster) en doet er ~50 s over.

### 5. "Verder kijken" uitgebreid met VacuumTube (sessie 2026-12-05)
Alleen video's die **op deze machine** via `webapp-open` in VacuumTube geopend zijn.
VacuumTube hervat zelf de positie bij dezelfde link, dus een URL volstaat; er is geen
percentage, dus `pct: 0` en geen voortgangsbalkje (bewust).

- **`~/.local/bin/vt-history`** (nieuw, python3): `add <url>` schrijft
  `~/.local/share/verderkijken/vacuumtube.json` (max 60, recentste eerst, dedupe op id)
  met titel/kanaal via YouTube-oEmbed (geen API-key) en poster
  `https://i.ytimg.com/vi/<id>/hqdefault.jpg`. `list` print de JSON.
- **`webapp-open`**: roept vóór het starten `vt-history add "$vurl"` aan (achtergrond),
  dus elke VacuumTube-start wordt onthouden. Backup: `webapp-open.bak-vt3`.
- **`verderkijken-json`**: nieuwe bron `build_youtube_items()` → kaarten met
  `source: "VacuumTube"`, `cmd: webapp-open <watch-url>`. Backup: `.bak-yt`.
  De rij sorteert op `lastWatched`, dus verse video's staan vooraan (max 4 per bron).

Getest: helper → data → rij toont de kaart (Iron Man) als eerste → klik op de kaart →
VacuumTube opent en speelt de juiste video.

Video's die je binnen de YouTube-webapp zelf aanklikt komen er nu ook in: `vt-history sync`
leest de Chromium-history van het webapp-profiel (laatste 72 uur) en vult de lijst aan;
`verderkijken-json` roept die sync aan vóór het lezen. Verder kijken ververst bovendien
automatisch zodra de rij focus krijgt (max. 1x per minuut).

## 6 december 2026 - native VacuumTube verwijderd

- `flatpak uninstall rocks.shy.VacuumTube` (systeeminstallatie, via sudo). De app is nergens
  meer te starten; de naam VacuumTube komt niet meer voor in de UI.
- Favoriet "YouTube" blijft staan: `~/.local/share/applications/rocks.shy.VacuumTube.desktop`
  is nu een zelfstandig desktop-bestand (geen `X-Flatpak` meer) met
  `Exec=~/.local/bin/webapp-open https://www.youtube.com/tv`, `StartupWMClass=webapp-youtube-tv`.
- Icoon gered vóór de uninstall: `~/.local/share/icons/hicolor/scalable/apps/youtube-tv.svg`
  (+ 128x128 png), zodat de tegel niet in een generiek icoon verandert.
- `~/.config/bigscreen-favs` [Favs][0] bijgewerkt: name=YouTube, icon=youtube-tv,
  entryPath=webapp-open (stond nog op `flatpak run ... startvacuumtube`).
- Getest: tegel in Favorieten -> Enter -> Chromium met `--app=https://www.youtube.com/tv`,
  TV user-agent, profiel `~/.local/share/webapps/youtube` en de Leanback-UI.
- Appdata `~/.var/app/rocks.shy.VacuumTube` (73 MB) is blijven staan voor het geval je
  nog iets terug wil; vrij op te ruimen met `rm -rf`.

## 6 december 2026 - zoeken- en live-tv-knop gerepareerd

Bij het terugzetten van `HomeScreen.qml` naar de stock-versie waren de twee doorgeeflijnen
naar `main.qml` verdwenen: `HomeHeader` zendt `searchRequested` / `liveTvRequested` uit,
maar niemand koppelde die aan de signalen van de HomeScreen, dus `main.qml` opende de
overlays nooit. In het `HomeHeader`-blok van `HomeScreen.qml` staat nu:

    onLiveTvRequested: root.liveTvRequested()
    onSearchRequested: root.searchRequested()
    downTarget: launcher

Die laatste zorgt dat 'omlaag' vanuit de header-bolletjes terug de launcher in gaat
(daarvoor deed die knop niets). Getest: pijl omhoog -> zoekbolletje -> Enter geeft de
zoekoverlay, pijl rechts + Enter geeft de Live tv-zenderkiezer, Esc sluit beide en zet
de focus terug op Verder kijken. Backup: `HomeScreen.qml.bak-header`.

## 6 december 2026 - Nieuw-kaarten openen nu de juiste pagina

Voorheen opende een kaart in "Nieuw" altijd de startpagina van de app (VRT MAX,
VTM GO, Play). Nu wordt per programma een diepe link bepaald in `nieuw-json`:

- **VTM GO**: catalogus van alle programma's (slug + uuid) uit
  `https://www.vtmgo.be/vtmgo/storefront/main` (bot-user-agent, ~446 programma's,
  cache `~/.cache/verderkijken/vtm-programs.json`, 12 uur) ->
  `https://www.vtmgo.be/vtmgo/<slug>~<uuid>`. Bij geen exacte match wordt er
  fuzzy (difflib, cutoff 0.9) gezocht.
- **VRT MAX**: geen leesbare programma-URL's (de A-Z-slug klopt lang niet altijd,
  bv. `de-slimste-mens-ter-wereld` bestaat niet). Daarom
  `https://www.vrt.be/vrtmax/zoeken/?q=<naam>`: het zoekveld staat dan al ingevuld
  en de resultaten staan meteen op het scherm.
- **Play**: catalogus uit de sitemap (`sitemap.xml` + 10 pagina's, ~1,1 MB,
  cache `~/.cache/verderkijken/play-programs.json`, 12 uur) ->
  rechtstreekse afleveringslink
  `https://www.play.tv/video/<slug>/<slug>-s<seizoen>/<slug>-s<seizoen>-aflevering-<nr>`.
- Geen match -> gewoon de oude startpagina (bv. "The Paddock Podcast", een
  TVmaze-vermelding die niet op Play bestaat).

Slugs worden genormaliseerd (`&` zowel als " en " als weggelaten, accenten weg).
Getest: VTM-link opende "De Mutti's" programmapagina in Chromium, VRT-link opende
de zoekresultaten voor "SPLIT". Backup: `nieuw-json.bak-deeplinks` /
`nieuw-json.bak-playcat`.

## 6 december 2026 - VRT MAX-kaarten openen de aflevering zelf

VRT MAX heeft geen publieke API en serveert alleen een SPA-shell, dus je kunt een
programma-URL niet goedkoop controleren. Daarom wordt de URL één keer per
programma bepaald met een headless Chromium en daarna uit de cache gelezen
(`~/.cache/verderkijken/vrt-programs.json`).

URL-vormen (aangeleverd door de gebruiker):

    programma : https://www.vrt.be/vrtmax/a-z/<programmaslug>/
    aflevering: https://www.vrt.be/vrtmax/a-z/<programmaslug>/<seizoen>/<afleveringsslug>-s<seizoen>a<aflevering>/

Twee verschillende slugs: de programmaslug laat punten weg
(`F.C. De Kampioenen` -> `fc-de-kampioenen`), de afleveringsslug maakt van elk
teken een streepje zonder samen te voegen (`f-c--de-kampioenen`). Beide worden
geprobeerd, met en zonder "&"->"en", eerst de aflevering en dan de programmapagina.
Bestaat geen van beide -> de zoekpagina met `?q=` (werkt altijd).

Alleen de systemd-verversing doet die controle (`Environment=NIEUW_RESOLVE=1` in
`verderkijken-refresh.service`, 4 controles parallel); de widget zelf leest de
cache en blijft dus snel (13 s). Resultaat bij de eerste run: 9 van de 12
VRT-kaarten kregen een afleveringslink, 3 vallen terug op de zoekpagina (o.a.
"EERLIJK!?" staat niet in de VRT A-Z). Backups: `nieuw-json.bak-vrtepisode`,
`.bak-vrtcache`, `verderkijken-refresh.service.bak-resolve`.

## 6 december 2026 - Vlaamse zender-apps in "Verder kijken"

Zelfde idee als bij YouTube (`vt-history`), maar dan voor de webapps van de
zenders: `verderkijken-json` leest de **Chromium-geschiedenis** (titel + URL, dus
geen extra API's nodig) en haalt daar de bekeken afleveringen uit.

- Alleen echte kijk-pagina's tellen mee (`WATCH_PATTERNS`):
  - VTM GO  `vtmgo.be/vtmgo/afspelen/<uuid>`
  - VRT MAX `vrt.be/vrtmax/a-z/<programma>/<seizoen>/<aflevering>/`
  - Play    `play.tv/video/<programma>/<programma>-sX/<programma>-sX-aflevering-N`
  Startpagina's, zoekresultaten, login-URL's en live-streams vallen af.
- Per programma één kaart (alleen de laatst bekeken aflevering), en **maximaal
  2 programma's per app** (`VERDERKIJKEN_WEB_PER_APP`, standaard 2) - anders
  wordt de rij één lange zenderlijst.
- Kijkvenster: 72 uur (`VERDERKIJKEN_WEB_HOURS`), `VERDERKIJKEN_WEB=0` zet de
  hele bron uit.
- Poster: eerst `og:image` van de pagina (werkt bij Play), anders TVmaze
  (`api.tvmaze.com/search/shows`, gratis, cache
  `~/.cache/verderkijken/tv-images.json`), anders de app-favicon.
- `episode_label()` herkent nu ook het VTM-formaat `S2 A14` en `-s2a14`.

Resultaat in de rij: "Gover zoekt Vrienden S01E02" en "Community S02E14" (VTM GO)
met echte posters. `VERDERKIJKEN_LIMIT` staat op 16 zodat Stremio (4),
YouTube (4
VacuumTube-kaarten) en de zender-apps samen in de rij passen.
Backup: `verderkijken-json.bak-webhistory`.

### Aanvulling: afleveringslabels

`episode_label()` kent nu ook het Play-formaat (`...-s4/...-aflevering-5`) en
`episode_label(url, titel)` krijgt de URL eerst: de VRT-titel zegt
"FC De Kampioenen - 6 (14)" (aflevering 6 van seizoen 14), terwijl de URL
`...-s14a6` ondubbelzinnig is. Getest met de drie zenders:

    Play     Over De Oceaan       S04E05  (og:image van Play zelf)
    VRT MAX  FC De Kampioenen     S14E06  (TVmaze-poster)
    VTM GO   Gover zoekt Vrienden S01E02  (TVmaze-poster)
    VTM GO   Community            S02E14

Backup: `verderkijken-json.bak-labels`.

## 6 december 2026 - afronding: dubbele titels en KWallet

**Dubbele titels** - `verderkijken-json` voegt kaarten met dezelfde titel uit
verschillende bronnen samen (normalisatie: kleine letters, accenten en
leestekens weg, lidwoord "de/het/the/a" eraf). De kaart van de **laatst bekeken
bron** blijft staan; bij gelijke tijd wint de bron met voortgang (Stremio).
Zo krijg je niet twee keer "Community" als je hem zowel in Stremio als op
VTM GO hebt.

**KWallet** - Chromium start nu met `--password-store=basic`:
- in `webapp-open` via `PW_FLAG` (YouTube-webapp én de gewone webapp-vensters);
- in de drie PWA-desktopbestanden (`chrome-*-Default.desktop`).

Daarmee komt er geen KWallet-dialoog meer over de webapp heen. Let op: dit gaat
alleen over de *opgeslagen wachtwoorden*; je bestaande logins (cookies) blijven
gewoon werken. Een Chromium dat al liep, gebruikt de oude instelling tot het
herstart.

Backups: `verderkijken-json.bak-dedupe`, `webapp-open.bak-pwstore`,
`chrome-*.desktop.bak-pwstore`.


## 6 december 2026 - radio: eigen zenderkiezer met rechtstreekse streams

**Knop** - In de header staat nu tussen *Live tv* en *Favorieten* een
**Radio**-indicator (`indicators/Radio.qml`, `radio-symbolic`). Die opent
`live/RadioOverlay.qml`: 16 Vlaamse zenders in een 4x4-raster, dezelfde
tegelstijl als de Live tv-kiezer (pijltjes + Enter, Escape sluit).

**Waarom niet belgie.fm** - Dat was de eerste poging (één knop die
<https://www.belgie.fm/> opent), maar die pagina staat vol advertenties; met een
adblocker valt dat niet op. Daarom toch een eigen kiezer, maar dan met de
*rechtstreekse audiostreams* in plaats van de websites van de omroepen.

**Streams** (alle 16 getest, HTTP 200/206 `audio/mpeg`):

- VRT: `https://icecast.vrtcdn.be/<naam>-high.mp3`
  (radio1, ra2vlb = Radio 2 Vlaams-Brabant, klara, stubru, mnm, ketnetradio,
  radio1_classics, klaracontinuo, stubru_tijdloze).
  De lijst met alle VRT-streams staat op
  <https://www.vrt.be/nl/ons-aanbod/streamingslinks-radio>.
  *VRT NWS is weggelaten*: `vrtnws-high.mp3` verwijst naar een vaste nieuwsnip,
  geen live stream.
- DPG: `https://streams.radio.dpgmedia.cloud/redirect/<zender>/mp3`
  (qmusic_be, joe_fm, willy_be) en Nostalgie via
  `https://playerservices.streamtheworld.com/api/livestream-redirect/NOSTALGIEWHATAFEELING.mp3`.
- TOPradio `https://str.topradio.be/topradio.mp3`, Club FM
  `https://www.clubfmserver.be/radioclubfm.mp3`, VBRO
  `https://streams.radiohuis.com/vbro` (de oude `stream.vbro.be:9100` is enkel
  http en werkt niet in een https-context).

**Speler** - `~/.local/share/verderkijken/radio-player.html`: lokale,
zelfstandige spelerpagina (geen externe requests, dus geen advertenties en geen
login). Grote zendernaam met eigen kleur, LIVE-badge, play/pauze, volume,
zenderpillen. Toetsen: `<-`/`->` zender, `^`/`v` volume, spatie play/pauze,
`m` mute, `esc` sluit het venster (`window.close()`).

**Starten** - `~/.local/bin/radio-open <id>` doet het echte werk: eerst
`pkill -f 'webapps/radi[o]'` (anders spelen twee streams door elkaar), dan
Chromium met een *eigen* profiel `~/.local/share/webapps/radio`,
`--autoplay-policy=no-user-gesture-required` (nodig: autoplay zonder klik),
`--ozone-platform=wayland`, `--start-fullscreen --class=webapp-radio`.

De QML roept alleen `radio-open <id>` aan. Reden: de `executable`-engine van
Plasma5Support splitst het commando als argumentenlijst - `$HOME`, `;` en
pipes werken daar niet, en met een eigen script houden we alle quoting buiten
QML. (Zonder `--ozone-platform=wayland` start Chromium via XWayland en klaagt
het over een ontbrekende X-server.)

Backups: `RadioOverlay.qml.bak-belgiefm`, `main.qml.bak-belgiefm`.

## 6 december 2026 - gratis streamingdiensten (sectie "Gratis streaming")

Negen gratis diensten die in België werken, toegevoegd in dezelfde stijl als de
bestaande Favorieten (VRT MAX, VTM GO, Play, PBS, Red Bull TV, YouTube).

**Waar** - Nieuwe sectie `Gratis streaming` in
`launcher/LauncherHome.qml`, tussen *Favorites* en *Recent*. Het is exact
dezelfde `DelegateListView` als de andere rijen: horizontaal scrollende
tegelrij, `Kirigami.Heading` van 32 px, `IconDelegate`-tegels, dezelfde
pijl-navigatie (links/rechts binnen de rij, omhoog naar Favorieten, omlaag naar
Recent) en dezelfde `launcherHomeColumn.currentSection`-scrollanimatie. De
bestaande rijen (Verder kijken, Nieuw, Favorites, Recent, Applications, Games)
zijn inhoudelijk niet gewijzigd; alleen `favAppsView.navigationDown` en
`recentView.navigationUp` wijzen nu langs de nieuwe rij.

**Lanceermethode** - Nieuwe tegelcomponent
`launcher/delegates/StreamingDelegate.qml` (subclass van `IconDelegate`) roept
net als `FavDelegate` `Plasmoid.applicationListModel.runApplication(storageId)`
aan, met `showAppLaunchScreen()` en `maximizeApplication()` als de app al
draait. Er is dus geen tweede lanceerpad: de tegels gebruiken dezelfde
KService/app-lijst als de Favorieten en de Applications-sectie.

**Native vs. webapp**

| Dienst | Vorm | Entry |
|---|---|---|
| Plex | **native** | flatpak `tv.plex.PlexHTPC` (Plex HTPC, TV-client met afstandsbediening) |
| ARTE | webapp | `WebApp-ARTE.desktop` -> `webapp-open https://www.arte.tv/en/` |
| RTBF Auvio | webapp | `WebApp-RTBFAuvio.desktop` -> `https://auvio.rtbf.be/` |
| Rakuten TV Free | webapp | `WebApp-RakutenTVFree.desktop` -> `https://www.rakuten.tv/be/gardens/free` |
| wedotv | webapp | `WebApp-wedotv.desktop` -> `https://www.wedotv.com/` |
| NASA+ | webapp | `WebApp-NASAPlus.desktop` -> `https://plus.nasa.gov/` |
| Internet Archive | webapp | `WebApp-InternetArchive.desktop` -> `https://archive.org/details/movies` |
| Filmzie | webapp | `WebApp-Filmzie.desktop` -> `https://filmzie.com/` |
| Rakuten Viki | webapp | `WebApp-RakutenViki.desktop` -> `https://www.viki.com/` |

Alleen voor Plex bestaat er een echte Linux-TV-app (Flathub, geïnstalleerd als
user-flatpak). Voor ARTE, Auvio, Rakuten TV, wedotv, NASA+, Archive.org, Filmzie
en Viki is er geen native Linux-client; die lopen via `webapp-open` (zelfde
Chromium, zelfde profiel `Default`, `--app` + `--start-fullscreen` +
`--password-store=basic`). De webapps komen daardoor ook in *Applications* en
*Recent* terecht en delen de login/geschiedenis met de gewone browser.

**Iconen** - `~/.local/share/icons/hicolor/{512x512,128x128}/apps/webapp-*.png`,
gemaakt van de officiële logo's (Wikimedia/officiële perskit) op een
merkkleurige afgeronde tegel; filmzie/archive.org in hun eigen zwart-wit huisstijl.
Plex gebruikt het icoon uit de flatpak (`tv.plex.PlexHTPC`).

**Live-badge** - Diensten met live kanalen (Plex, RTBF Auvio, Rakuten TV Free,
wedotv, NASA+) hebben een rode `LIVE`-badge rechtsboven de tegel; ARTE, Archive.org,
Filmzie en Viki zijn zuiver on-demand en hebben er geen.

**Live tv-kiezer** - In `live/LiveOverlay.qml` staan na PBS vijf extra zenders:
Plex (`watch.plex.tv/live-tv`), RTBF Auvio (`auvio.rtbf.be/direct`), Rakuten TV
Free (`rakuten.tv/be/live`), wedotv (`wedotv.com`) en NASA+ (`nasa.gov/live`).
Backup van vóór de wijziging: `LiveOverlay.qml.bak-streaming`.

**Backups** - `LauncherHome.qml.bak-streaming`, `LiveOverlay.qml.bak-streaming`.
Nieuw bestand: `launcher/delegates/StreamingDelegate.qml` (geen origineel).

**Nog te controleren op de tv** - Zichtbaarheid van de nieuwe sectie na
`systemctl --user restart plasma-plasmashell.service`, en of de LIVE-badge niet
over de titel valt. De Plex HTPC-start moet nog een keer met de afstandsbediening
getest worden (eerste start vraagt login/plex.tv/link).
### Aanvulling na testen op de tv

- Sectie verschijnt correct tussen *Favorieten* en *Recent*; alle 9 tegels
  renderen met logo, titel en (waar van toepassing) rode LIVE-badge.
- `Plasmoid.applicationListModel.runApplication()` werkt voor de nieuwe
  storageId's: tegel *Internet Archive* -> Enter opende Chromium fullscreen op
  `archive.org/details/movies` (zelfde venster/profiel als de andere webapps).
- Plasmashell **herlaadt QML automatisch** zodra een bestand in de plasmoid
  wijzigt (de fouten van de eerste versie verschenen in het journaal zonder
  restart). Een restart is dus alleen nodig om zeker te zijn.
- Eerste versie gaf `LauncherHome.qml:191: Unable to assign [undefined] to
  QString` bij het aanmaken van de delegates; opgelost met
  `text: model.name || ""` (idem voor `iconName`/`appId`, en
  `live: model.live === true`). Geen meldingen meer in het journaal.
- Voor het lijnen is `qt6-qtdeclarative-devel` geïnstalleerd (levert
  `qmllint-qt6`; die zat niet op de machine). Dat bracht qt6 van 6.11.2-2 naar
  -3; plasmashell draait daar zonder problemen op.


## 6 december 2026 - visualisaties in de radiospeler (WMP-stijl)

Vier presets in de geest van Windows Media Player, in `radio-player.html`:

| toets | preset | wat je ziet |
|---|---|---|
| 1 | **Alchemy** | wentelende inktblobs, spiegelbeeldig, ring die op de bas ademt |
| 2 | **Battery** | segmenten die als accucellen omhoog lopen (groen -> geel -> rood) |
| 3 | **Bars and Waves** | spectrumbalken met een golfvormlijn erdoor |
| 4 | **Plenoptic** | uitdijende rimpels + radiale stralen vanuit de disc |

`v` (of klikken op de modusnaam rechtsboven) wisselt van preset. De cijfers
werken op `e.code`, niet op `e.key`: op een Belgisch azerty-toetsenbord geeft de
cijferrij `&`, `é`, `"`, `'` in plaats van 1-4.

**Echte audio-analyse** - Alle 16 streams sturen `Access-Control-Allow-Origin`
(`*` of `null`). Daardoor kan de pagina `audio.crossOrigin = "anonymous"` zetten
en via `createMediaElementSource` + `AnalyserNode` de echte frequenties en
golfvorm gebruiken - geen nep-animatie.

Twee vangnetten:
- Zonder CORS gebruikt de pagina gesynthetiseerde data (ziet er hetzelfde uit,
  reageert alleen niet op de muziek).
- Een eenmaal gemaakte audio-graph kun je niet meer ongedaan maken; kies je een
  zender zonder CORS terwijl de graph al bestaat, dan herlaadt de pagina met
  `#<zender>&plain` en speelt de stream zonder analyse. Zo blijft er altijd
  geluid.

**Zuinig** - canvas op 62% resolutie (wordt opgeschaald, oogt meteen wat zachter),
30 fps, en niets tekenen als het venster verborgen is. Gemeten op de testmachine:
~73% van één core voor de hele radiospeler.

**Leesbaarheid** - De zendernaam, ondertitel en LIVE-badge krijgen een donkere
radiale scrim plus tekstschaduw, zodat ze boven de effecten leesbaar blijven. De
disc is half transparant (52%) zodat de visualisatie erdoorheen komt.


## 6 december 2026 - radio in het zijmenu, zenderlogo's en twee extra visualisaties

### 1. Radio in het linker zijmenu (home-overlay)

Tot nu toe stond Radio alleen in de bovenste indicatorrij. Nu staat het ook in
het zijmenu van de overlay (Meta+O / Meta+D), direct onder **Live tv**:

- `homeoverlay/MainColumn.qml` - nieuwe `radioRequested()`-signal en een
  `Bigscreen.ButtonDelegate` met `radio-symbolic` tussen *Live tv* en *Tasks*.
  De focusketen is mee aangepast: `Search -> Live tv -> Radio -> Tasks/Controller`,
  dus met alleen pijltjes + Enter bereikbaar.
- `homeoverlay/HomeOverlayWindow.qml` - `signal radioRequested()` plus
  doorgeven vanuit `MainColumn` (en daarna `hideOverlay()`).
- `main.qml` - `onRadioRequested: radioOverlay.showOverlay()`.

Backups: `MainColumn.qml.bak-radio`, `HomeOverlayWindow.qml.bak-radio`,
`main.qml.bak-sidebarradio`.

### 2. Zenderlogo's in de radiospeler

De officiele logo's bleken niet betrouwbaar op te halen (VRT MAX serveert enkel
een SPA-shell, willy.be is een geparkeerd domein, Wikimedia heeft maar de helft
en in verschillende jaargangen). Daarom staat er een eigen, consistente set in
`~/.local/share/verderkijken/radio-logos/<id>.svg`: een ronde badge in de
huisstijlkleur met een typografisch woordmerk (Qmusic = grote Q, StuBru =
lowercase, Willy = zwart met wijde letterafstand, Radio 1 = "RADIO 1", ...).

- Het logo staat groot in een cirkel in het midden (verving de initialen).
- Elk zendertje in het strakke pillen-menu heeft nu een mini-logo (19 px).
- De pillen zijn iets compacter gemaakt zodat alle 16 zenders in twee rijen
  passen (het menu blijft een lijst, geen tegels).

### 3. Twee extra visualisaties

De presets zijn nu 1-6 (voorheen 1-4), `v` blijft erdoor fietsen:

| toets | preset |
|---|---|
| 1 | Alchemy |
| 2 | Battery |
| 3 | Bars and Waves |
| 4 | Plenoptic |
| 5 | **Geblurde achtergrond** - het logo groot en wazig (blur 64 px) achter de
       gecentreerde cirkel, met een langzame drift en een kleurzweem in de
       zendertint (nodig voor bijna-zwarte zenders zoals StuBru en Willy) |
| 6 | **Uit** - rustige, statische weergave (alleen de kleurgloed) |

De keuze wordt onthouden in `localStorage` (`radio.viz`) en is getest over een
herstart van het venster heen. Werkt omdat de speler altijd met hetzelfde
Chromium-profiel (`webapps/radio`) draait.

In stand 5 en 6 tekent de canvas niets: de renderlus slaat het tekenwerk over,
dus dat is meteen ook de zuinigste stand.

## 6 december 2026 - geheugen: één tv-app tegelijk

**Probleem** - Alle webapps (VRT MAX, VTM GO, Play, PBS, Red Bull, WTV, YouTube
en de negen nieuwe streamingdiensten) draaien in hetzelfde Chromium-profiel.
Elk venster is een eigen renderer die blijft doorwerken en geheugen vasthoudt,
ook als je het niet meer ziet: vijf apps open = vijf renderers + GPU + utility-
processen. Plex HTPC (~180 MB) bleef daar bovenop ook staan.

**Oplossing** - Drie nieuwe hulpjes in `~/.local/bin`:

| Script | Rol |
|---|---|
| `tvapp-lib.sh` | classificatie van vensters (webapp-recognitie) |
| `tvapp-close-others` | sluit alle tv-vensters behalve het radiovenster en gewone browservensters |
| `tvapp-focus` | haalt een al open app naar voren i.p.v. een tweede venster |

Classificatie op de KWin-class: `chrome-*-Default` (webapp/PWA), `webapp-*` /
`WebApp-*` (expliciete `--class` van Play/Red Bull/WTV), `Plex HTPC`. Een gewoon
browservenster heeft een lege class en blijft dus altijd staan; het
radiovenster (`*radio-player.html*`) wordt nooit gesloten.

**Waar het ingehaakt is**

- `webapp-open` (YouTube + de negen nieuwe diensten + alles uit "Nieuw"/"Verder
  kijken"): eerst `tvapp-focus`, dan `tvapp-close-others`. Diepe links (query/
  hash of pad > 1 segment, dus een aflevering) worden nooit "gefocust" maar
  echt geopend.
- De bestaande lanceerders (VRT MAX, VTM GO, PBS, Play GO, Red Bull TV, WTV):
  `Exec=sh -c "tvapp-close-others; exec <origineel>"` (backups `.bak-tvapp`).
- `plex-htpc` (nieuw) + `~/.local/share/applications/tv.plex.PlexHTPC.desktop`
  dat het flatpak-desktopbestand *overschrijft* (zelfde storageId, dus de tegel
  in "Gratis streaming" blijft werken): sluit de rest, haalt een draaiende
  instantie naar voren, en zet `DISPLAY`/`XAUTHORITY` omdat de flatpak alleen
  de x11-socket heeft (zonder DISPLAY: `Aborted (core dumped)`).
- `radio-open`: `tvapp-close-others` na de `pkill`, zodat een open video-app
  dichtgaat als je radio start (radiovenster zelf wordt overgeslagen).

**Chromium-vlaggen** (in `webapp-open`): `--renderer-process-limit=3
--process-per-site` bovenop de bestaande `--password-store=basic`. Het aantal
renderers per app blijft daarmee klein.

**Gemeten (PSS, niet RSS)**

| Situatie | Geheugen |
|---|---|
| Plex HTPC open | ~180 MB (1 proces) |
| één webapp open (ARTE) | ~415 MB (13 processen) |
| radiospeler, vers gestart | ~203 MB (1 proces) |
| radiospeler na veel herstarts (oud) | ~618 MB (12 processen) |

**Getest** - ARTE open -> Plex starten: ARTE dicht, Plex open. Plex open ->
ARTE starten: Plex dicht. Red Bull TV open -> NASA+ starten: Red Bull dicht.
Tegel twee keer indrukken: 83 ms, geen nieuw proces (alleen naar voren halen).
Radio starten met ARTE open: ARTE dicht, radio speelt. Radiovenster blijft in
alle gevallen staan. De PWA's (VRT MAX) vallen onder dezelfde regel.

**Backups** - `webapp-open.bak-tvapp`, `radio-open.bak-tvapp`,
`*.desktop.bak-tvapp` (zes stuks), `LiveOverlay.qml.bak-streaming`.

**Niet meegenomen** - Stremio en Kodi zijn native spelers met een eigen
class; die blijven draaien als je een webapp opent. Wil je dat ook, dan is dat
dezelfde twee regels in `tvapp-lib.sh` + een wrapper per app.


## 6 december 2026 - geen pauzeknop meer, wel titel en artiest

### Pauzeren kan niet meer

De play/pauze-knop is weg (ook de disc is niet meer klikbaar en spatie doet
niets meer), want een radiostream hoort gewoon te blijven lopen. Wat er nu nog
staat: vorige/volgende zender, volume en de teller.

Waarom hij soms vanzelf op pauze ging: een media-toets of een verdwaalde
spatie/disc-klik. Drie vangnetten:

- `keepPlaying()` - een `pause`-event dat we niet zelf veroorzaakten wordt na
  400 ms automatisch hervat (`switching`-vlag voorkomt dat dit bij het wisselen
  van zender tegenwerkt).
- `navigator.mediaSession` handlers voor `pause`/`stop` zijn no-ops, `play`
  hervat - dus de afstandsbediening kan de radio niet stilzetten.
- De status "Gepauzeerd" bestaat niet meer in de UI.

### Titel en artiest

De browser mag zelf geen `Icy-MetaData`-header sturen (CORS-preflight faalt bij
de meeste streamhosts), daarom leest een klein hulpje het op de box:

- `~/.local/bin/nowplaying.py` - leest `nowplaying.state` (welke zender speelt),
  haalt de `StreamTitle` uit de ICY-stream en schrijft
  `~/.local/share/verderkijken/nowplaying.js` met
  `window.__RADIO_NP = {id, text, ts}`. Loopt als
  `radio-nowplaying.service` (systemd --user; leeslus elke 2 s, leesronde
  tot 26 s).
- `~/.local/bin/radio-open` schrijft de gekozen zender in
  `nowplaying.state`.
- `radio-player.html` pollt `nowplaying.js` elke 5 s met een `<script>`-tag
  (dat werkt op een `file://`-pagina, in tegenstelling tot `fetch`) en toont
  "Artiest - Titel" in een donkere pill onder de zender van de ondertitel.
  Artiest staat vet, titel lichter.

Beperking (opgelost op 6 december, zie de laatste sectie): toen leek het of de
VRT-streams alleen de zendernaam in `StreamTitle` zetten. Ze doen dat wel, maar
afwisselend met de echte titel; met een langere leesronde komt die er wel uit.

Backups: `radio-open.bak-nowplaying`.

## 6 december 2026 - VRT-titels toch gevonden + titel rechts van de volumeschuif

**VRT now-playing werkt nu wel.** De VRT-streams (icecast -> quantumcast,
`icy-metaint` 8192) sturen in `StreamTitle` om de beurt de zendernaam, soms een
slogan en dan de echte titel. De oude lezer stopte bij het eerste blok en zag dus
alleen "VRT Radio 1". Nieuw:

- `~/.local/bin/nowplaying.py` leest nu tot 26 s door, negeert ruisblokken
  (zendernaam, "VRT ...", slogan als "Alles begint bij luisteren" of
  "MAKE LIFE SING", "De Tijdloze") en bewaart de laatste bruikbare titel.
- De laatst gevonden titel blijft 5 minuten staan (`KEEP_SECONDS`), want de
  metadatablokken komen maar om de paar seconden; de lus draait elke 2 s.
- Getest en bevestigd: Radio 1 (INXS - Beautiful girl, "Radio 1 - Alles begint
  bij luisteren" wordt genegeerd), Radio 2 (AXELLE RED feat. RENAUD), Klara
  (componist uitvoerder), Studio Brussel (PEARL JAM - Even flow), MNM
  (CLOUSEau - VANBINNEN), Ketnet Hits (USED & JUDITH - I FOUND YOU),
  Radio 1 Classics (ABBA - The day before you came), Klara Continuo, De Tijdloze
  (NICK CAVE & THE BAD SEEDS - The weeping song).
- Wat de VRT als "titel" geeft is soms een componist/uitvoerder zonder
  songnaam (Klara) - dat tonen we gewoon, het is de enige info in de stream.

**Titel ook rechts van de volumeschuif.** In `radio-player.html` staat de
now-playing-tekst nu op twee plaatsen:

- de bestaande donkere pill onder de ondertitel;
- nieuw `#npinline` in de footer, direct rechts van `#volpct` (voor de teller
  "n / 16"), zelfde opmaak: artiest vet, titel lichter, ellipsis bij lange
  titels, en `:empty { display: none }` zodat er niets staat als een zender
  geen titel geeft.

Beide plekken worden gevuld door één functie `fillNowPlaying(box, raw)` die de
`window.__RADIO_NP`-data uit `nowplaying.js` splitst op " - ".

Gewijzigde bestanden:

| Bestand | Wijziging |
|---|---|
| `~/.local/bin/nowplaying.py` | langere leesronde, ruisfilter, 5 min cache |
| `~/.local/share/verderkijken/radio-player.html` | `#npinline` + `fillNowPlaying()` |

Gecontroleerd met screenshots: Qmusic toont "ADELE — Skyfall" en Studio Brussel
"PEARL JAM — Even flow", zowel onder de zender als rechts van de volumeschuif.

Nadien op verzoek opgeschoond: de ondertitel ("VRT · alternatief") en de
now-playing-pill onder de zender zijn uit het midden verdwenen. Daar staat nu
enkel nog de grote zendernaam met de LIVE-badge; titel/artiest staat alleen nog
rechts van de volumeschuif (`#npinline`). CSS van de oude pill is mee verwijderd,
de markup-regels `#sub` en `#nowplaying` ook.

## Radio - spiekbriefje voor de volgende sessie

**Stand:** werkt en is afgetest op 6 december 2026 (05:50). Speler, zenderkiezer,
visualisaties en titel/artiest zijn allemaal in gebruik.

### Bestanden

| Bestand | Rol |
|---|---|
| `~/.local/share/verderkijken/radio-player.html` | de hele speler: 16 zenders, Web Audio-analyse, 6 visualisaties, logo's, now-playing-polling |
| `~/.local/bin/radio-open <id>` | start de speler in kiosk-Chromium met eigen profiel `~/.local/share/webapps/radio`; schrijft de zender in `nowplaying.state` |
| `~/.local/bin/nowplaying.py` | leest de ICY-metadata en schrijft `nowplaying.js` (`window.__RADIO_NP = {id, text, ts}`) |
| `~/.config/systemd/user/radio-nowplaying.service` | houdt `nowplaying.py --loop` draaiend (enabled + active) |
| `~/.local/share/verderkijken/nowplaying.state` | welke zender speelt (door `radio-open` geschreven) |
| `~/.local/share/verderkijken/nowplaying.js` | de titel/artiest die de speler pollt |
| `~/.local/share/verderkijken/radio-logos/<id>.svg` | 16 zelfgemaakte ronde zenderlogo's |
| `contents/ui/live/RadioOverlay.qml` | zenderkiezer in de PWA (4 kolommen, pijltjes + Enter) |
| `contents/ui/indicators/Radio.qml` | Radio-icoon in de header |
| `contents/ui/homeoverlay/MainColumn.qml` | Radio-knop in het zijmenu, direct onder *Live tv* |
| `contents/ui/main.qml`, `HomeScreen.qml`, `HomeHeader.qml`, `homeoverlay/HomeOverlayWindow.qml` | signalen `radioRequested()` doorgeven |

### Herstarten

```bash
systemctl --user restart radio-nowplaying.service   # metadata-hulpje
~/.local/bin/radio-open stubru                      # speler (of een andere id)
systemctl --user restart plasma-plasmashell         # QML: zijmenu/overlay herladen
```

Zender-id's (16): `radio1 radio2 klara stubru mnm ketnet radio1classics
klaracontinuo tijdloze qmusic joe nostalgie willy topradio clubfm vbro`.

### Hoe titel/artiest werkt

1. De browser mag geen `Icy-MetaData`-header sturen (CORS-preflight faalt), dus
   leest `nowplaying.py` de stream zelf uit.
2. De VRT-streams (icecast -> quantumcast, `icy-metaint` 8192) sturen in
   `StreamTitle` afwisselend de zendernaam, soms een slogan en dan de echte
   titel. Daarom: leesronde tot 26 s, ruisfilter (`NAMES`/`SLOGANS` in het
   script) en de laatst gevonden titel blijft 5 minuten staan (`KEEP_SECONDS`).
3. Het resultaat gaat als JS-bestand naar `nowplaying.js`; de pagina pollt dat
   elke 5 s met een `<script>`-tag (een `file://`-pagina mag geen `fetch`).
4. Weergave: alleen nog rechts van de volumeschuif (`#npinline`, artiest vet,
   titel lichter, ellipsis). Het midden van het scherm toont enkel de grote
   zendernaam + LIVE-badge; ondertitel en now-playing-pill zijn verwijderd.

### Toetsen

`←` `→` zender - `↑` `↓` volume - `v` volgende visualisatie - `1`-`6` preset -
`m` mute - `esc` (ook Backspace / XF86Back) sluiten. De cijfers werken op
`e.code` (`Digit1`...), want op azerty geeft de cijferrij `& é " '`.
Visualisaties: Alchemy, Battery, Bars and Waves, Plenoptic, Geblurde
achtergrond, Uit - keuze wordt onthouden in `localStorage` (`radio.viz`).

### Controleren of alles loopt

```bash
cat ~/.local/share/verderkijken/nowplaying.state
cat ~/.local/share/verderkijken/nowplaying.js
systemctl --user status radio-nowplaying.service
journalctl --user -u radio-nowplaying.service -n 20
pgrep -af 'webapps/radi[o]'
DISPLAY=:0 XAUTHORITY=/run/user/1000/xauth_DkPQZH spectacle -b -n -o /tmp/s.png
```

(het xauth-pad kan per sessie verschillen: `ls /run/user/1000/xauth_*`.)

### Bekende eigenaardigheden

- Pauzeren bestaat bewust niet: geen pauzeknop, spatie doet niets, een
  onverwachte pause wordt na 400 ms hervat en `mediaSession` pause/stop zijn
  no-ops.
- Klara/Klara Continuo sturen soms enkel componist/uitvoerder in plaats van
  een songtitel.
- Radio 1 en De Tijdloze hebben soms een paar leesrondes nodig voor er een
  titel staat (max ~30 s, daarna blijft hij 5 minuten zichtbaar).
- VRT MAX heeft geen bruikbare publieke now-playing-API; alles komt uit
  ICY-metadata van de streams zelf.
- CPU: canvas op 62% resolutie, 30 fps, niets tekenen bij verborgen venster
  (~73% van een core voor de hele speler).

### Fix: geen focus in de radio-overlay als je hem via het zijmenu opent

Symptoom: Radio kiezen in het linkerzijmenu opende de zenderkiezer wel, maar de
pijltjes deden niets - de focus bleef op de achtergrond (hetzelfde gold voor
Live tv).

Oorzaak: het zijmenu (`homeoverlay/HomeOverlayWindow.qml`) is een **apart
LayerShell-venster**. Zodra dat sluit geeft de compositor de focus terug aan het
hoofdvenster en zet Qt de actieve focus terug op het item dat daarvoor focus had
- dus op de achtergrond. Eén `forceActiveFocus()` bij het openen is daardoor een
race; vaak won de achtergrond.

Oplossing in `live/RadioOverlay.qml` en `live/LiveOverlay.qml`:

- `grabGridFocus()` vraagt focus aan de grid en activeert het venster als dat
  nog niet actief is (`Window.requestActivate()`).
- `gridFocusTimer` herhaalt dat elke 110 ms, tot 30 keer (~3,3 s) na openen.
- Een `Connections` op `root.Window.window` grijpt opnieuw in bij
  `onActiveChanged` en `onActiveFocusItemChanged`, zolang de overlay open staat.

Getest met toetsinjectie: `esc` op het homescreen opent het zijmenu, `down` x3 +
`enter` opent de radio-overlay, en `right`/`down` verplaatsen de selectie
zichtbaar (Klara, Radio 1 Classics, De Tijdloze), `enter` start de zender.

Handig om te weten: het zijmenu open je met de **Back/Esc-toets** op het
homescreen (regel in `main.qml`: `Bigscreen.BackHandler.onActivated`), en op het
homescreen is `esc` dus niet "niets": eerst sluit het de overlay, daarna opent
het het zijmenu. Backups van voor deze fix: `live/RadioOverlay.qml.bak-belgiefm`
en `live/LiveOverlay.qml.bak-radio`.

## 6 december 2026 - gratis streamingdiensten in "Verder kijken" en "Nieuw"

De negen tegels uit de sectie *Gratis streaming* deden nog niet mee in de twee
rijen. Nu wel: "Verder kijken" leest de Chromium-geschiedenis, "Nieuw" haalt per
dienst de eigen "nieuw"-lijst op.

### 1. Verder kijken (`~/.local/bin/verderkijken-json`)

Acht hosts toegevoegd aan `WEB_SOURCES` + `WATCH_PATTERNS` (bronnaam tussen
haakjes):

| Host | Wat als "bekeken" telt (bron) |
|---|---|
| `arte.tv` | `/xx/videos/123456-001-A/<slug>/` — series (`RC-…`) niet (ARTE) |
| `auvio.rtbf.be` | `/media/<slug>-<id>` en `/emission/<slug>-<id>` (RTBF Auvio) |
| `rakuten.tv` | `/be/player/<movies|tv_shows>/stream/<slug>` + `/be/movies/<slug>` (Rakuten TV) |
| `wedotv.com` | `/nl-be/<slug>` behalve categorie-/infopagina's (wedotv) |
| `plus.nasa.gov` | `/video/<slug>` (NASA+) |
| `archive.org` | `/details/<identifier>` behalve de collectiepagina's (Internet Archive) |
| `filmzie.com` | `/content/<slug>` (Filmzie) |
| `viki.com` | `/videos/<id>v` (aflevering) en `/tv/<id>c-<slug>` (programma) (Rakuten Viki) |

- `NOT_WATCHABLE` + `watchable()` filteren de pagina's die op een kijk-URL
  lijken maar het niet zijn: `wedotv.com/nl-be/new-movies`, `archive.org/details/movies`,
  `rakuten.tv/be/gardens/free`, enz. Zonder die filter kwam "new-movies" als
  film in de rij.
- `program_of(title, path, host)` heeft nu per site een opkuisregel, want elke
  dienst schrijft de titel anders:
  `"The Cash Collector - Films - Gratis kijken - Rakuten TV"` -> *The Cash Collector*,
  `"Kijk Versier de Halls online gratis | wedotv"` -> *Versier de Halls*,
  `"Edge of tomorrow : … - Auvio"` -> *Edge of tomorrow*,
  `"Naked Above Berlin (1/6) - … | ARTE in English"` -> *Naked Above Berlin*,
  `"Filmzie - Wedding Swingers (2018)"` -> *Wedding Swingers*.
- `episode_label()` kent er twee vormen bij: ARTE's `(1/6)` -> `1/6` en Viki's
  `… - Episode 3` -> `E03`.
- `type` is `movie` voor Rakuten/ Filmzie/ Archive/ NASA+/ wedotv, `episode`
  voor de rest (`kind_of()`).
- De bestaande regels blijven gelden: max. 2 kaarten per app
  (`VERDERKIJKEN_WEB_PER_APP`), 72 uur venster (`VERDERKIJKEN_WEB_HOURS`),
  16 kaarten totaal (`VERDERKIJKEN_LIMIT`), en sorteren op `lastWatched` —
  dus de nieuwste kijkervaring staat vooraan.

Gemeten op de .34: eerste run 5,2 s (posters worden opgehaald), daarna 0,2 s
(og:image- en TVmaze-posters zitten in `~/.cache/verderkijken/`).

### 2. Nieuw (`~/.local/bin/nieuw-json`)

Nieuwe bron `stream_items()`, met per dienst hooguit 2 kaarten en 12 in totaal,
om de beurt verdeeld (round-robin) zodat niet één dienst de rij vult. De kaarten
staan meteen na de Stremio-volgkaarten, dus vóór de TVmaze-zenders.

| Dienst | Bron | Poster |
|---|---|---|
| ARTE | HTML van `arte.tv/en/` (tegel-links + `alt`) | `api-cdn.arte.tv` |
| RTBF Auvio | publieke BFF: `bff-service.rtbf.be/auvio/v1.24/widgets/18601?_embed=content` (sorteren op `publishedFrom`) | `static-content.rtbf.be` |
| NASA+ | WordPress REST: `plus.nasa.gov/wp-json/wp/v2/video?_embed=1` | featured media |
| Internet Archive | `advancedsearch.php` met `collection:(feature_films OR film_noir OR classic_tv OR silent_films)`, sort `publicdate desc` | `archive.org/services/img/<id>` |
| wedotv | HTML van `/nl-be/new-movies` | `cdn-images.watch4.com` |
| Rakuten TV | headless DOM van `/be/gardens/free`; link wordt omgezet naar `/be/player/<soort>/stream/<slug>` | `images-*.rakuten.tv` |
| Rakuten Viki | headless DOM van `/viki.com/tv` | `1.vikiplatform.com` |
| Filmzie | headless DOM van `filmzie.com/home` | `img.filmzie.com` |

**Waarom headless, en waarom niet in de widget** — Rakuten TV, Viki en Filmzie
zijn SPA's; server-side HTML bevat geen titels. `headless_dom()` rendert ze met
Chromium (`--headless=new --ozone-platform=headless --virtual-time-budget=25000`)
en bewaart de DOM 12 uur in `~/.cache/verderkijken/headless/<sha1>.html`.
Rendert alleen als `NIEUW_HEADLESS=1`; zonder die vlag wordt enkel een
bestaande snapshot gelezen. De widget start dus nooit een browser, de
achtergrondverversing (`verderkijken-refresh.service`, nu met
`Environment=NIEUW_HEADLESS=1`) wel.

Caches en vensters:

| Wat | Waar | Geldig |
|---|---|---|
| snelle bronnen (5 diensten) | `~/.cache/verderkijken/streaming-new.json` | 6 uur (`NIEUW_STREAM_TTL`) |
| DOM-snapshots (3 SPA's) | `~/.cache/verderkijken/headless/` | 12 uur (`NIEUW_HEADLESS_TTL`) |
| hele "Nieuw"-lijst | `~/.cache/verderkijken/nieuw.json` | 30 min (`NIEUW_CACHE_MIN`) |

Gemeten: widget-verversing 0,1-0,2 s (alles uit cache), achtergrondverversing
met render 34 s, daarna 12 s zonder render. `NIEUW_STREAM=0` zet de hele bron
uit, `NIEUW_STREAM_PER_SOURCE` / `NIEUW_STREAM_MAX` regelen het aantal kaarten.

### 3. Back-ups

`verderkijken-json.bak-streaming`, `nieuw-json.bak-streaming`,
`verderkijken-refresh.service.bak-streaming`.

### 4. Widevine (Rakuten TV)

Op de .34 staat Widevine wél geïnstalleerd voor het profiel dat alle webapps
gebruiken: `chromium-widevine-helper` (Fedora-pakket) + CDM
`~/.config/chromium/WidevineCdm/4.10.3112.0/` met
`libwidevinecdm.so` (21 MB), state `{"enabled": true, "installed": true}`.
Dus niet "geen Widevine", maar een CDM van oktober 2023.

Wat ik niet kon testen: of Rakuten ermee speelt. In headless Chromium geeft
`requestMediaKeySystemAccess('com.widevine.alpha')` altijd
"Unsupported keySystem" (headless laadt de CDM bewust niet), dus dat zegt
niets. Welke van de twee Rakuten-tegels het probleem gaf, is ook niet uit de
logs te halen; "Rakuten TV Free" en "Rakuten Viki" zijn twee losse webapps.

Om te proberen: CDM verversen met `chromium-widevine --update` (of
`~/.local/bin/webapp-open` een keer herstarten — een Chromium dat al liep,
gebruikt de oude CDM tot hij herstart). Werkt het dan nog niet, dan is de
volgende verdachte dat deze Chromium-build de codecs mist die Rakuten naast
Widevine eist.

## 6 december 2026 - Widevine definitief getest + Vlaamse zenders voorrang

### 1. Widevine: werkt — Rakuten TV weigert zelf

**Opzet** - `~/.local/bin/webapp-open` start de webapps met het profiel
`~/.config/chromium` en CDM `4.10.3112.0` (dat is de nieuwste:
`chromium-widevine --update` zegt `"latest": true`). Om te bewijzen dat EME
werkt is een testpagina in een **echt venster** geladen (headless Chromium laadt
de CDM bewust niet, daar krijg je altijd "Unsupported keySystem" — dus zo'n test
zegt niets). De pagina draait op `http://127.0.0.1:8766` omdat EME op een
`file://`-origin geweigerd wordt ("EME use is not allowed on unique origins"),
en meldt elke uitslag via een beacon naar een lokaal logje.

**Uitslag in het echte profiel:**

| Config | Resultaat |
|---|---|
| `avc1.640028` (High) + `SW_SECURE_DECODE` | OK |
| `avc1.640028` (High) + `SW_SECURE_CRYPTO` | OK |
| `avc1.42E01E` (Baseline) + `SW_SECURE_DECODE` | OK |
| `persistentState: required` | OK |
| `distinctiveIdentifier: required` | **FAIL** (hardware-ID; geen enkele desktop-Chromium heeft dat) |
| `HW_SECURE_ALL` | FAIL (geen hardware-DRM) |
| H.264 / AAC / VP9 in `MediaSource` | alle drie `true` |

Dus: CDM geladen, sleutels aanmaken lukt, codecs zijn er. De popup
"Deze site vereist Google Widevine plugin … Herstart browser" komt **niet** van
Rakuten maar van de Fedora-extensie `Chromium Widevine`
(`/usr/share/chromium-widevine/extension/`) — die hangt een hook in
`requestMediaKeySystemAccess` en popt op zodra een pagina een config vraagt die
deze build afwijst (Rakuten vraagt o.a. `distinctiveIdentifier: required`).

**Wat Rakuten zelf doet** (getest met de echte webapp + `spectacle`-screenshots):

1. Met de normale user-agent: "Afspelen op GNU/Linux — je kunt geen films
   afspelen op GNU/Linux". Dat is een UA-blokkade, geen DRM-probleem.
2. Met `--user-agent` van Windows + `--disable-features=UserAgentClientHint`:
   de blokkade verdwijnt, maar de speler geeft "Fout" en in het journaal staat
   `SHAKA_ERROR: LICENSE_REQUEST_FAILED` — de **licentie-aanvraag wordt door de
   DRM-server van Rakuten geweigerd**, ná een geslaagde EME-handshake. Dat is
   server-side (VMP-ondertekening van deze Chromium-build / hun apparaatbeleid)
   en lokaal niet op te lossen. De UA-truc is daarom **niet** ingebouwd.

Rakuten Viki, Filmzie en de rest hebben hier geen last van.

### 2. Vlaamse zenders voorrang in beide rijen

De nieuwe streamingdiensten duwden VRT MAX/VTM GO/Play uit het eerste scherm
(je zag alleen nog STROBE EDGE, Wedding Swingers, …). Nu krijgen de Vlaamse
zenders voorrang:

- **Verder kijken** (`verderkijken-json`): na het samenvoegen worden de kaarten
  in twee groepen geknipt — eerst de bronnen uit `VERDERKIJKEN_PRIORITY`
  (default `VRT MAX,VTM GO,Play,WTV`), daarna de rest. Binnen elke groep blijft
  de volgorde op `lastWatched` staan, en de bestaande regels (2 per app,
  `VERDERKIJKEN_LIMIT`) gelden onveranderd.
- **Nieuw** (`nieuw-json`): `NIEUW_PRIORITY` (default `VRT MAX,VTM GO,Play`) met
  `NIEUW_PRIORITY_MAX` (default 6) — de eerste 6 Vlaamse TVmaze-kaarten komen
  vóór de streamingdiensten, de rest van TVmaze erachter. Stremio-volgkaarten
  blijven vooraan staan.

Beide lijsten zijn leeg te zetten (`VERDERKIJKEN_PRIORITY=`,
`NIEUW_PRIORITY=`) om het oude gedrag terug te krijgen.

Gecontroleerd op de tv (screenshot): de rij begint nu met *FC De Kampioenen*
(VRT MAX), *Over De Oceaan* (Play), *Gover zoekt Vrienden* en *Community*
(VTM GO) — pas daarna Rakuten/Viki/Filmzie/NASA+/wedotv/Auvio/ARTE.

Kleine restpunten: Rakuten-kaarten in "Verder kijken" tonen het R-favicon
(het player-adres heeft geen `og:image`, en TVmaze kent de titel niet); ARTE,
Viki, Auvio, Filmzie, NASA+ en wedotv hebben wel een echte poster.

### Back-ups

`verderkijken-json.bak-priority`, `nieuw-json.bak-priority`.

## 6 december 2026 - Rakuten TV eruit, LIVE-badges weg, sectie "Lokale streaming"

### 1. Rakuten TV Free verwijderd

Rakuten TV kan op deze machine niet spelen (zie de Widevine-sectie hierboven:
de licentieserver weigert), dus de tegel is weg:

- `~/.local/share/applications/WebApp-RakutenTVFree.desktop` ->
  `…desktop.disabled` (blijft staan om terug te zetten, wordt niet meer
  getoond).
- Uit het `streamingModel` in `launcher/LauncherHome.qml`.
- Uit de live-tv-kiezer (`live/LiveOverlay.qml`): de zender "Rakuten TV —
  Free live" is geschrapt. De Live-knop zelf (zijbalk + topbar) is ongewijzigd.
- Uit de data: `rakuten.tv` is weg uit `WEB_SOURCES`/`WATCH_PATTERNS`/
  `MOVIE_HOSTS` van `verderkijken-json`, en `rakuten_new()` + de
  `STREAM_PAGES`-entry zijn uit `nieuw-json` verdwenen. De oude kaart in
  `nieuw-seen.json` is opgeruimd (anders bleef hij nog 36 uur in de rij staan).

Rakuten **Viki** blijft gewoon staan — dat is een andere app en werkt wel.

### 2. LIVE-badges weg

`launcher/delegates/StreamingDelegate.qml` had een rood "LIVE"-labeltje in de
rechterbovenhoek van de tegel. Dat is verwijderd, samen met de `live`-property
en de `live:`-velden in het model. De tegels zijn nu hetzelfde als in
Favorieten; welke diensten live kanalen hebben, staat in de Live-tv-kiezer.

### 3. Nieuwe sectie "Lokale streaming"

Tussen *Favorieten* en *Gratis streaming*, in dezelfde stijl en met hetzelfde
`StreamingDelegate`/lanceerpad als de andere rijen:

| App | storageId | Icoon |
|---|---|---|
| VRT MAX | `chrome-jdffbihfapdigojeipgcfjkghofemlno-Default.desktop` | `webapp-vrt-max` |
| VTM GO | `chrome-jjnfciploiicolbgipgmhecahbaihdec-Default.desktop` | `webapp-vtm-go` |
| Play | `WebApp-PlayGO6443.desktop` | `webapp-play-go` |
| WTV | `WebApp-WTV2056.desktop` | `webapp-wtv` |
| RTBF Auvio | `WebApp-RTBFAuvio.desktop` | `webapp-rtbf-auvio` |

- Auvio is uit *Gratis streaming* naar *Lokale streaming* verhuisd (Belgische
  omroep); *Gratis streaming* houdt Plex, ARTE, wedotv, NASA+, Internet Archive,
  Filmzie en Rakuten Viki.
- Iconen: VRT MAX en VTM GO komen uit de PWA-manifest van Chromium
  (`Web Applications/Manifest Resources/<id>/Icons/`), Play en WTV uit
  `~/.local/share/ice/icons/`. Alles is als `webapp-*.png` in 512/256/128 in
  `~/.local/share/icons/hicolor/` gezet (magick), zodat de tegel `icon.name`
  kan gebruiken in plaats van een absoluut pad.
- Focusketen: `Favorieten -> Lokale streaming -> Gratis streaming -> Recent`
  (`navigationUp`/`navigationDown` en de `currentViewUpwards`-cascade zijn mee
  aangepast).

Gecontroleerd op de tv met screenshots: de rij "Lokale streaming" toont de vijf
logo's, "Gratis streaming" begint bij Plex en heeft geen Rakuten TV en geen
LIVE-badge meer, en de rijen erboven (Verder kijken / Nieuw) beginnen nog
steeds met de Vlaamse zenders.

### Back-ups

`LauncherHome.qml.bak-lokaal`, `StreamingDelegate.qml.bak-lokaal`,
`LiveOverlay.qml.bak-norakuten`, `verderkijken-json.bak-norakuten`,
`nieuw-json.bak-norakuten`.

## 6 december 2026 — Nick Jr. + Cartoon Network (kinderlivestreams)

### 1. Waarom geen "echte" app

De kinderzenders zijn hier om dezelfde reden onbruikbaar als Rakuten: geen
enkele route naar een werkende stream in België.

| Route | Resultaat van de test op .34 |
|---|---|
| `nickelodeon.be` / `.nl` | verwijst door naar `nick.com/global` (US-only) |
| `nick.com` | laadt, maar de video's zijn geo-blokkeerd |
| `cartoonnetwork.be` | geen antwoord (000) |
| `cartoonnetwork.nl` / `.com` | stuurt door naar `hbomax.com/nl/nl/channel/cartoon-network` |
| `hbomax.com/be` | 404 — HBO Max is hier niet beschikbaar |
| `boing.be` | geen antwoord (000) |
| `pluto.tv` (Nick/CN-kanalen) | "not available in your region" |
| `vtm.be/vtmgo/kids` | werkt, maar is een SPA zonder titels in de HTML (en VTM GO staat al in Lokale streaming) |

Wat **wel** werkt: de YouTube-livestreams van de zenders zelf. Met de hand
gecontroleerd vanaf het IP van de tv (`isLive=true`, `playabilityStatus=OK`,
zowel met de TV-user-agent als met een desktop-UA):

- `https://www.youtube.com/@NickJr/live` — *🔴 LIVE: Happy Holidays From PAW Patrol!*
- `https://www.youtube.com/@CartoonNetworkUK/live` — *🔴 LIVE: FULL EPISODES MARATHON*
  (Teen Titans Go!, Gumball, Regular Show)

`@cartoonnetwork` (de wereldwijde handle) heeft géén livestream; `@cartoonnetworkmena`
werkt maar is Arabisch. `@nickelodeon/live` geeft geen livestream terug.

### 2. Wat er gebouwd is

**Twee tegels in *Gratis streaming*** (`launcher/LauncherHome.qml`), met echte
zenderlogo's uit de kanaalavatar (magick → `webapp-nick-jr.png`,
`webapp-cartoon-network.png` in 512/256/128):

```qml
ListElement { name: "Nick Jr.";         iconName: "webapp-nick-jr";         appId: "WebApp-NickJr.desktop" }
ListElement { name: "Cartoon Network";  iconName: "webapp-cartoon-network"; appId: "WebApp-CartoonNetwork.desktop" }
```

Nieuwe desktop-bestanden `~/.local/share/applications/WebApp-NickJr.desktop` en
`WebApp-CartoonNetwork.desktop`, beide `Exec=webapp-open https://www.youtube.com/@<kanaal>/live`.

**Twee zenders in de Live-tv-kiezer** (`live/LiveOverlay.qml`), onder NASA+:

```qml
{ name: "Nick Jr.",         sub: "Live", color: "#f9a01b", url: "https://www.youtube.com/@NickJr/live" },
{ name: "Cartoon Network",  sub: "Live", color: "#1c1c1c", url: "https://www.youtube.com/@CartoonNetworkUK/live" }
```

Dat maakt 19 zenders; de grid (5 per rij) past nog net in vier rijen.

### 3. `webapp-open`: kanaal-livestreams deden het niet

De YouTube-tak van `webapp-open` herkent alleen `youtu.be/…`, `/shorts/…` en
`?v=…`. Een URL als `/@NickJr/live` viel dus terug op `https://www.youtube.com/tv`
— met als resultaat de **tv-startpagina in plaats van de stream**. Opgelost:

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

en de `vt-history add` wordt voor livestreams overgeslagen (`if [ "$is_live" -eq 0 ]`),
want een livestream hoort niet in *Verder kijken*.

Getest met een echte start vanuit de tegel: eerst de YouTube-profielkiezer
(één keer Enter, net als bij de gewone YouTube-tegel — dat is eigen aan de
TV-interface), daarna speelt de stream meteen fullscreen. Nick Jr. → PAW Patrol,
Cartoon Network → FREDERATOR/Teen Titans Go. Beide met het bestaande
YouTube-profiel, dus met de Premium Lite-login (geen advertenties).

**Bijeffect:** de TV-interface zet de watch-URL in de Chromium-geschiedenis van
`~/.local/share/webapps/youtube`, waardoor de twee livestreams nu als kaart
(*🔴 LIVE: Happy Holidays Fro…*, *🔴 LIVE: FULL EPISODES M…*) in *Verder kijken*
staan. Dat is eigenlijk best handig (terug naar de zender), maar wil je ze weg,
filter dan in `verderkijken-json` op titels die met `🔴 LIVE` beginnen.

### Back-ups

`LauncherHome.qml.bak-pawpatrol`, `LiveOverlay.qml.bak-pawpatrol`,
`webapp-open.bak-live`.

## 6 december 2026 — opgeruimd tot de repo `CleanBigscreen`

De hele setup (plasmoid-overrides, launchers, radio, streaminglijsten,
systemd-units, iconen) is bij elkaar gezet in één fork-vriendelijke repo met een
`install.sh` voor x86_64 én ARM64. Doel: op een verse Fedora/Nobara of
Raspberry Pi OS-image is het één commando, en iemand die zijn eigen land wil
doen past alleen JSON aan.

### Structuur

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
├── docs/STATUS.md       (dit bestand, geanonimiseerd)
└── README.md
```

Geïnstalleerd: repo in `~/.local/share/cleanbigscreen`, en **symlinks** van
`~/.local/bin/*`, `~/.local/share/plasma/plasmoids/*`, `~/.config/cleanbigscreen` en de
systemd-units naar die checkout. De `.desktop`-bestanden worden gerenderd
(`@BIN@` → `~/.local/bin`) in `~/.local/share/cleanbigscreen/generated/applications` en
daarna gesymlinkt, zodat een `git pull` + `install.sh --update` meteen actief is.

### Zenders in JSON

`LiveOverlay.qml` en `RadioOverlay.qml` hadden hun zenderlijst in QML staan; die
komt nu van `cbs-json channels|radio|tiles`, uitgelezen met de bestaande
Plasma5Support "executable"-engine, met een kleine ingebouwde fallback zodat een
kapot JSON-bestand nooit een leeg scherm geeft. `LauncherHome.qml` vult
`localModel`/`streamingModel` op dezelfde manier uit `tiles.json`.
`radio.json` bevat nu ook de streamURL's: `install.sh` genereert daaruit
`radio-player.generated.html` (marker `/*CBS_STATIONS*/`), zodat de zenderlijst
op één plek staat.

### Twee valkuilen die geld/tijd kostten

1. **`StandardPaths` geeft een URL, geen pad.** `QtCore.StandardPaths
   .writableLocation(HomeLocation)` levert `file:///home/<user>`, dus
   `helperScript` werd `file:///home/…/verderkijken-json` en de executable-engine
   gaf exit 127 ("Bestand of map bestaat niet") → de rij "Verder kijken"
   verdween stilletjes. Opgelost met
   `String(…).replace(/^file:\/\//, "")`. Symptoom in het journal: geen fout in
   de QML, alleen een lege rij.
2. **`chmod +x` en git.** `install.sh` werd gecommit zonder exec-bit; de
   systemd-service faalde met `203/EXEC`. Nu start de unit `/bin/bash
   <repo>/install.sh` en staan de modes goed (100755).

### Platformverschillen

* `chromium-lib.sh` zoekt de binary (`/usr/lib64/chromium-browser/…` op Fedora,
  `/usr/bin/chromium` op Debian) en zet op `aarch64` automatisch
  VAAPI/V4L2-flags. `webapp-open` en `radio-open` gebruiken die lib.
* `plex-htpc` valt op ARM (of zonder flatpak) terug op de Plex-webapp.
* Widevine: Fedora/Nobara → `chromium-widevine-helper`; Pi OS →
  `libwidevinecdm0` (non-free). `plasma-remotecontrollers` zit op Fedora niet in
  de standaardrepo's (COPR) en is daarom optioneel.
* VRT MAX/VTM GO/Plex-tegels verwijzen nu naar eigen `WebApp-*.desktop`-
  launchers in plaats van naar de Chromium-PWA-id's (`chrome-<hash>-Default`),
  die per machine verschillen. `webapp-open` gebruikt de PWA nog steeds als die
  geïnstalleerd is (`app_for_startpage`).

### Automatische updates

`cleanbigscreen-update.timer` (2 min na boot, daarna elke 6 uur) → `cleanbigscreen-update.service`
→ `git pull --ff-only` + `install.sh --update`, met `Nice=15` en idle I/O zodat
Plasma Bigscreen niets merkt. Mislukt de pull (vuile checkout, geen netwerk),
dan blijft de box gewoon draaien.

### Privacy

`.gitignore` blokkeert profielen, cookies, `Login Data`, caches, tokens,
service-account-JSON, wifi-profielen en back-ups. In de code staat geen enkel
`/home/<user>`-pad meer; API-sleutels komen uit de omgeving of
`~/.config/verderkijken/*.json`. `docs/STATUS.md` in de repo is geanonimiseerd
(ip, gebruiker en wachtwoord zijn placeholders).

### Back-ups op deze machine

Bij de eerste `install.sh` zijn de originele bestanden eenmalig bewaard als
`*.bak-cbs-<datum>`; `uninstall.sh` zet ze terug. De oude plasmoid
`org.<user>.verderkijken` is vervangen door `org.cleanbigscreen.verderkijken`.
