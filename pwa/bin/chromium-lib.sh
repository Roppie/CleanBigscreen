#!/bin/bash
# chromium-lib.sh — één plek waar we de Chromium-binary en de platform-flags
# bepalen. Wordt gesourced door webapp-open en radio-open.
#
# Fedora/Nobara levert /usr/lib64/chromium-browser/chromium-browser.sh,
# Debian/Raspberry Pi OS levert /usr/bin/chromium (of chromium-browser).
# Zet CBS_CHROMIUM in je omgeving om een andere binary te force-eren.
#
# SPDX-License-Identifier: MIT

cbs_chromium_binary() {
    local candidate
    for candidate in "${CBS_CHROMIUM:-}" \
                     /usr/lib64/chromium-browser/chromium-browser.sh \
                     /usr/bin/chromium-browser \
                     /usr/bin/chromium \
                     /usr/bin/chromium-browser-stable; do
        [ -n "$candidate" ] && [ -x "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    done
    candidate="$(command -v chromium 2>/dev/null || command -v chromium-browser 2>/dev/null || true)"
    [ -n "$candidate" ] && { printf '%s\n' "$candidate"; return 0; }
    return 1
}

# Extra Chromium-flags per architectuur. Op ARM (Raspberry Pi 4/5) is er geen
# Widevine-CDM van Google voor deze build, dus daar is hardware-decoding via
# V4L2/VAAPI de enige manier om 1080p vlot te trekken. Op x86_64 verandert er
# niets: daar draait de snelle standaardconfiguratie.
cbs_chromium_arch_flags() {
    case "$(uname -m)" in
        aarch64|arm64)
            printf '%s' "--enable-features=VaapiVideoDecodeLinuxGL,VaapiVideoDecoder --use-gl=egl"
            ;;
        *)
            printf '%s' ""
            ;;
    esac
}

# Extra flags uit settings.json (veld extra_chromium_flags), via
# ~/.config/environment.d/50-cleanbigscreen.conf of gewoon in je omgeving.
cbs_chromium_extra_flags() {
    printf '%s' "${CBS_CHROMIUM_FLAGS:-}"
}

# Waar staat de checkout? $CBS_ROOT wint; anders leiden we het af uit de plek
# van dit script (pwa/bin/…) zodat een repo die niet in ~/.local/share/
# cleanbigscreen staat ook werkt; anders de standaardlocatie.
cbs_root() {
    if [ -n "${CBS_ROOT:-}" ]; then
        printf '%s' "$CBS_ROOT"
        return 0
    fi
    local here
    here="$(dirname "$(readlink -f "$0")")"
    if [ -d "$here/../../config" ]; then
        (cd "$here/../.." && pwd)
        return 0
    fi
    printf '%s' "$HOME/.local/share/cleanbigscreen"
}

# Taal van de KDE-sessie als BCP-47-tag (nl-NL, en-GB, …). Leeg/C/POSIX wordt
# Engels, want dat is de standaardtaal van CleanBigscreen.
cbs_lang_tag() {
    local tag="${LANGUAGE:-${LC_ALL:-${LANG:-}}}"
    tag="${tag%%:*}"        # LANGUAGE="nl_NL:nl" -> nl_NL
    case "$tag" in
        ""|C|POSIX|C.UTF-8|c.utf8) tag="en" ;;
    esac
    tag="${tag%%.*}"        # .utf8 eraf
    tag="${tag%%@*}"        # @euro eraf
    tag="${tag//_/-}"       # nl_NL -> nl-NL
    [ -n "$tag" ] || tag="en"
    printf '%s' "$tag"
}

# Chromium bewaart zijn taal in het profiel: een webapp blijft dus in de oude
# taal staan nadat je KDE van Nederlands naar Engels (of omgekeerd) zet. Daarom
# geven we de taal altijd expliciet mee.
cbs_chromium_lang_flag() {
    printf -- '--lang=%s' "$(cbs_lang_tag)"
}

# Geen "wil je deze pagina vertalen?"-bubbel boven een tv-app. Die verschijnt
# zodra de browsertaal afwijkt van de paginataal (onze pagina's zijn Engels, de
# tv staat op Nederlands), en op een tv wil je daar niet met een
# afstandsbediening doorheen moeten.
#
# Op Fedora/Nobara plakt de distributiewrapper (/usr/lib64/chromium-browser/
# chromium-browser.sh) zelf al een --disable-features=… aan de opdrachtregel;
# Chromium houdt daarvan maar één lijst over, dus deze flag alleen is niet
# genoeg. Daarom zetten we de vertaalhulp ook uit in het profiel zelf:
# Preferences -> translate.enabled = false (dat is dezelfde schakelaar als
# Instellingen -> Talen -> "Vertalen aanbieden").
cbs_chromium_ui_flags() {
    printf '%s' "--disable-features=Translate,TranslateUI"
}

# cbs_chromium_disable_translate <profielmap> — eenmalig en idempotent.
# Doet niets als python3 ontbreekt of als Preferences onleesbaar is (dan laten
# we het bestand liever met rust dan het te overschrijven).
cbs_chromium_disable_translate() {
    local profile="${1:-}"
    [ -n "$profile" ] || return 0
    command -v python3 >/dev/null 2>&1 || return 0
    python3 - "$profile/Default/Preferences" <<'PY' 2>/dev/null || true
import json, os, sys

path = sys.argv[1]
data = {}
if os.path.exists(path):
    try:
        with open(path, "r", encoding="utf-8") as fh:
            data = json.load(fh)
    except Exception:
        sys.exit(0)
if not isinstance(data, dict):
    sys.exit(0)
level = data.get("translate")
if not isinstance(level, dict):
    level = {}
if level.get("enabled") is False and level.get("blocked_languages") == "en":
    sys.exit(0)
level["enabled"] = False
level["blocked_languages"] = "en"
data["translate"] = level
os.makedirs(os.path.dirname(path), exist_ok=True)
with open(path, "w", encoding="utf-8") as fh:
    json.dump(data, fh)
PY
}

# De huidige Plasma-achtergrond als kleine, wazige JPEG — de spellen gebruiken
# hem als achtergrond (?bg=), zodat het speelveld op de echte TV-achtergrond
# lijkt te zweven in plaats van in een zwart vlak te staan.
#
# Geeft niets terug (exit 1) als er geen wallpaper in de config staat of als
# ImageMagick ontbreekt; de spellen hebben altijd hun eigen donkere achtergrond
# als fallback. Het resultaat wordt gecachet in ~/.cache/cleanbigscreen en pas
# opnieuw gemaakt als het origineel nieuwer is.
cbs_games_background() {
    local cfg img out cache
    cfg="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
    [ -r "$cfg" ] || return 1
    img="$(sed -n 's/^Image=//p' "$cfg" | tail -n 1)"
    [ -n "$img" ] || return 1
    img="${img#file://}"
    # een wallpaper-pakket is een map; neem daar de eerste afbeelding uit
    if [ -d "$img" ]; then
        img="$(find "$img" -maxdepth 2 -type f \
               \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
               2>/dev/null | head -n 1)"
    fi
    [ -n "$img" ] && [ -f "$img" ] || return 1
    command -v convert >/dev/null 2>&1 || return 1

    cache="${XDG_CACHE_HOME:-$HOME/.cache}/cleanbigscreen"
    out="$cache/games-background.jpg"
    mkdir -p "$cache" 2>/dev/null || return 1
    if [ ! -f "$out" ] || [ "$img" -nt "$out" ]; then
        # wazig + opgehaald in helderheid/verzadiging: veel Plasma-achtergronden
        # zijn erg donker en zouden achter het donkere spel helemaal wegvallen.
        # De spellen zijn er doorzichtig overheen getekend, dus hij moet echt
        # zichtbaar zijn (Nobara-wolken zijn bijna zwart).
        convert "$img" -resize 640x360^ -gravity center -extent 640x360 \
                -blur 0x3 -modulate 148,162 -brightness-contrast 6x4 \
                -quality 84 "$out" 2>/dev/null || return 1
    fi
    [ -f "$out" ] && printf '%s\n' "$out"
}
