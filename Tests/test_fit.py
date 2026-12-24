#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the place of the picture in its view: the largest whole multiple
that fits, on several displays and in windows. No game is needed.

Run:  python3 Tests/test_fit.py
"""
import os
import subprocess
import tempfile
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
OSXSMS = os.path.join(HERE, "..", "osxsms")
TMP = tempfile.TemporaryDirectory()
DRIVER = os.path.join(TMP.name, "fit_driver")


def setUpModule():
    subprocess.run(["xcrun", "clang", "-std=gnu99", "-g", "-O1", "-Wall", "-Wextra", "-Werror",
                    "-fsanitize=address,undefined", "-fno-sanitize-recover=all",
                    "-I", OSXSMS, os.path.join(HERE, "fit_driver.c"), os.path.join(OSXSMS, "fit.c"),
                    "-o", DRIVER], check=True)


class FitTest(unittest.TestCase):
    def fit(self, width, height, hidden_rows=0):
        """How many times the picture fits, and the rows above and below it."""
        view = [str(n) for n in (width, height, hidden_rows)]
        r = subprocess.run([DRIVER, *view], capture_output=True, text=True)
        self.assertEqual(r.returncode, 0, r.stderr)
        x, y, w, h = map(int, r.stdout.split())
        self.assertEqual((w % 256, h % 192, w // 256), (0, 0, h // 192), "not a whole multiple")
        self.assertLessEqual(abs(width - w - 2 * x), 1, "not in the middle of the width")
        return w // 256, height - y - h, y

    def test_displays(self):
        self.assertEqual(self.fit(1920, 1080), (5, 60, 60))
        self.assertEqual(self.fit(2560, 1440), (7, 48, 48))
        self.assertEqual(self.fit(5120, 2880), (15, 0, 0))

    def test_camera(self):
        """A MacBook Pro of 14 inches, whose picture is in the middle, and one of 16 inches, where the
        camera would hide the top of it."""
        self.assertEqual(self.fit(3024, 1964, 64), (9, 118, 118))
        self.assertEqual(self.fit(3456, 2234, 74), (11, 74, 48))

    def test_windows(self):
        self.assertEqual(self.fit(1536, 1152), (6, 0, 0))
        self.assertEqual(self.fit(1535, 1152), (5, 96, 96))
        self.assertEqual(self.fit(1536, 1151), (5, 95, 96))
        self.assertEqual(self.fit(256, 192), (1, 0, 0))

    def test_no_size_yet(self):
        self.assertEqual(self.fit(0, 0)[0], 1)


if __name__ == "__main__":
    unittest.main()
