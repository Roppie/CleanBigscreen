#!/bin/bash
# tvapp-lib.sh — gedeelde classificatie van "tv-app"-vensters.
#
# Chromium zet op Wayland niet altijd dezelfde class:
#   * --app windows (webapp-open)        -> chrome-<url>-Default
#   * PWA's (--app-id)                   -> chrome-<app-id>-Default
#   * --class=WebApp-... (Play/RedBull)  -> WebApp-PlayGO6443
#   * YouTube-webapp                     -> chrome-www.youtube.com_tv-Default
# Daarom matchen we op alle drie de vormen. Een gewoon browservenster heeft
# een lege class en blijft dus staan.
#
# SPDX-License-Identifier: MIT

tvapp_class_of() {
    kdotool getwindowclassname "$1" 2>/dev/null
}

tvapp_is_tvapp_class() {
    local cls="$1"
    case "$cls" in
        chrome-*-Default) return 0 ;;   # webapp / PWA
        webapp-*|WebApp-*) return 0 ;;  # expliciete --class van Chromium
        "Plex HTPC"|*PlexHTPC*) return 0 ;;  # native Plex HTPC (X11)
    esac
    return 1
}

# Radio speelt door: die heeft een eigen profiel en moet blijven staan.
tvapp_is_radio_class() {
    case "$1" in
        *radio-player.html*) return 0 ;;
    esac
    return 1
}
