#!/usr/bin/env python3
# po2mo.py — zet een .po-bestand om naar een .mo zonder gettext-tools.
#
# Waarom: op een verse Raspberry Pi OS of Fedora staat msgfmt er niet altijd op,
# en dan zou de Nederlandse vertaling stil wegvallen. Het .mo-formaat is simpel
# genoeg om het zelf te schrijven; dit script gebruikt alleen de standaardlib.
#
# Gebruik: po2mo.py <in.po> <uit.mo>
#
# SPDX-License-Identifier: MIT
import ast
import struct
import sys


def parse_po(path):
    """Return {msgid: msgstr}. Regel-voor-regel, dus ook meerregelige strings."""
    entries = {}
    msgid, msgstr = [], []
    field = None

    def flush():
        nonlocal msgid, msgstr
        key = "".join(msgid)
        value = "".join(msgstr)
        if key or value:
            entries[key] = value
        msgid, msgstr = [], []

    with open(path, encoding="utf-8") as handle:
        for raw in handle:
            line = raw.strip()
            if not line or line.startswith("#"):
                if line == "":
                    flush()
                continue
            if line.startswith("msgid "):
                if msgstr:
                    flush()
                field = "id"
                msgid.append(ast.literal_eval(line[6:]))
            elif line.startswith("msgstr "):
                field = "str"
                msgstr.append(ast.literal_eval(line[7:]))
            elif line.startswith('"'):
                (msgid if field == "id" else msgstr).append(ast.literal_eval(line))
            elif line.startswith("msgctxt "):
                # msgctxt wordt hier niet gebruikt; negeren we liever dan fout doen.
                field = None
    flush()
    return entries


def write_mo(entries, path):
    """Schrijf een GNU .mo-bestand (little endian, zonder hash-tabel)."""
    items = sorted(entries.items())
    key_blob = b""
    val_blob = b""
    key_table = []
    val_table = []

    for key, value in items:
        key_raw = key.encode("utf-8")
        key_table.append((len(key_raw), len(key_blob)))
        key_blob += key_raw + b"\x00"

    for _, value in items:
        val_raw = value.encode("utf-8")
        val_table.append((len(val_raw), len(val_blob)))
        val_blob += val_raw + b"\x00"

    count = len(items)
    key_tab_offset = 28
    val_tab_offset = key_tab_offset + 8 * count
    keys_offset = val_tab_offset + 8 * count
    vals_offset = keys_offset + len(key_blob)

    with open(path, "wb") as handle:
        handle.write(struct.pack("<7I", 0x950412DE, 0, count,
                                 key_tab_offset, val_tab_offset, 0, keys_offset))
        for length, pos in key_table:
            handle.write(struct.pack("<2I", length, keys_offset + pos))
        for length, pos in val_table:
            handle.write(struct.pack("<2I", length, vals_offset + pos))
        handle.write(key_blob)
        handle.write(val_blob)


def main():
    if len(sys.argv) != 3:
        print("gebruik: po2mo.py <in.po> <uit.mo>", file=sys.stderr)
        return 2
    entries = parse_po(sys.argv[1])
    if "Content-Type" not in entries.get("", ""):
        entries[""] = (
            "Content-Type: text/plain; charset=UTF-8\n"
            "Content-Transfer-Encoding: 8bit\n"
        )
    write_mo(entries, sys.argv[2])
    print("po2mo: %d teksten -> %s" % (len(entries) - 1, sys.argv[2]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
