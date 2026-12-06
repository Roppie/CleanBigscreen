#!/bin/bash
# chromium-lib.sh — één plek waar we de Chromium-binary en de platform-flags
# bepalen. Wordt gesourced door webapp-open en radio-open.
#
# Fedora/Nobara levert /usr/lib64/chromium-browser/chromium-browser.sh,
# Debian/Raspberry Pi OS levert /usr/bin/chromium (of chromium-browser).
# Zet TVBOX_CHROMIUM in je omgeving om een andere binary te force-eren.
#
# SPDX-License-Identifier: MIT

tvbox_chromium_binary() {
    local candidate
    for candidate in "${TVBOX_CHROMIUM:-}" \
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
tvbox_chromium_arch_flags() {
    case "$(uname -m)" in
        aarch64|arm64)
            printf '%s' "--enable-features=VaapiVideoDecodeLinuxGL,VaapiVideoDecoder --use-gl=egl"
            ;;
        *)
            printf '%s' ""
            ;;
    esac
}
