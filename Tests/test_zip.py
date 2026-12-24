#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the zip reader, on archives made here. No game is needed.

Run:  python3 Tests/test_zip.py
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
TMP = tempfile.TemporaryDirectory()
DRIVER = os.path.join(TMP.name, "zip_driver")

random.seed(1)
GAME = bytes(random.choice(b"\x00\x3e\xcd\xff") for _ in range(0xC000))  # 48k, compressible
OTHER = bytes(reversed(GAME))


def setUpModule():
    subprocess.run(["xcrun", "clang", "-std=gnu99", "-g", "-O1", "-Wall", "-Wextra", "-Werror",
                    "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
                    os.path.join(HERE, "zip_driver.c"), "-lz", "-o", DRIVER], check=True)


class Pipe(io.BytesIO):
    """An output that cannot go back, so that zipfile writes the sizes after the data."""
    def seekable(self):
        return False

    def tell(self):
        raise OSError

    seek = None


def archive(*files, method=zipfile.ZIP_DEFLATED, comment=b"", out=None):
    """A zip file in memory."""
    out = out or io.BytesIO()
    with zipfile.ZipFile(out, "w", method) as z:
        for name, data in files:
            z.writestr(name, data)
        z.comment = comment
    return out.getvalue()


def driver(command, data, *more, name="game.zip"):
    path = os.path.join(TMP.name, name)
    with open(path, "wb") as f:
        f.write(data)
    return subprocess.run([DRIVER, command, path, *more], capture_output=True, text=True)


class ZipTest(unittest.TestCase):
    def opens(self, data, game=GAME):
        r = driver("open", data)
        self.assertEqual((r.returncode, r.stdout.split()), (0, ["%08x" % zlib.crc32(game), str(len(game))]), r.stderr)

    def fails(self, data, reason):
        r = driver("open", data)
        self.assertEqual(r.returncode, 1, r.stderr)
        self.assertTrue(r.stderr.rstrip().endswith(reason), r.stderr)

    # What must open

    def test_deflated(self):
        self.opens(archive(("game.sms", GAME)))

    def test_stored(self):
        self.opens(archive(("game.sms", GAME), method=zipfile.ZIP_STORED))

    def test_folder_capitals_and_accents(self):
        self.opens(archive(("Jeux d’été/GAME [v1.0].SMS", GAME)))

    def test_among_other_files(self):
        self.opens(archive(("README.txt", b"hello"), ("manual.pdf", OTHER), ("game.sms", GAME), comment=b"PK\x05\x06 a comment"))

    def test_first_game_wins(self):
        self.opens(archive(("a.sms", GAME), ("b.sms", OTHER)))

    def test_sizes_after_the_data(self):
        data = archive(("game.sms", GAME), out=Pipe())
        self.assertEqual(data[6] & 8, 8)  # the flag that says so
        self.opens(data)

    def test_zipped_by_the_finder(self):
        folder = os.path.join(TMP.name, "Finder")
        os.makedirs(folder, exist_ok=True)
        with open(os.path.join(folder, "game.sms"), "wb") as f:
            f.write(GAME)
        subprocess.run(["xattr", "-w", "com.apple.metadata:test", "x" * 40, f.name], check=True)
        path = os.path.join(TMP.name, "finder.zip")
        subprocess.run(["ditto", "-c", "-k", "--sequesterRsrc", "--keepParent", folder, path], check=True)
        with open(path, "rb") as f:
            data = f.read()
        self.assertIn(b"__MACOSX/Finder/._game.sms", data)
        self.opens(data)

    # What must be refused, with the right reason

    def test_hidden_twin_is_not_a_game(self):
        self.opens(archive(("__MACOSX/._game.sms", OTHER), ("game.sms", GAME)))
        self.fails(archive(("__MACOSX/._game.sms", OTHER)), "no .sms file inside")

    def test_no_game(self):
        self.fails(archive(("README.txt", b"hello"), ("sms", GAME)), "no .sms file inside")
        self.fails(archive(), "no .sms file inside")

    def test_not_a_zip(self):
        self.fails(GAME, "not a zip file, or a damaged one")
        self.fails(b"PK", "not a zip file, or a damaged one")
        self.fails(b"", "cannot read the file")

    def test_password(self):
        data = bytearray(archive(("game.sms", GAME)))
        data[data.index(b"PK\x01\x02") + 8] |= 1
        self.fails(bytes(data), "the game is protected by a password")

    def test_other_compression(self):
        self.fails(archive(("game.sms", GAME), method=zipfile.ZIP_LZMA), "unsupported compression method")

    def test_bomb(self):
        self.fails(archive(("game.sms", bytes(64 << 20))), "the .sms file does not have the size of a game")

    def test_damaged_game(self):
        data = bytearray(archive(("game.sms", GAME)))
        data[2000] ^= 0xFF
        self.fails(bytes(data), "the game is damaged")

    # What must never crash, nor return a wrong game

    def test_every_truncation(self):
        r = driver("truncate", archive(("game.sms", GAME[:0x1000])))
        self.assertEqual((r.returncode, r.stdout), (0, "opened 0, wrong 0\n"), r.stderr[-2000:])

    def test_random_damage(self):
        for data in (archive(("a.txt", b"x"), ("game.sms", GAME[:0x400])), archive(("game.sms", GAME[:0x40]), method=zipfile.ZIP_STORED)):
            r = driver("corrupt", data, "100000")
            self.assertEqual(r.returncode, 0, r.stderr[-2000:])
            self.assertTrue(r.stdout.endswith("wrong 0\n"), r.stdout)


if __name__ == "__main__":
    unittest.main()
