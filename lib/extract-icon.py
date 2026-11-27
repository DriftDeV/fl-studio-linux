#!/usr/bin/env python3
"""Estrae l'icona più grande da un eseguibile Windows (PE) e la salva come PNG.

Uso: python3 -I extract-icon.py FL64.exe output.png
Codici di uscita: 0 = PNG scritto; 2 = icona trovata solo in formato BMP (output.ico scritto
al posto del PNG); 1 = nessuna icona.
Solo libreria standard: nessuna dipendenza.
"""
import struct
import sys

RT_ICON, RT_GROUP_ICON = 3, 14


def parse_pe(data):
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe:pe + 4] != b"PE\0\0":
        raise ValueError("not a PE file")
    nsec = struct.unpack_from("<H", data, pe + 6)[0]
    optsize = struct.unpack_from("<H", data, pe + 20)[0]
    opt = pe + 24
    magic = struct.unpack_from("<H", data, opt)[0]
    ddir = opt + (112 if magic == 0x20B else 96)
    rsrc_rva = struct.unpack_from("<I", data, ddir + 2 * 8)[0]
    secs = []
    sec = opt + optsize
    for i in range(nsec):
        vsize, va, rawsize, rawptr = struct.unpack_from("<IIII", data, sec + i * 40 + 8)
        secs.append((va, max(vsize, rawsize), rawptr))

    def rva2off(rva):
        for va, size, raw in secs:
            if va <= rva < va + size:
                return rva - va + raw
        raise ValueError("rva out of range")

    return rva2off(rsrc_rva), rva2off


def entries(data, base, off):
    named, ids = struct.unpack_from("<HH", data, off + 12)
    for i in range(named + ids):
        name, target = struct.unpack_from("<II", data, off + 16 + i * 8)
        yield name, target


def resources(data, base, rva2off, rtype):
    """{id: bytes} per il tipo di risorsa indicato (prima lingua disponibile)."""
    out = {}
    for name, target in entries(data, base, base):
        if name != rtype or not target & 0x80000000:
            continue
        for rid, t2 in entries(data, base, base + (target & 0x7FFFFFFF)):
            if not t2 & 0x80000000:
                continue
            for _lang, t3 in entries(data, base, base + (t2 & 0x7FFFFFFF)):
                rva, size = struct.unpack_from("<II", data, base + t3)
                off = rva2off(rva)
                out[rid] = data[off:off + size]
                break
    return out


def main():
    src, dst = sys.argv[1], sys.argv[2]
    with open(src, "rb") as f:
        data = f.read()
    base, rva2off = parse_pe(data)
    groups = resources(data, base, rva2off, RT_GROUP_ICON)
    icons = resources(data, base, rva2off, RT_ICON)
    if not groups:
        return 1
    grp = groups[sorted(groups)[0]]          # gruppo principale dell'applicazione
    count = struct.unpack_from("<H", grp, 4)[0]
    best = None
    for i in range(count):
        w, h, colors, _r, planes, bpp, size, icon_id = struct.unpack_from("<BBBBHHIH", grp, 6 + i * 14)
        w, h = w or 256, h or 256
        img = icons.get(icon_id)
        if img is None:
            continue
        key = (w * h, bpp)
        if best is None or key > best[0]:
            best = (key, img, (w, h, colors, planes, bpp))
    if best is None:
        return 1
    _, img, (w, h, colors, planes, bpp) = best
    if img[:8] == b"\x89PNG\r\n\x1a\n":
        with open(dst, "wb") as f:
            f.write(img)
        return 0
    # Immagine BMP: scrive un .ico con una sola immagine (convertibile con magick).
    ico = struct.pack("<HHH", 0, 1, 1) + struct.pack(
        "<BBBBHHII", w % 256, h % 256, colors, 0, planes, bpp, len(img), 22) + img
    with open(dst.rsplit(".", 1)[0] + ".ico", "wb") as f:
        f.write(ico)
    return 2


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as e:  # noqa: BLE001
        print(f"extract-icon: {e}", file=sys.stderr)
        sys.exit(1)
