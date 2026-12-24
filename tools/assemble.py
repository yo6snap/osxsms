#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Assembles the programs of the bench: bench/sky/sky.asm into sky.ihx, next to
it, and bench/copper/copper.asm, with its picture, into copper.ihx. The bench
reads these texts. It needs the assembler of SDCC (brew install sdcc). The bench
does not.

  python3 tools/assemble.py
"""

import os
import struct
import subprocess
import sys
import tempfile
import zlib

BENCH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "bench")
PROGRAMS = ("sky", "copper")


def convert(picture, out):
    """Turns a PNG file of 256 x 192 pixels and 16 colors into what the video
    chip reads: colors.bin, map.bin and tiles.bin, in the folder out."""
    with open(picture, "rb") as f:
        png = f.read()
    chunks, position = {}, 8
    while position < len(png):
        size, kind = struct.unpack_from(">I4s", png, position)
        chunks[kind] = chunks.get(kind, b"") + png[position + 8:position + 8 + size]
        position += size + 12
    rows = zlib.decompress(chunks[b"IDAT"])
    # 4 bits per pixel, with a palette; a row is a filter, then 128 bytes.
    if chunks[b"IHDR"] != struct.pack(">IIBBBBB", 256, 192, 4, 3, 0, 0, 0) or any(rows[::129]):
        sys.exit(f"assemble: {picture}: not a PNG of 256 x 192 pixels and 16 colors, without a filter")

    levels = [value // 85 for value in chunks[b"PLTE"]]
    colors = bytes(r | g << 2 | b << 4 for r, g, b in zip(levels[::3], levels[1::3], levels[2::3]))
    tiles, cells = {}, []
    for y in range(0, 192, 8):
        for x in range(32):
            tile = b""
            for line in range(y, y + 8):
                four = rows[line * 129 + 1 + x * 4:line * 129 + 5 + x * 4]
                pixels = [p for byte in four for p in (byte >> 4, byte & 15)]
                tile += bytes(sum((p >> plane & 1) << 7 - i for i, p in enumerate(pixels))
                              for plane in range(4))
            cells.append(tiles.setdefault(tile, len(tiles)) | 0x0800)  # the second palette
    if len(tiles) > 448:
        sys.exit(f"assemble: {picture}: {len(tiles)} tiles, and the chip has room for 448")
    for name, content in (("colors", colors.ljust(16, b"\0")), ("map", struct.pack("<768H", *cells)),
                          ("tiles", b"".join(tiles))):
        with open(os.path.join(out, name + ".bin"), "wb") as f:
            f.write(content)


def assemble(source, target):
    with tempfile.TemporaryDirectory() as out:
        picture = os.path.splitext(source)[0] + ".png"
        if os.path.exists(picture):
            convert(picture, out)
        relocatable = os.path.join(out, "program.rel")
        subprocess.run(["sdasz80", "-I" + out, "-o", relocatable, source], check=True)
        subprocess.run(["sdldz80", "-n", "-i", target, relocatable], check=True)


if __name__ == "__main__":
    try:
        for name in PROGRAMS:
            program = os.path.join(BENCH, name, name)
            assemble(program + ".asm", program + ".ihx")
    except FileNotFoundError as error:
        sys.exit(f"assemble: {error.filename} is missing: brew install sdcc")
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
