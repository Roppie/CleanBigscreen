#!/usr/bin/env bash
#
# install.sh — zet de CleanBigscreen-setup (Plasma Bigscreen + webapps + widgets) op
# deze machine. Werkt op Fedora/Nobara (dnf) én Debian/Raspberry Pi OS (apt),
# op x86_64 én aarch64.
#
# Gebruik:
#   ./install.sh                 volledige installatie (vraagt sudo voor pakketten)
#   ./install.sh --no-packages   alleen de gebruikersbestanden (geen sudo)
#   ./install.sh --update        herinstalleert symlinks/configs na een git pull
#   ./install.sh --dry-run       laat zien wat er zou gebeuren, wijzigt niets
#   ./install.sh --force         overschrijf ook bestaande niet-symlink-bestanden
#
# Alles wat CleanBigscreen aanraakt staat in je eigen $HOME; niets in /etc behalve de
# pakketten. Bestaande bestanden worden eenmalig geback-upt als
# <naam>.bak-cbs-<datum>.
#
# SPDX-License-Identifier: MIT

set -uo pipefail

REPO_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"
CBS_ROOT="${CBS_ROOT:-$HOME/.local/share/cleanbigscreen}"  # CBS_ROOT: waar de checkout staat
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="$HOME/.local/bin"
APPS_DIR="$DATA_HOME/applications"
ICON_HOME="$DATA_HOME/icons/hicolor"
PLASMOID_DIR="$DATA_HOME/plasma/plasmoids"
SYSTEMD_DIR="$CONFIG_HOME/systemd/user"
ENV_DIR="$CONFIG_HOME/environment.d"
STATE_DIR="$DATA_HOME/verderkijken"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/verderkijken"
GEN_DIR="$DATA_HOME/cleanbigscreen/generated"
STAMP="$(date +%Y%m%d-%H%M)"

DRY=0
DO_PACKAGES=1
MODE="install"

# ---------------------------------------------------------------- hulpjes ----
if [ -t 1 ]; then
    C_OK=$'\033[32m'; C_WARN=$'\033[33m'; C_ERR=$'\033[31m'; C_DIM=$'\033[2m'; C_OFF=$'\033[0m'
else
    C_OK=""; C_WARN=""; C_ERR=""; C_DIM=""; C_OFF=""
fi

ok()   { printf '%s  ok%s  %s\n' "$C_OK" "$C_OFF" "$*"; }
info() { printf '%s  ..%s  %s\n' "$C_DIM" "$C_OFF" "$*"; }
warn() { printf '%s  !!%s  %s\n' "$C_WARN" "$C_OFF" "$*" >&2; }
die()  { printf '%s fout%s  %s\n' "$C_ERR" "$C_OFF" "$*" >&2; exit 1; }

run() {
    if [ "$DRY" -eq 1 ]; then
        printf '%s  zou%s  %s\n' "$C_DIM" "$C_OFF" "$*"
        return 0
    fi
    "$@"
}

# Vervang $2 door een symlink naar $1. Bestaande echte bestanden worden
# één keer geback-upt; bestaande symlinks worden gewoon overschreven.
link_to() {
    local target="$1" link="$2"
    if [ "$DRY" -eq 1 ]; then
        printf '%s  zou%s  %s -> %s\n' "$C_DIM" "$C_OFF" "$link" "$target"
        return 0
    fi
    mkdir -p "$(dirname "$link")"
    if [ -e "$link" ] && [ ! -L "$link" ] && [ "$MODE" = "install" ]; then
        mv "$link" "$link.bak-cbs-$STAMP"
        info "back-up: $link.bak-cbs-$STAMP"
    fi
    ln -sfn "$target" "$link"
}

# ------------------------------------------------------------- argumenten ----
for arg in "$@"; do
    case "$arg" in
        --dry-run)     DRY=1 ;;
        --update)      MODE="update"; DO_PACKAGES=0 ;;
        --no-packages) DO_PACKAGES=0 ;;
        --force)       MODE="install" ;;
        -h|--help)
            sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) die "onbekende optie: $arg (zie --help)" ;;
    esac
done

# ------------------------------------------------------ systeem detecteren ---
ARCH="$(uname -m)"
case "$ARCH" in
    x86_64|amd64)  ARCH=x86_64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    armv7l|armv6l) ARCH=arm32 ;;
esac

DISTRO_ID=""; DISTRO_LIKE=""; DISTRO_NAME="onbekend"
if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    DISTRO_ID="${ID:-}"; DISTRO_LIKE="${ID_LIKE:-}"; DISTRO_NAME="${PRETTY_NAME:-${NAME:-onbekend}}"
fi
PKG=""
if command -v dnf >/dev/null 2>&1; then
    PKG="dnf"
elif command -v apt-get >/dev/null 2>&1; then
    PKG="apt"
fi

echo
echo "  CleanBigscreen installatie"
echo "  ---------------------------------------------"
echo "  distro   : $DISTRO_NAME"
echo "  pakketten: ${PKG:-onbekend (installeer handmatig)}"
echo "  cpu      : $ARCH"
echo "  repo     : $REPO_DIR"
echo "  doelmap  : $CBS_ROOT"
[ "$DRY" -eq 1 ] && echo "  modus    : dry-run (er wordt niets gewijzigd)"
echo

case "$ARCH" in
    x86_64) WEBAPP_ONLY=0 ;;
    arm64|arm32)
        WEBAPP_ONLY=1
        info "ARM gedetecteerd: native apps zonder ARM-build (Plex HTPC) vallen terug op de webapp."
        ;;
esac

# ---------------------------------------------------------------- pakketten --
sudo_ready() {
    # sudo zonder terminal kan alleen als er een geldige sudo-ticket/askpass is
    command -v sudo >/dev/null 2>&1 || return 1
    sudo -n true 2>/dev/null || [ -t 0 ]
}

pkg_install() {
    local pkg
    if [ "$DRY" -eq 0 ] && ! sudo_ready; then
        if [ "${SUDO_WARNED:-0}" -eq 0 ]; then
            SUDO_WARNED=1
            warn "sudo vraagt een wachtwoord en er is geen terminal.
        Sla de pakketten over; installeer ze zelf of draai ./install.sh in een
        gewone terminal (nu overgeslagen: $*)"
        fi
        return 0
    fi
    for pkg in "$@"; do
        case "$PKG" in
            dnf)
                if rpm -q "$pkg" >/dev/null 2>&1; then
                    ok "$pkg is al geïnstalleerd"
                else
                    info "dnf install $pkg"
                    [ "$DRY" -eq 1 ] || sudo dnf install -y "$pkg" || warn "$pkg kon niet geïnstalleerd worden"
                fi
                ;;
            apt)
                if dpkg -s "$pkg" >/dev/null 2>&1; then
                    ok "$pkg is al geïnstalleerd"
                else
                    info "apt install $pkg"
                    [ "$DRY" -eq 1 ] || sudo apt-get install -y "$pkg" || warn "$pkg kon niet geïnstalleerd worden"
                fi
                ;;
            *)
                warn "geen pakketbeheerder gevonden; installeer $pkg zelf"
                return 0
                ;;
        esac
    done
}

# Het pakket levert plasma-bigscreen-wayland (niet 'plasma-bigscreen'), dus we
# kijken zowel naar de pakketnaam als naar de binaries.
have_bigscreen() {
    case "$PKG" in
        dnf) rpm -q plasma-bigscreen >/dev/null 2>&1 && return 0 ;;
        apt) dpkg -s plasma-bigscreen >/dev/null 2>&1 && return 0 ;;
    esac
    local c
    for c in plasma-bigscreen plasma-bigscreen-wayland plasma-bigscreen-x11; do
        command -v "$c" >/dev/null 2>&1 && return 0
    done
    return 1
}

install_packages() {
    [ "$DO_PACKAGES" -eq 0 ] && { info "pakketten overgeslagen (--update/--no-packages)"; return 0; }
    command -v sudo >/dev/null 2>&1 || { warn "geen sudo: installeer de pakketten zelf"; return 0; }

    case "$PKG" in
        dnf)
            info "pakketlijst verversen (dnf)"
            [ "$DRY" -eq 1 ] || sudo dnf makecache -q >/dev/null 2>&1 || true
            pkg_install plasma-bigscreen git chromium curl
            # Widevine: Fedora levert de CDM niet mee. Nobara heeft
            # chromium-widevine-helper (downloadt de CDM + hook in Chromium).
            pkg_install chromium-widevine-helper || true
            ;;
        apt)
            info "pakketlijst verversen (apt)"
            [ "$DRY" -eq 1 ] || sudo apt-get update -qq || true
            pkg_install plasma-bigscreen git chromium curl
            # Widevine (zit in non-free; op Raspberry Pi OS is dit de enige
            # manier om DRM-streams te spelen).
            pkg_install libwidevinecdm0 || \
                warn "libwidevinecdm0 niet gevonden — DRM-streams (VRT MAX/VTM GO) werken dan niet.
        Fedora:  sudo dnf install chromium-widevine-helper
        Pi OS:   sudo apt install libwidevinecdm0   (non-free repo aanzetten)"
            ;;
        *)
            warn "onbekende distro: sla pakketten over"
            ;;
    esac

    # Optioneel: deze mogen ontbreken zonder dat CleanBigscreen stopt.
    case "$PKG" in
        dnf)
            pkg_install kdotool ImageMagick || true
            # Remotecontroller-ondersteuning zit op Fedora niet in de standaard-
            # repo's (alleen in de plasma-remotecontrollers COPR). Optioneel.
            pkg_install plasma-remotecontrollers || true
            ;;
        apt)
            pkg_install kdotool imagemagick plasma-remotecontrollers || true
            ;;
    esac

    if ! command -v kdotool >/dev/null 2>&1; then
        warn "kdotool ontbreekt: 'één tv-app tegelijk' werkt dan niet optimaal
        (Fedora: sudo dnf install kdotool | Debian: bouw https://github.com/jinliu/kdotool)"
    fi
    if ! have_bigscreen; then
        warn "plasma-bigscreen is niet gevonden. Op Raspberry Pi OS bestaat het
        pakket (nog) niet; installeer dan plasma-desktop en start de
        bigscreen-sessie handmatig. De rest van deze installatie werkt wel."
    fi
}

# ---------------------------------------------------------- repo naar $HOME --
prepare_repo() {
    if [ "$REPO_DIR" = "$CBS_ROOT" ]; then
        ok "repo staat al op zijn plaats ($CBS_ROOT)"
    elif [ -d "$CBS_ROOT/.git" ] && [ -d "$REPO_DIR/.git" ]; then
        # Bestaande checkout: neem nieuwe commits uit de bron over zolang dat
        # een fast-forward is. Zo werkt install.sh ook vanuit een losse clone
        # (bv. ~/cleanbigscreen-src) zonder de checkout te overschrijven.
        local branch
        branch="$(git -C "$REPO_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo HEAD)"
        if [ "$DRY" -eq 1 ]; then
            info "zou bestaande checkout in $CBS_ROOT bijwerken"
        elif git -C "$CBS_ROOT" fetch --quiet "$REPO_DIR" "$branch" 2>/dev/null \
             && git -C "$CBS_ROOT" merge --ff-only --quiet FETCH_HEAD 2>/dev/null; then
            ok "bestaande checkout bijgewerkt tot $(git -C "$CBS_ROOT" rev-parse --short HEAD)"
        else
            warn "bestaande checkout in $CBS_ROOT kon niet bijgewerkt worden (geen fast-forward?).
        Draai \`git -C $CBS_ROOT status\` of verplaats de map en installeer opnieuw."
        fi
    elif [ -d "$CBS_ROOT/.git" ]; then
        ok "bestaande checkout in $CBS_ROOT blijft staan (updates via git pull)"
    elif [ -d "$REPO_DIR/.git" ]; then
        info "klonen naar $CBS_ROOT"
        run git clone --quiet "$REPO_DIR" "$CBS_ROOT" || die "kon de repo niet klonen"
    else
        warn "$REPO_DIR is geen git-repo (zip-download?); ik kopieer de bestanden.
        Automatische updates werken dan niet."
        run mkdir -p "$CBS_ROOT"
        run cp -a "$REPO_DIR/." "$CBS_ROOT/"
    fi
    run mkdir -p "$CBS_ROOT"
}

# --------------------------------------------------------------- symlinks ----
link_scripts() {
    local f name
    run mkdir -p "$BIN_DIR"
    for f in "$CBS_ROOT"/pwa/bin/*; do
        [ -f "$f" ] || continue
        name="$(basename "$f")"
        link_to "$f" "$BIN_DIR/$name"
        [ "$DRY" -eq 1 ] || chmod +x "$f" 2>/dev/null || true
    done
    # De plasmoid draait de scripts via ~/.local/bin; zorg dat dat in PATH zit
    # voor grafische sessies die via een display manager starten.
    if ! printf '%s' "${PATH}" | tr ':' '\n' | grep -qx "$BIN_DIR"; then
        info "$BIN_DIR staat niet in PATH van deze shell (voor Plasma maakt dat niet uit)"
    fi
}

link_plasmoids() {
    local p
    for p in "$CBS_ROOT"/pwa/plasmoid/*; do
        [ -d "$p" ] || continue
        link_to "$p" "$PLASMOID_DIR/$(basename "$p")"
    done
}

link_config() {
    link_to "$CBS_ROOT/config" "$CONFIG_HOME/cleanbigscreen"
    run mkdir -p "$STATE_DIR" "$CACHE_DIR"
}

link_systemd() {
    local u
    run mkdir -p "$SYSTEMD_DIR"
    for u in "$CBS_ROOT"/systemd/*.service "$CBS_ROOT"/systemd/*.timer; do
        [ -f "$u" ] || continue
        link_to "$u" "$SYSTEMD_DIR/$(basename "$u")"
    done
    if [ "$DRY" -eq 1 ]; then
        printf '%s  zou%s  systemctl --user daemon-reload + timers aanzetten\n' "$C_DIM" "$C_OFF"
        return 0
    fi
    systemctl --user daemon-reload 2>/dev/null || warn "systemctl --user daemon-reload faalde (geen sessie?)"
    systemctl --user enable --now verderkijken-refresh.timer 2>/dev/null || \
        warn "verderkijken-refresh.timer niet ingeschakeld"
    systemctl --user enable --now radio-nowplaying.service 2>/dev/null || \
        warn "radio-nowplaying.service niet ingeschakeld"
    if [ -d "$CBS_ROOT/.git" ]; then
        systemctl --user enable --now cleanbigscreen-update.timer 2>/dev/null || \
            warn "cleanbigscreen-update.timer niet ingeschakeld"
    fi
}

link_icons() {
    local icon size src
    run mkdir -p "$GEN_DIR/icons" "$ICON_HOME/512x512/apps"
    for src in "$CBS_ROOT"/icons/*.png; do
        [ -f "$src" ] || continue
        icon="$(basename "$src" .png)"
        link_to "$src" "$ICON_HOME/512x512/apps/$icon.png"
        for size in 256 128 64; do
            run mkdir -p "$GEN_DIR/icons/${size}x${size}" "$ICON_HOME/${size}x${size}/apps"
            if command -v magick >/dev/null 2>&1; then
                [ "$DRY" -eq 1 ] || magick "$src" -resize "${size}x${size}" "$GEN_DIR/icons/${size}x${size}/$icon.png" 2>/dev/null || true
            elif command -v convert >/dev/null 2>&1; then
                [ "$DRY" -eq 1 ] || convert "$src" -resize "${size}x${size}" "$GEN_DIR/icons/${size}x${size}/$icon.png" 2>/dev/null || true
            else
                [ "$DRY" -eq 1 ] || cp "$src" "$GEN_DIR/icons/${size}x${size}/$icon.png"
            fi
            if [ "$DRY" -eq 0 ] && [ -f "$GEN_DIR/icons/${size}x${size}/$icon.png" ]; then
                link_to "$GEN_DIR/icons/${size}x${size}/$icon.png" "$ICON_HOME/${size}x${size}/apps/$icon.png"
            fi
        done
    done
    [ "$DRY" -eq 1 ] && return 0
    command -v gtk-update-icon-cache >/dev/null 2>&1 && \
        gtk-update-icon-cache -f -t "$ICON_HOME" >/dev/null 2>&1 || true
}

# Oude, handgemaakte launchers van vóór de repo (andere bestandsnaam, zelfde
# dienst) zouden anders dubbel in de app-lijst staan. We verplaatsen ze één keer
# naar een back-up in plaats van ze te wissen.
cleanup_legacy() {
    local legacy
    local legacy_plasmoid="$PLASMOID_DIR/org.<legacy>.verderkijken"
    if [ -d "$legacy_plasmoid" ] && [ ! -L "$legacy_plasmoid" ]; then
        if [ "$DRY" -eq 1 ]; then
            printf '%s  zou%s  oude plasmoid org.<legacy>.verderkijken opruimen\n' "$C_DIM" "$C_OFF"
        else
            mv "$legacy_plasmoid" "$legacy_plasmoid.bak-cbs-$STAMP"
            info "oude plasmoid weg: org.<legacy>.verderkijken (back-up bewaard)"
        fi
    fi
    for legacy in WebApp-PlayGO6443.desktop WebApp-WTV2056.desktop WebApp-RedBullTV0440.desktop \
                  WebApp-RakutenTVFree.desktop WebApp-RakutenTVFree.desktop.disabled; do
        [ -e "$APPS_DIR/$legacy" ] || continue
        [ -L "$APPS_DIR/$legacy" ] && continue
        if [ "$DRY" -eq 1 ]; then
            printf '%s  zou%s  oude launcher %s opruimen\n' "$C_DIM" "$C_OFF" "$legacy"
        else
            mv "$APPS_DIR/$legacy" "$APPS_DIR/$legacy.bak-cbs-$STAMP"
            info "oude launcher weg: $legacy (back-up bewaard)"
        fi
    done
}

# De .desktop-bestanden worden gerenderd (paden zijn machine-afhankelijk) en
# daarna gesymlinkt, zodat een git pull + install --update meteen effect heeft.
render_desktop_files() {
    local tpl out name
    run mkdir -p "$GEN_DIR/applications" "$APPS_DIR"
    for tpl in "$CBS_ROOT"/desktop-files/*.desktop.in; do
        [ -f "$tpl" ] || continue
        name="$(basename "$tpl" .in)"
        out="$GEN_DIR/applications/$name"
        if [ "$DRY" -eq 1 ]; then
            printf '%s  zou%s  %s renderen\n' "$C_DIM" "$C_OFF" "$name"
        else
            sed -e "s|@BIN@|$BIN_DIR|g" \
                -e "s|@HOME@|$HOME|g" \
                -e "s|@DATA@|$DATA_HOME|g" \
                -e "s|@REPO@|$CBS_ROOT|g" \
                "$tpl" > "$out"
            chmod 644 "$out"
        fi
        link_to "$out" "$APPS_DIR/$name"
    done
    [ "$DRY" -eq 1 ] && return 0
    command -v update-desktop-database >/dev/null 2>&1 && \
        update-desktop-database "$APPS_DIR" >/dev/null 2>&1 || true
    command -v kbuildsycoca6 >/dev/null 2>&1 && \
        kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
}

# De radiospeler is een statische HTML-pagina met de zenderlijst erin. We
# genereren een kopie waarin die lijst uit config/radio.json komt, zodat een
# fork alleen de JSON hoeft aan te passen.
render_radio_player() {
    local src="$CBS_ROOT/pwa/html/radio-player.html"
    local json="$CBS_ROOT/config/radio.json"
    local out="$CBS_ROOT/pwa/html/radio-player.generated.html"
    if [ "$DRY" -eq 1 ]; then
        printf '%s  zou%s  %s genereren uit radio.json\n' "$C_DIM" "$C_OFF" "$(basename "$out")"
        return 0
    fi
    [ -f "$src" ] || { warn "radio-player.html ontbreekt"; return 0; }
    if python3 - "$src" "$json" "$out" <<'CBS_RADIO_PY'
import json
import sys

src, cfgpath, out = sys.argv[1], sys.argv[2], sys.argv[3]
html = open(src, encoding="utf-8").read()
try:
    rows = json.load(open(cfgpath, encoding="utf-8"))
except Exception as exc:
    print("radio.json onleesbaar: %s" % exc, file=sys.stderr)
    raise SystemExit(1)

lines = []
for row in rows:
    if not isinstance(row, dict):
        continue
    stream = row.get("stream") or row.get("url") or ""
    if not stream or not row.get("id"):
        continue
    lines.append(
        "  { id: %s, name: %s, sub: %s, color: %s, url: %s }"
        % (json.dumps(row.get("id", ""), ensure_ascii=False),
           json.dumps(row.get("name", ""), ensure_ascii=False),
           json.dumps(row.get("sub", ""), ensure_ascii=False),
           json.dumps(row.get("color", "#333333"), ensure_ascii=False),
           json.dumps(stream, ensure_ascii=False))
    )

marker = "/*CBS_STATIONS*/ STATIONS_FALLBACK"
if marker not in html:
    print("marker niet gevonden in radio-player.html", file=sys.stderr)
    raise SystemExit(1)
html = html.replace(marker, "[\n" + ",\n".join(lines) + "\n]")
open(out, "w", encoding="utf-8").write(html)
print("radiospeler: %d zenders" % len(lines))
CBS_RADIO_PY
    then
        ok "radiospeler gegenereerd ($(basename "$out"))"
    else
        warn "radiospeler kon niet gegenereerd worden; de fallback-lijst blijft werken"
    fi
}

# Vertalingen: de QML gebruikt i18nd("cleanbigscreen", "<Engels>"). Het
# .mo-bestand komt in ~/.local/share/locale/<taal>/LC_MESSAGES/, waar KF6::I18n
# het vanzelf vindt. Zo blijft de interface Nederlands op een Nederlandse
# desktop en Engels op een Engelse.
install_translations() {
    local po lang out
    [ -d "$CBS_ROOT/locale" ] || return 0
    for po in "$CBS_ROOT"/locale/*.po; do
        [ -f "$po" ] || continue
        lang="$(basename "$po" .po)"
        out="$DATA_HOME/locale/$lang/LC_MESSAGES/cleanbigscreen.mo"
        if [ "$DRY" -eq 1 ]; then
            printf '%s  zou%s  %s vertalen -> %s\n' "$C_DIM" "$C_OFF" "$lang" "$out"
            continue
        fi
        run mkdir -p "$(dirname "$out")"
        if python3 "$CBS_ROOT/tools/po2mo.py" "$po" "$out" >/dev/null 2>&1; then
            ok "vertaling $lang geïnstalleerd"
        else
            warn "vertaling $lang kon niet gecompileerd worden (blijft Engels)"
        fi
    done
}

# --------------------------------------------------- instellingen (env vars) --
write_environment() {
    local out="$ENV_DIR/50-cleanbigscreen.conf" json
    json="$CBS_ROOT/config/settings.json"
    run mkdir -p "$ENV_DIR"
    if [ "$DRY" -eq 1 ]; then
        printf '%s  zou%s  %s schrijven uit settings.json\n' "$C_DIM" "$C_OFF" "$out"
        return 0
    fi
    {
        echo "# Gegenereerd door CleanBigscreen install.sh uit config/settings.json"
        echo "# Niet bewerken: pas $json aan en draai install.sh --update"
        python3 - "$json" <<'PY'
import json, sys
try:
    cfg = json.load(open(sys.argv[1], encoding="utf-8"))
except Exception as exc:
    print("# settings.json onleesbaar: %s" % exc)
    raise SystemExit(0)
mapping = {
    "verderkijken_priority": "VERDERKIJKEN_PRIORITY",
    "nieuw_priority": "NIEUW_PRIORITY",
    "nieuw_priority_max": "NIEUW_PRIORITY_MAX",
    "verderkijken_limit": "VERDERKIJKEN_LIMIT",
}
for key, env in mapping.items():
    value = cfg.get(key)
    if value is None or str(value).strip() == "":
        continue
    print('%s="%s"' % (env, str(value).replace('"', '')))
extra = str(cfg.get("extra_chromium_flags", "")).strip()
if extra:
    print('CBS_CHROMIUM_FLAGS="%s"' % extra.replace('"', ''))
PY
    } > "$out"
    ok "omgevingsvariabelen: $out"
}

# --------------------------------------------------------------- afronden ----
summary() {
    echo
    ok "installatie klaar"
    echo
    echo "  Volgende stappen"
    echo "  ---------------------------------------------"
    echo "  1. Herstart de shell (of log opnieuw in) zodat Plasma de nieuwe"
    echo "     plasmoid en de omgevingsvariabelen ziet:"
    echo "       systemctl --user restart plasma-plasmashell.service"
    echo "     (nooit plasma-kwin_wayland herstarten: dan verlies je het scherm)"
    echo "  2. Eerste keer inloggen bij de streamingdiensten: open de tegel"
    echo "     een keer en log aan. De logins blijven in ~/.config/chromium."
    echo "  3. Zenders/tegels aanpassen:"
    echo "       \$EDITOR $CONFIG_HOME/cleanbigscreen/channels.json"
    echo "       \$EDITOR $CONFIG_HOME/cleanbigscreen/radio.json"
    echo "       \$EDITOR $CONFIG_HOME/cleanbigscreen/tiles.json"
    echo "     Daarna de widgets verversen:"
    echo "       systemctl --user restart plasma-plasmashell.service"
    echo
    case "$ARCH" in
        arm64|arm32)
            echo "  ARM-notities"
            echo "  ---------------------------------------------"
            echo "  * Widevine: zonder libwidevinecdm0 werken VRT MAX/VTM GO niet."
            echo "  * Chromium krijgt automatisch VAAPI/V4L2-flags (chromium-lib.sh)."
            echo "  * Plex HTPC heeft geen ARM-build: de tegel opent de Plex-webapp."
            echo
            ;;
    esac
    if [ -d "$CBS_ROOT/.git" ]; then
        echo "  Automatische updates: cleanbigscreen-update.timer (elke 6 uur + 2 min na boot)"
        echo "  Nu forceren:          systemctl --user start cleanbigscreen-update.service"
        echo
    fi
}

main() {
    install_packages
    prepare_repo
    link_scripts
    link_plasmoids
    link_config
    link_systemd
    link_icons
    cleanup_legacy
    render_desktop_files
    render_radio_player
    install_translations
    write_environment
    [ "$DRY" -eq 1 ] || mkdir -p "$STATE_DIR" "$CACHE_DIR"
    summary
}

main "$@"
