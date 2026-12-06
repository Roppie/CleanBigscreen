# CleanBigscreen

**Plasma Bigscreen as a living-room TV box.** One `install.sh` turns a fresh
Fedora KDE / Nobara / Raspberry Pi OS install into a couch-friendly media
centre: continue-watching row, Flemish/Dutch live TV, radio with a full-screen
player, and streaming services as Chromium web apps.

Works on **x86_64** (old laptops, mini-PCs) and **ARM64** (Raspberry Pi 4/5).

> Nederlands: dit is de repo van mijn eigen tv-box. Alles wat persoonlijk is
> (browserprofielen, cookies, logins, wifi, tokens) blijft buiten de repo; zie
> [Privacy](#privacy). Wil je je eigen zenders? Zie
> [Je eigen zenders en tegels](#je-eigen-zenders-en-tegels).

![Homescreen met Verder kijken](docs/screenshots/01-home-en.jpg)

| | |
|---|---|
| ![Lokale streaming](docs/screenshots/08-local-streaming-en.jpg) | ![Gratis streaming](docs/screenshots/02-streaming-en.jpg) |
| ![Live tv](docs/screenshots/03-live-tv-en.jpg) | ![Radio](docs/screenshots/07-radio-overlay-nl.jpg) |
| ![Zijbalk met navigatie](docs/screenshots/05-sidebar-en.jpg) | ![Radiospeler](docs/screenshots/04-radio-player.jpg) |

*Screenshots van de echte box. De "Verder kijken"-rij is precies wat de app
doet, dus die staat er ongewijzigd op (het is mijn eigen kijklijst; er staat
geen ip, hostnaam of accountnaam op de foto's). De UI is standaard Engels — de
Nederlandse variant staat in de [i18n-sectie](#taal-i18n).*

## Wat je krijgt

| Onderdeel | Wat het doet |
|---|---|
| **Verder kijken / Nieuw** | Rijen met hervatbare films/afleveringen uit VRT MAX, VTM GO, Play, WTV, Plex … (`verderkijken-json`, `nieuw-json`) |
| **Lokale streaming** | Tegels voor VRT MAX, VTM GO, Play, WTV, RTBF Auvio (eigen `.desktop`-launchers) |
| **Gratis streaming** | Plex, ARTE, wedotv, NASA+, Internet Archive, Filmzie, Rakuten Viki, Nick Jr., Cartoon Network |
| **Live tv** | Zenderkiezer met 19 zenders uit `config/channels.json` (VRT, VTM, Sporza, …) |
| **Radio** | 16 zenders uit `config/radio.json`, met full-screen player en 6 visualisaties |
| **Zoeken** | Plasma's eigen zoekoverlay (apps + webresultaten) |
| **Afstandsbediening** | Pijltjes/Enter/Back werken; `plasma-remotecontrollers` optioneel |
| **Automatisch updaten** | `cleanbigscreen-update.timer`: 2 min na boot en daarna elke 6 uur `git pull` |

De QML is een **user override** van `org.kde.bigscreen.homescreen`: je systeem
blijft stock Plasma Bigscreen, alleen de homescreen-plasmoid wordt vervangen.
Alles wat CleanBigscreen aanraakt staat in je eigen `$HOME`; er gaat niets naar
`/etc` (behalve de pakketten die je distro installeert).

## Installeren

### x86_64 — Fedora KDE of Nobara

```bash
sudo dnf install -y git && git clone https://github.com/<jouw-gebruikersnaam>/CleanBigscreen.git ~/CleanBigscreen && ~/CleanBigscreen/install.sh && systemctl --user restart plasma-plasmashell.service
```

### Raspberry Pi 4/5 — Raspberry Pi OS (64-bit, met desktop)

```bash
sudo apt update && sudo apt install -y git && git clone https://github.com/<jouw-gebruikersnaam>/CleanBigscreen.git ~/CleanBigscreen && ~/CleanBigscreen/install.sh && systemctl --user restart plasma-plasmashell.service
```

Daarna inloggen bij de streamingdiensten: open elke tegel één keer en log aan.
Die logins blijven in `~/.config/chromium` staan en zitten **niet** in de repo.

### Opties

```bash
./install.sh                 # volledige installatie (vraagt sudo voor pakketten)
./install.sh --no-packages   # alleen gebruikersbestanden, geen sudo
./install.sh --update        # na een git pull: symlinks/configs verversen
./install.sh --dry-run       # tonen wat er zou gebeuren
./install.sh --force         # ook bestaande (niet-symlink) bestanden vervangen
./uninstall.sh               # alles terugdraaien, back-ups worden hersteld
./uninstall.sh --purge       # … en de checkout + generated bestanden wissen
```

Bestaande bestanden worden één keer geback-upt als
`<naam>.bak-cbs-<datum>`; `uninstall.sh` zet die terug.

## Wat het script doet

1. **Architectuur** via `uname -m`, **distro** via `/etc/os-release`
   (`dnf` voor Fedora/Nobara, `apt` voor Debian/Pi OS).
2. **Pakketten**: `plasma-bigscreen`, `git`, `chromium`, `curl`, Widevine
   (`chromium-widevine-helper` op Fedora, `libwidevinecdm0` op Pi OS),
   `kdotool`, ImageMagick. `plasma-remotecontrollers` is optioneel (bestaat op
   Fedora alleen in een COPR).
3. **Checkout** in `~/.local/share/cleanbigscreen` (of `$CBS_ROOT`), daarna
   **symlinks** — geen kopieën, dus `git pull` + `install.sh --update` is
   meteen actief.
4. **Configs** uit `config/*.json` naar `~/.config/cleanbigscreen/` (symlink:
   pas de JSON aan en herstart de plasmashell).
5. **`.desktop`-bestanden** worden gerenderd (`@BIN@`, `@HOME@`, `@DATA@`,
   `@REPO@`) naar `generated/applications` en gesymlinkt.
6. **Radiospeler**: `config/radio.json` → `pwa/html/radio-player.generated.html`.
7. **Vertalingen**: `locale/*.po` → `.mo` in `~/.local/share/locale/<lang>/LC_MESSAGES/`
   (met `tools/po2mo.py`, dus `msgfmt` is niet nodig).
8. **`systemd --user`**: `cleanbigscreen-update.timer` (+ service),
   `verderkijken-refresh.timer`, `radio-nowplaying.service`, `dvd-play.service`.

### Waar het terechtkomt

```
~/.local/share/cleanbigscreen/         checkout (+ generated/, app icons)
~/.local/bin/{webapp-open,radio-open,cbs-json,verderkijken-json,nieuw-json,…}
~/.config/cleanbigscreen/              → config/ uit de repo
~/.local/share/plasma/plasmoids/org.kde.bigscreen.homescreen
~/.local/share/plasma/plasmoids/org.cleanbigscreen.verderkijken
~/.config/systemd/user/cleanbigscreen-update.{service,timer}
~/.config/environment.d/50-cleanbigscreen.conf
~/.local/share/locale/nl/LC_MESSAGES/cleanbigscreen.mo
```

## Je eigen zenders en tegels

Alles wat landspecifiek is staat in JSON, niet in QML:

| Bestand | Inhoud |
|---|---|
| `config/channels.json` | live-tv zenders: `name`, `sub`, `color`, `url` |
| `config/radio.json` | radiostations: `id`, `name`, `sub`, `color`, `stream` |
| `config/tiles.json` | tegels per rij (`local`, `streaming`): `name`, `icon`, `desktop` |
| `config/settings.json` | prioriteiten, limieten, refresh-interval, extra Chromium-flags |

Een zender toevoegen is één regel:

```json
{ "name": "BBC One", "sub": "Live", "color": "#b80000", "url": "https://www.bbc.co.uk/iplayer/live/bbcone" }
```

Daarna:

```bash
$EDITOR ~/.config/cleanbigscreen/channels.json
systemctl --user restart plasma-plasmashell.service
```

Nieuwe webapp? Zet een `desktop-files/WebApp-*.desktop.in` in de repo
(`Exec=@BIN@/webapp-open <url>`, `Icon=webapp-…`) en een 512px icoon in
`icons/`. `install.sh` rendert en symlinkt het, en maakt de kleinere
icoonformaten met ImageMagick.

Een **fork** maken:

```bash
# op GitHub: Fork → daarna lokaal
git clone https://github.com/<jouw-gebruikersnaam>/CleanBigscreen.git
cd CleanBigscreen
$EDITOR config/channels.json config/radio.json config/tiles.json
git commit -am "eigen zenders" && git push
```

Op de box:

```bash
git -C ~/.local/share/cleanbigscreen remote set-url origin https://github.com/<jij>/CleanBigscreen.git
systemctl --user start cleanbigscreen-update.service
```

## x86_64 vs ARM64

| | x86_64 (laptop/mini-pc) | ARM64 (Pi 4/5) |
|---|---|---|
| Pakketten | dnf: `chromium`, `chromium-widevine-helper` | apt: `chromium`, `libwidevinecdm0` (non-free) |
| Video | VAAPI zoals het al werkte | VAAPI/V4L2-flags via `chromium-lib.sh` |
| Widevine (Netflix-achtig DRM) | werkt | vaak niet; VRT MAX/VTM GO/Play werken, DRM-diensten vallen terug op de webapp |
| Plex | Plex HTPC (flatpak) als die er is | altijd de Plex-webapp (`plex-htpc` valt automatisch terug) |
| Native apps zonder ARM-build | gebruikt | vervangen door de webapp-tegel |

De architectuur- en distro-verschillen zitten in `install.sh` en
`pwa/bin/chromium-lib.sh`; de rest van de code is identiek.

## Taal (i18n)

De QML gebruikt **Engelse** teksten als `msgid`:

```qml
i18nd("cleanbigscreen", "Continue watching")
```

`locale/nl.po` bevat alleen de Nederlandse vertaling. Bij het installeren wordt
die gecompileerd naar `~/.local/share/locale/nl/LC_MESSAGES/cleanbigscreen.mo`.

* **KDE in het Engels** → geen catalogus voor `en` → je ziet gewoon de Engelse
  tekst. Er wordt niets "vertaald" naar Nederlands.
* **KDE in het Nederlands** → de `.mo` wordt gevonden → "Verder kijken".
* Andere talen → Engels (tot iemand een `<lang>.po` toevoegt; stuur gerust een
  PR).

Alle teksten die CleanBigscreen zelf toevoegt staan in
`locale/cleanbigscreen.pot` (8 strings: rijen, tegels, zoekplaceholder).

Ook de **webapps en de radiospeler** volgen de sessietaal. Chromium onthoudt
zijn taal in het profiel, dus zonder ingrijpen bleef een webapp in de oude taal
staan nadat je KDE van taal veranderde. Daarom geven `radio-open` en
`webapp-open` de taal expliciet mee:

```bash
--lang=nl-NL                                   # Chromium zelf
file:///…/radio-player.generated.html?lang=nl-NL   # radiospeler
```

De radiospeler leest die `?lang=`-parameter en valt in een gewone browser terug
op `navigator.language`. Chromium's "pagina vertalen?"-bubbel staat uit
(`--disable-features=Translate`), zodat er nooit iets ongemerkt vertaald wordt.

Zendernamen en ondertitels zijn **data**, geen UI: die komen uit
`config/channels.json` en `config/radio.json` en blijven zoals je ze zelf
invult. Let op: de **datum** in de klok volgt de regio-instellingen van Plasma
(Systeeminstellingen → Regio & taal), niet de UI-taal — daarom kan een Engelse
UI best "zondag 6 december" tonen.

| Engels | Nederlands |
|---|---|
| ![Engels](docs/screenshots/01-home-en.jpg) | ![Nederlands](docs/screenshots/06-home-nl.jpg) |

Een taal toevoegen: kopieer `locale/nl.po` naar `locale/de.po`, vertaal, klaar.

## Afstandsbediening

| Toets | Actie |
|---|---|
| pijltjes | navigeren |
| Enter | openen / kiezen |
| Back / Esc | overlay sluiten |
| Meta (Windows-toets) | zijbalk: Home, Zoeken, Live tv, Radio, Instellingen |
| typen | zoekoverlay opent met je tekst |
| `v` / `←` `→` in de radiospeler | visualisatie / zender |

Een gewone tv-afstandsbediening met IR werkt via `plasma-remotecontrollers`
(optioneel). Een HDMI-CEC-afstandsbediening wordt door de kernel als
toetsenbord gezien en werkt zonder extra's.

## Automatisch updaten

`cleanbigscreen-update.timer` start 2 minuten na boot en daarna elke 6 uur:

```
git -C ~/.local/share/cleanbigscreen pull --ff-only
/bin/bash ~/.local/share/cleanbigscreen/install.sh --update
```

Met `Nice=15` en `IOSchedulingClass=idle`, zodat Plasma Bigscreen tijdens het
opstarten niet vertraagd wordt. Forceren:

```bash
systemctl --user start cleanbigscreen-update.service
journalctl --user -u cleanbigscreen-update -n 30
```

## Privacy

Deze repo bevat **geen** persoonlijke data. Wat lokaal blijft en door
`.gitignore` geweigerd wordt:

* Chromium-profielen: cookies, `Login Data`, history, cache, Local Storage
* service-account-JSON, `*.pem`, `.env`, API-tokens
* wifi-profielen (`system-connections/`), `machine-id`
* gegenereerde bestanden (`*.generated.html`, `*-seen.json`, `nowplaying.js`)
* back-ups (`*.bak-*`)

Controleer het zelf voor je pusht:

```bash
git grep -nEi "cookie|token|password|api[_-]?key|/home/|192\.168\." || echo "schoon"
```

De screenshots in `docs/screenshots/` zijn van de echte box. De kijklijst is
bewust zichtbaar — dat ís de feature — maar er staat geen ip, hostnaam,
accountnaam of e-mailadres op.

## Problemen oplossen

| Symptoom | Oplossing |
|---|---|
| Zwart scherm / geen widgets na install | `systemctl --user restart plasma-plasmashell.service` (nooit `plasma-kwin_wayland` herstarten) |
| "Verder kijken" blijft leeg | `~/.local/bin/verderkijken-json` handmatig draaien; kijk in `journalctl --user -f` |
| Zenders aanpassen heeft geen effect | JSON staat in `~/.config/cleanbigscreen/`, daarna plasmashell herstarten |
| Geen DRM-video (Netflix, …) | Widevine ontbreekt: Fedora `chromium-widevine-helper`, Pi OS `libwidevinecdm0` |
| Radiospeler toont de oude lijst | `./install.sh --update` (genereert `radio-player.generated.html` opnieuw) |
| Pi 4/5 speelt 1080p schokkerig | controleer of `chromium-lib.sh` de VAAPI-flags meegeeft (`uname -m`) |
| `plasma-remotecontrollers` niet gevonden | optioneel; op Fedora alleen via COPR |

## Licentie

MIT voor de repo (zie `LICENSE`). De QML in
`pwa/plasmoid/org.kde.bigscreen.homescreen` is afgeleid van KDE's
plasma-bigscreen en blijft **GPL-2.0-or-later**. Screenshots: eigen werk.

## Dank

KDE Plasma Bigscreen, `plasma-remotecontrollers`, en de mensen die
`kdotool`, `dotool` en `spectacle` maken.
