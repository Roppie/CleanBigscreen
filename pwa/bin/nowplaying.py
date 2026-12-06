#!/usr/bin/env python3
"""Schrijft nowplaying.js met titel/artiest van de zender die op dit moment speelt.

De browser zelf mag geen Icy-MetaData-header sturen (CORS-preflight), daarom
leest dit hulpje de ICY-stream uit en schrijft het resultaat als JS-bestand dat
de lokale speler via een <script>-tag inleest.

De VRT-streams (quantumcast) sturen afwisselend de zendernaam, een slogan en de
echte titel. We lezen daarom meerdere blokken, negeren de ruis en onthouden de
laatste bruikbare titel een tijdje (de blokken komen maar om de paar seconden).
"""
import json
import os
import re
import subprocess
import sys
import time
import urllib.request

HOME = os.path.expanduser("~")
BASE = os.path.join(HOME, ".local/share/verderkijken")
STATE = os.path.join(BASE, "nowplaying.state")
OUT = os.path.join(BASE, "nowplaying.js")

STREAMS = {
    "radio1": "https://icecast.vrtcdn.be/radio1-high.mp3",
    "radio2": "https://icecast.vrtcdn.be/ra2vlb-high.mp3",
    "klara": "https://icecast.vrtcdn.be/klara-high.mp3",
    "stubru": "https://icecast.vrtcdn.be/stubru-high.mp3",
    "mnm": "https://icecast.vrtcdn.be/mnm-high.mp3",
    "ketnet": "https://icecast.vrtcdn.be/ketnetradio-high.mp3",
    "radio1classics": "https://icecast.vrtcdn.be/radio1_classics-high.mp3",
    "klaracontinuo": "https://icecast.vrtcdn.be/klaracontinuo-high.mp3",
    "tijdloze": "https://icecast.vrtcdn.be/stubru_tijdloze-high.mp3",
    "qmusic": "https://streams.radio.dpgmedia.cloud/redirect/qmusic_be/mp3",
    "joe": "https://streams.radio.dpgmedia.cloud/redirect/joe_fm/mp3",
    "nostalgie": "https://playerservices.streamtheworld.com/api/livestream-redirect/NOSTALGIEWHATAFEELING.mp3",
    "willy": "https://streams.radio.dpgmedia.cloud/redirect/willy_be/mp3",
    "topradio": "https://str.topradio.be/topradio.mp3",
    "clubfm": "https://www.clubfmserver.be/radioclubfm.mp3",
    "vbro": "https://streams.radiohuis.com/vbro",
}

# De VRT-streams zetten om de beurt de zendernaam (en soms een slogan) in
# StreamTitle. Die waarden zeggen niets over het liedje en negeren we.
NAMES = {
    "radio1": ["radio 1", "radio één", "radio een"],
    "radio2": ["radio 2", "radio twee"],
    "klara": ["klara"],
    "stubru": ["studio brussel", "stubru"],
    "mnm": ["mnm"],
    "ketnet": ["ketnet", "ketnet hits"],
    "radio1classics": ["radio 1 classics", "radio 1 klassiekers"],
    "klaracontinuo": ["klara continuo"],
    "tijdloze": ["de tijdloze", "tijdloze", "studio brussel"],
}
SLOGANS = {
    "radio1": ["alles begint bij luisteren"],
    "mnm": ["make life sing"],
}

# Onthoud de laatst gevonden titel; de metadata herhaalt zich maar traag.
LAST = {"station": "", "text": "", "ts": 0.0}
KEEP_SECONDS = 300


def norm(text):
    return " ".join(text.replace("\x00", " ").split())


def is_noise(station, text):
    t = norm(text).lower()
    if len(t) < 3 or not re.search(r"[a-z0-9]", t):
        return True
    for slogan in SLOGANS.get(station, []):
        if slogan in t:
            return True
    if station not in NAMES:          # DPG/StreamTheWorld leveren nette titels
        return False
    variants = [t, t[4:]] if t.startswith("vrt ") else [t]
    for v in variants:
        for tok in NAMES[station]:
            if v == tok or v.startswith(tok + " ") or v.startswith(tok + " -") \
                    or v.startswith(tok + " \u2013"):
                return True
    return False


def read_title(url, station, timeout=26):
    """Lees ICY-metadata tot de deadline en geef de laatste bruikbare titel."""
    req = urllib.request.Request(url, headers={
        "User-Agent": "Mozilla/5.0 (X11; Linux x86_64)",
        "Icy-MetaData": "1",
    })
    deadline = time.time() + timeout
    best = ""
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        metaint = int(resp.headers.get("icy-metaint") or 0)
        if not metaint:
            return ""
        while time.time() < deadline:
            resp.read(metaint)
            size = resp.read(1)
            if not size:
                break
            n = size[0]
            block = resp.read(n * 16) if n else b""
            if not block:
                continue
            m = re.search(rb"StreamTitle='(.*?)';", block)
            if not m:
                continue
            text = norm(m.group(1).decode("utf8", "replace"))
            if text and not is_noise(station, text):
                best = text
    return best


def radio_running():
    try:
        r = subprocess.run(["pgrep", "-f", "webapps/radi[o]"], capture_output=True)
        return r.returncode == 0
    except Exception:
        return True


def read_state():
    try:
        with open(STATE) as f:
            return f.read().strip()
    except OSError:
        return ""


def write_out(station, text):
    payload = {"id": station, "text": text, "ts": int(time.time())}
    tmp = OUT + ".tmp"
    with open(tmp, "w") as f:
        f.write("window.__RADIO_NP = %s;\n" % json.dumps(payload, ensure_ascii=False))
    os.replace(tmp, OUT)


def once():
    station = read_state()
    if not station or station not in STREAMS:
        LAST.update(station=station or "", text="", ts=0.0)
        write_out(station or "", "")
        return
    if not radio_running():
        LAST.update(station=station, text="", ts=0.0)
        write_out(station, "")
        return
    try:
        text = read_title(STREAMS[station], station)
    except Exception:
        text = ""
    now = time.time()
    if text:
        LAST.update(station=station, text=text, ts=now)
    elif LAST["station"] == station and now - LAST["ts"] < KEEP_SECONDS:
        text = LAST["text"]           # metadata kwam even niet mee: oude titel
    else:
        text = ""
    write_out(station, text)


if __name__ == "__main__":
    if "--loop" in sys.argv:
        while True:
            try:
                once()
            except Exception:
                pass
            time.sleep(2)
    else:
        once()
