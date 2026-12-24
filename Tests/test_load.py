#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the loader: which files make a game, and why the others do not. The
emulator changes games with it, so a file that it refuses must leave the game
loaded before. No game is needed.

Run:  python3 Tests/test_load.py
"""
import io
import os
import random
import subprocess
import tempfile
import unittest
import zipfile
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
CORE = os.path.join(HERE, "..", "osxsms", "emu")
TMP = tempfile.TemporaryDirectory()
DRIVER = os.path.join(TMP.name, "load_driver")

random.seed(2)
GAME = random.randbytes(3 * 0x4000)   # 48k
OTHER = random.randbytes(2 * 0x4000)  # 32k, the smallest game
SIZE = "the file does not have the size of a game"


def setUpModule():
    includes = [arg for folder in ("common", "cpu", "vm", "sound", "host")
                for arg in ("-isystem", os.path.join(CORE, folder))]
    subprocess.run(["xcrun", "clang", "-std=gnu99", "-g", "-O1", "-Wall", "-Wextra", "-Werror",
                    "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
                    "-DLSB_FIRST", "-DALIGN_DWORD", *includes,
                    os.path.join(HERE, "load_driver.c"),
                    os.path.join(CORE, "host", "saves.c"), os.path.join(CORE, "host", "zip.c"),
                    "-lz", "-o", DRIVER], check=True)


def file(name, data):
    path = os.path.join(TMP.name, name)
    with open(path, "wb") as f:
        f.write(data)
    return path


def archive(name, data):
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        z.writestr(name, data)
    return out.getvalue()


def loaded(data):
    return "loaded %d %08x" % (len(data) // 0x4000, zlib.crc32(data))


def refused(reason, kept=b""):
    return "%s, kept %08x" % (reason, zlib.crc32(kept) if kept else 0)


class LoadTest(unittest.TestCase):
    def load(self, *paths):
        r = subprocess.run([DRIVER, *paths], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        return r.stdout.splitlines()

    # What must load

    def test_raw(self):
        self.assertEqual(self.load(file("game.sms", GAME)), [loaded(GAME)])

    def test_smallest(self):
        self.assertEqual(self.load(file("game.sms", OTHER)), [loaded(OTHER)])

    def test_header_of_512_bytes(self):
        self.assertEqual(self.load(file("game.sms", bytes(512) + GAME)), [loaded(GAME)])

    def test_zip(self):
        self.assertEqual(self.load(file("game.zip", archive("game.sms", GAME))), [loaded(GAME)])

    def test_biggest(self):
        big = random.randbytes(0x400000)  # 256 pages of 16k
        self.assertEqual(self.load(file("big.sms", big)), [loaded(big)])
        self.assertEqual(self.load(file("big.sms", bytes(512) + big)), [loaded(big)])
        self.assertEqual(self.load(file("big.zip", archive("game.sms", big))), [loaded(big)])

    # What must be refused, with the right reason

    def test_too_small(self):
        self.assertEqual(self.load(file("small.sms", OTHER[:-1])), [refused(SIZE)])
        # 63 blocks of 512 bytes: an odd number, so the first one is a header
        self.assertEqual(self.load(file("small.sms", bytes(512) + OTHER[:-1024])), [refused(SIZE)])
        self.assertEqual(self.load(file("empty.sms", b"")), [refused(SIZE)])
        self.assertEqual(self.load(file("too-big.sms", bytes(0x400000 + 0x4000))), [refused(SIZE)])
        self.assertEqual(self.load(file("small.zip", archive("game.sms", OTHER[:0x4000]))),
                         [refused(SIZE)])

    def test_game_gear(self):
        self.assertEqual(self.load(file("game.sms", GAME), file("other.GG", OTHER)),
                         [loaded(GAME), refused("it is a game for the Game Gear, another console", GAME)])

    def test_not_a_file(self):
        self.assertEqual(self.load(os.path.join(TMP.name, "missing.sms")),
                         [refused("cannot read the file")])
        os.makedirs(os.path.join(TMP.name, "folder.sms"), exist_ok=True)
        self.assertEqual(self.load(os.path.join(TMP.name, "folder.sms")),
                         [refused("cannot read the file")])

    def test_reason_of_the_zip_reader(self):
        data = bytearray(archive("game.sms", GAME))
        data[2000] ^= 0xFF
        self.assertEqual(self.load(file("damaged.zip", data)), [refused("the game is damaged")])
        self.assertEqual(self.load(file("other.zip", archive("README.txt", GAME))),
                         [refused("no .sms file inside")])
        self.assertEqual(self.load(file("game.zip", GAME)),
                         [refused("not a zip file, or a damaged one")])

    # What the emulator needs to change games

    def test_the_game_before_stays(self):
        damaged = bytearray(archive("game.sms", OTHER))
        damaged[2000] ^= 0xFF
        self.assertEqual(self.load(file("first.sms", GAME),
                                   file("damaged.zip", damaged),
                                   os.path.join(TMP.name, "missing.sms"),
                                   file("small.sms", OTHER[:-1]),
                                   file("second.zip", archive("game.sms", OTHER))),
                         [loaded(GAME),
                          refused("the game is damaged", GAME),
                          refused("cannot read the file", GAME),
                          refused(SIZE, GAME),
                          loaded(OTHER)])


if __name__ == "__main__":
    unittest.main()
