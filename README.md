# tvbox — Plasma Bigscreen als tv-box

Een complete, schone tv-box op basis van **KDE Plasma Bigscreen**: live-tv,
radio, en gratis streamingdiensten als apps op je tv, bediend met een
afstandsbediening. Werkt op een **x86_64**-machine (oude laptop, mini-pc, NUC)
en op **ARM64** (Raspberry Pi 4/5).

Deze repo is de opvolger van een handmatig opgebouwde setup: alles wat daar in
`~/.local`, `~/.config` en losse scripts stond, zit hier bij elkaar en wordt
door één script geïnstalleerd. Zenders en radiostations staan in **JSON**, dus
forken voor je eigen land is een kwestie van `config/*.json` aanpassen.

---

## Snel starten

Op een **verse Fedora KDE / Nobara** of **Raspberry Pi OS (64-bit, desktop)**:

```bash
git clone https://github.com/<jouw-gebruikersnaam>/tvbox.git ~/tvbox && ~/tvbox/install.sh
```

Daarna één keer opnieuw inloggen (of `systemctl --user restart plasma-plasmashell.service`)
en klaar. Het script:

* detecteert je distro (`dnf` of `apt`) en architectuur (`x86_64` / `aarch64`);
* installeert `plasma-bigscreen`, `plasma-remotecontrollers`, `git`, Chromium en
  de Widevine-CDM (voor zover jouw distro die levert);
* kloont de repo naar `~/.local/share/tvbox` en legt **symlinks** aan voor de
  scripts, de plasmoid, de configs, de iconen en de `.desktop`-launchers;
* schakelt de systemd-timers in (lijsten verversen + automatische updates);
* laat je browserprofiel, logins en `~/.config/chromium` volledig met rust.

Opties:

```bash
./install.sh --dry-run        # laten zien wat er gebeurt, niets wijzigen
./install.sh --no-packages    # alleen de gebruikersbestanden, geen sudo
./install.sh --update         # na een git pull: symlinks/configs hergenereren
./uninstall.sh                # alles terugdraaien (back-ups worden teruggezet)
./uninstall.sh --purge        # idem + de repo en gegenereerde bestanden wissen
```

---

## Wat je krijgt

| Onderdeel | Wat het doet |
|---|---|
| **Live tv** | Zenderkiezer met o.a. VRT 1/CANVAS/Ketnet, VTM 1-4, Play, WTV, PBS, Plex live, RTBF Auvio, wedotv, NASA+, Nick Jr. en Cartoon Network (de laatste twee via de YouTube-livestream van de zender) |
| **Radio** | 16 zenders via rechtstreekse streams in een eigen kiosk-speler (`radio-player.html`), met titel/artiest in de bovenbalk |
| **Verder kijken / Nieuw** | Rijen op het startscherm die uit je Chromium-geschiedenis, TVmaze, Stremio en acht streamingdiensten putten |
| **Lokale streaming** | VRT MAX, VTM GO, Play, WTV, RTBF Auvio als tegel |
| **Gratis streaming** | Plex, ARTE, wedotv, NASA+, Internet Archive, Filmzie, Rakuten Viki, Nick Jr., Cartoon Network |
| **Eén tv-app tegelijk** | `tvapp-close-others` sluit het vorige appvenster voor een nieuwe start; radio blijft doorspelen |

Alles is een webapp in Chromium (app-venster, volledig scherm) met één gedeeld
profiel, dus je logins blijven bewaard en er is geen aparte app per dienst nodig.

`plasma-remotecontrollers` (koppeling met een fysieke afstandsbediening) zit op
Fedora niet in de standaardrepo's; het script probeert het pakket te installeren
en gaat verder als dat niet lukt — de tv-box werkt ook met een gewone
toetsenbord/muismodel-afstandsbediening of HDMI-CEC.

---

## Mappenstructuur

```
tvbox/
├── install.sh              # installatie op x86_64 + ARM64 (dnf/apt)
├── uninstall.sh            # terugdraaien, inclusief back-ups
├── config/                 # ← hier pas je zenders aan (JSON)
│   ├── channels.json       # live-tv-zenders
│   ├── radio.json          # radiostations + stream-URL's
│   ├── tiles.json          # tegels op het startscherm (2 rijen)
│   └── settings.json       # prioriteit Vlaamse zenders, limieten, flags
├── pwa/
│   ├── bin/                # webapp-open, tvapp-*, radio-open, *-json, tvbox-json
│   ├── html/radio-player.html
│   └── plasmoid/           # de QML-widgets (homescreen-override + losse widget)
├── desktop-files/          # *.desktop.in sjablonen (worden gerenderd)
├── systemd/                # tvbox-update, verderkijken-refresh, radio-nowplaying, dvd-play
├── icons/                  # zender-/dienstlogo's
└── docs/STATUS.md          # technische geschiedenis en ontwerpkeuzes
```

Na installatie:

```
~/.local/share/tvbox            ← de git-checkout (hier pulled de updater)
~/.local/bin/<scripts>          → symlink naar pwa/bin
~/.config/tvbox/                → symlink naar config/
~/.local/share/plasma/plasmoids/org.kde.bigscreen.homescreen → symlink naar pwa/plasmoid/…
~/.local/share/tvbox/generated/ ← gerenderde .desktop-bestanden en 256/128-iconen
```

Let op: `~/.config/chromium` (profiel, cookies, logins), `~/.cache/verderkijken`
(lijstencache) en `~/.local/share/verderkijken` (state) horen **niet** in de
repo en staan in `.gitignore`.

---

## Forken: je eigen zenders

1. Fork de repo en clone je fork.
2. Pas de JSON aan (reload met `systemctl --user restart plasma-plasmashell.service`,
   of `systemctl --user start verderkijken-refresh.timer` voor de lijsten):

### `config/channels.json` — live-tv

```json
[
  { "name": "NPO 1", "sub": "NPO Start", "color": "#e30613", "url": "https://npo.nl/live/npo-1" }
]
```

* `name` / `sub`: grote en kleine regel op de tegel
* `color`: achtergrondkleur van de tegel (`#rrggbb`)
* `url`: de pagina die in het app-venster opent (liefst de live-pagina van de zender)

### `config/radio.json` — radio

```json
[
  { "id": "npo3fm", "name": "NPO 3FM", "sub": "NL · pop", "color": "#00a1e4", "stream": "https://icecast.omroep.nl/3fm-bb-mp3" }
]
```

De lijst komt bij installatie in `radio-player.html` terecht (via
`install.sh --update`); `id` is de `#hash` waarmee `radio-open <id>` de zender
start. Wil je een logo, zet dan `pwa/html/radio-logos/<id>.svg` neer — ontbreekt
het, dan valt de speler terug op een gekleurde schijf.

### `config/tiles.json` + `desktop-files/` — tegels op het startscherm

```json
{ "name": "NPO Start", "icon": "webapp-npo", "desktop": "WebApp-NPO.desktop" }
```

Maak daarbij `desktop-files/WebApp-NPO.desktop.in`:

```ini
[Desktop Entry]
Type=Application
Name=NPO Start
Exec=@BIN@/webapp-open https://npo.nl/start
Icon=webapp-npo
Terminal=false
Categories=AudioVideo;Video;Network;
```

`@BIN@` wordt bij installatie vervangen door `~/.local/bin`. Zet een logo als
`icons/webapp-npo.png` (512×512; kleinere maten worden automatisch gemaakt).

### Streaminglijsten van "Verder kijken" en "Nieuw"

Die halen hun data uit `pwa/bin/verderkijken-json` en `pwa/bin/nieuw-json`.
Bovenaan staat per dienst een blok `WEB_SOURCES` / `WATCH_PATTERNS`
(erkenning van kijklinkjes) en in `nieuw-json` een `STREAM_PAGES`-tabel. Voeg
daar je eigen dienst toe; de rest van de pipeline is dienst-onafhankelijk.

### Prioriteit

`config/settings.json` bepaalt welke zenders bovenaan de rijen komen:

```json
{ "verderkijken_priority": "VRT MAX,VTM GO,Play,WTV", "nieuw_priority": "VRT MAX,VTM GO,Play" }
```

`install.sh` schrijft dit naar `~/.config/environment.d/50-tvbox.conf`.

---

## x86_64 versus ARM64

| | x86_64 (laptop/mini-pc) | ARM64 (Raspberry Pi 4/5) |
|---|---|---|
| Chromium | Fedora/Nobara-pakket, hardware-decoding waar beschikbaar | `chromium` uit Raspberry Pi OS; `chromium-lib.sh` zet automatisch VAAPI/V4L2-flags |
| Widevine | `chromium-widevine` (Fedora) regelt de CDM | `libwidevinecdm0` (non-free) is nodig, anders spelen VRT MAX/VTM GO niet |
| Plex | Plex HTPC (native flatpak) | geen ARM-build → de tegel opent automatisch de Plex-webapp |
| Verder kijken/Nieuw | volledige functionaliteit | idem, maar de SPA-snapshots (Filmzie/Viki) renderen trager; de widget zelf start nooit een browser |

De architectuurkeuze zit volledig in `install.sh` en `pwa/bin/chromium-lib.sh`;
de QML en de configs zijn voor beide hetzelfde.

---

## Automatische updates

`systemd/tvbox-update.timer` start 2 minuten na het inloggen en daarna elke
6 uur `tvbox-update.service`. Die doet in `~/.local/share/tvbox`:

```
git pull --ff-only
./install.sh --update
```

Dus nieuwe zenders, scripts en QML komen binnen zonder dat je iets hoeft te
doen; Plasma Bigscreen start ondertussen gewoon door (de timer wacht, de service
draait met lage prioriteit). Zelf forceren:

```bash
systemctl --user start tvbox-update.service
journalctl --user -u tvbox-update.service -n 30
```

Heb je zelf lokale wijzigingen in `~/.local/share/tvbox`, dan weigert
`--ff-only` de pull en blijft de tv werken met de huidige versie.

---

## Privacy

* De repo bevat **geen** browserprofielen, cookies, logins, tokens, Wi-Fi-
  gegevens of caches; `.gitignore` blokkeert die categorieën expliciet.
* API-sleutels (TVmaze, YouTube) worden alleen uit je omgeving of uit
  `~/.config/verderkijken/*.json` gelezen — nooit uit de repo.
* StreamURL's en zenderlijsten zijn publieke informatie; je kijkgedrag staat
  alleen lokaal in `~/.config/chromium` en `~/.cache/verderkijken`.
* `uninstall.sh` ruimt alleen op wat `install.sh` heeft neergezet.

Controleer je eigen fork vóór de eerste push:

```bash
git status --short
git grep -nEi "cookie|token|password|api[_-]?key|/home/|192\.168\." || echo "schoon"
```

---

## Problemen oplossen

| Symptoom | Oplossing |
|---|---|
| Zwart scherm na aanpassen QML | `journalctl --user -u plasma-plasmashell -n 50`; nooit `plasma-kwin_wayland` herstarten |
| Tegel opent niets | `~/.local/bin/webapp-open <url>` handmatig draaien en de fout lezen |
| "Widevine vereist" | `chromium-widevine --status` (Fedora) of `libwidevinecdm0` installeren (ARM) |
| Radio start niet | `radio-open radio1` in een terminal; controleer of `radio-player.generated.html` bestaat |
| Er staat nog een "/home/…"-pad in een bestand | Dat hoort niet: meld het als issue, of vervang het door `$HOME` / `@BIN@` |

## Licentie

MIT, behalve de QML die van KDE's `org.kde.bigscreen.homescreen` is afgeleid:
die blijft GPL-2.0-or-later (zie `LICENSE`).
