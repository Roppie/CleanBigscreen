#!/usr/bin/env bash
#
# uninstall.sh — haalt de CleanBigscreen-installatie weg en zet de back-ups terug.
#
# Verwijdert alleen symmetlinks die naar $CBS_ROOT wijzen (of, met --purge,
# ook de repo zelf). Je Chromium-profiel, logins en caches blijven staan, tenzij
# je --purge meegeeft.
#
# Gebruik: ./uninstall.sh [--dry-run] [--purge]
#
# SPDX-License-Identifier: MIT

set -uo pipefail

CBS_ROOT="${CBS_ROOT:-$HOME/.local/share/cleanbigscreen}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="$HOME/.local/bin"
APPS_DIR="$DATA_HOME/applications"
ICON_HOME="$DATA_HOME/icons/hicolor"
PLASMOID_DIR="$DATA_HOME/plasma/plasmoids"
SYSTEMD_DIR="$CONFIG_HOME/systemd/user"
GEN_DIR="$DATA_HOME/cleanbigscreen"

DRY=0; PURGE=0
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY=1 ;;
        --purge)   PURGE=1 ;;
        -h|--help) sed -n '2,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "onbekende optie: $arg" >&2; exit 2 ;;
    esac
done

doit() { if [ "$DRY" -eq 1 ]; then echo "  zou: $*"; else "$@"; fi; }

echo "CleanBigscreen verwijderen (repo: $CBS_ROOT)"

# 1. systemd-units uitzetten en weghalen
for unit in verderkijken-refresh.timer verderkijken-refresh.service \
            cleanbigscreen-update.timer cleanbigscreen-update.service \
            radio-nowplaying.service dvd-play.service; do
    if [ -e "$SYSTEMD_DIR/$unit" ]; then
        [ "$DRY" -eq 1 ] || systemctl --user disable --now "$unit" >/dev/null 2>&1 || true
        if [ -L "$SYSTEMD_DIR/$unit" ]; then
            doit rm -f "$SYSTEMD_DIR/$unit"
        fi
    fi
done
[ "$DRY" -eq 1 ] || systemctl --user daemon-reload >/dev/null 2>&1 || true

# 2. alle symlinks die naar de repo wijzen opruimen
clean_links() {
    local dir="$1" link
    [ -d "$dir" ] || return 0
    for link in "$dir"/*; do
        [ -L "$link" ] || continue
        case "$(readlink "$link")" in
            "$CBS_ROOT"/*) doit rm -f "$link" ;;
        esac
    done
}
for dir in "$BIN_DIR" "$APPS_DIR" "$SYSTEMD_DIR" "$PLASMOID_DIR" \
           "$ICON_HOME"/512x512/apps "$ICON_HOME"/256x256/apps "$ICON_HOME"/128x128/apps \
           "$GEN_DIR"/applications "$GEN_DIR"/icons/* ; do
    clean_links "$dir"
done

# 3. config-symlink
[ -L "$CONFIG_HOME/cleanbigscreen" ] && doit rm -f "$CONFIG_HOME/cleanbigscreen"

# 4. back-ups terugzetten
restore_backups() {
    local dir="$1" bak
    for bak in "$dir"/*.bak-cbs-*; do
        [ -e "$bak" ] || continue
        local orig="${bak%%.bak-cbs-*}"
        if [ ! -e "$orig" ]; then
            echo "  terug: $(basename "$orig")"
            doit mv "$bak" "$orig"
        fi
    done
}
for dir in "$BIN_DIR" "$APPS_DIR" "$SYSTEMD_DIR" "$PLASMOID_DIR"; do
    restore_backups "$dir"
done

# 5. optioneel: repo + gegenereerde bestanden
if [ "$PURGE" -eq 1 ]; then
    echo "  verwijder $GEN_DIR"
    doit rm -rf "$GEN_DIR"
    echo "  verwijder $CBS_ROOT"
    doit rm -rf "$CBS_ROOT"
    echo "  (je streaminglogins in ~/.config/chromium blijven staan)"
fi

[ "$DRY" -eq 1 ] || { command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -f -t "$ICON_HOME" >/dev/null 2>&1; }
echo "klaar. Herstart de shell: systemctl --user restart plasma-plasmashell.service"
