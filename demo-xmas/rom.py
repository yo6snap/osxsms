#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Makes the 32 KB of a cartridge from what the linker wrote, with the checksum that
the American console looks for.

  python3 rom.py copper-xmas.ihx copper-xmas.sms
"""

import sys

if len(sys.argv) != 3:
    sys.exit(__doc__)
rom, used = bytearray(0x8000), 0
with open(sys.argv[1]) as f:
    for line in f:
        record = bytes.fromhex(line.strip()[1:])
        if sum(record) & 255:
            sys.exit("rom: %s is damaged" % sys.argv[1])
        size, address, kind = record[0], record[1] << 8 | record[2], record[3]
        if kind == 0:
            rom[address:address + size] = record[4:4 + size]
            used += size
if len(rom) > 0x8000:
    sys.exit("rom: the program is too long")
total = sum(rom[:0x7FF0]) & 0xFFFF
rom[0x7FFA], rom[0x7FFB] = total & 255, total >> 8
with open(sys.argv[2], "wb") as f:
    f.write(rom)
print("%s: %d bytes used out of %d" % (sys.argv[2], used, len(rom)))
