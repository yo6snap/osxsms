#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the regions of the console: the values of the American one, and the
European one refused while it is in the backlog. No game is needed.

Run:  python3 Tests/test_region.py
"""
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
CORE = os.path.join(HERE, "..", "osxsms", "emu")
TMP = tempfile.TemporaryDirectory()
DRIVER = os.path.join(TMP.name, "region_driver")


def setUpModule():
    includes = [arg for folder in ("common", "cpu", "vm", "sound", "host")
                for arg in ("-isystem", os.path.join(CORE, folder))]
    subprocess.run(["xcrun", "clang", "-std=gnu99", "-g", "-O1", "-Wall", "-Wextra", "-Werror",
                    "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
                    "-DLSB_FIRST", "-DALIGN_DWORD", *includes,
                    os.path.join(HERE, "region_driver.c"), os.path.join(CORE, "vm", "region.c"),
                    "-o", DRIVER], check=True)


class RegionTest(unittest.TestCase):
    def test_regions(self):
        r = subprocess.run([DRIVER], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stdout.splitlines(), [
            "us: 3579545 Hz, 228 cycles a line, 262 lines, 59.9227 frames a second, overseas, "
            "the V counter of vdp.c",
            "the European console is not emulated yet",
        ])


if __name__ == "__main__":
    unittest.main()
