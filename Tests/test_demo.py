#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the demo: it builds, a console can start it, and its message tells
the truth.

Run:  python3 Tests/test_demo.py
Without the assembler of SDCC, the first test is skipped.
"""
import importlib.util
import os
import re
import shutil
import subprocess
import tempfile
import unittest

DEMO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "demo")


def read(name):
    with open(os.path.join(DEMO, name)) as f:
        return f.read()


class DemoTest(unittest.TestCase):
    @unittest.skipUnless(shutil.which("sdasz80") and shutil.which("sdldz80"), "SDCC is not installed")
    def test_it_builds_and_a_console_can_start_it(self):
        with tempfile.TemporaryDirectory() as folder:
            copy = shutil.copytree(DEMO, os.path.join(folder, "demo"),
                                   ignore=shutil.ignore_patterns("build", "config.mk", "*.sms"))
            for command in ("./configure", "make"):
                subprocess.run([command], cwd=copy, check=True, capture_output=True)
            with open(os.path.join(copy, "copper.sms"), "rb") as f:
                rom = f.read()
        self.assertEqual(len(rom), 0x8000)
        self.assertEqual(rom[0x7FF0:0x7FF8], b"TMR SEGA")
        self.assertEqual(int.from_bytes(rom[0x7FFA:0x7FFC], "little"), sum(rom[:0x7FF0]) & 0xFFFF)
        self.assertEqual(rom[0x7FFF], 0x4C)

    def test_the_message_tells_the_truth(self):
        spec = importlib.util.spec_from_file_location("art", os.path.join(DEMO, "art.py"))
        art = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(art)
        voices = re.findall(r"\.dw\s+voice_\w+,(\d+)", read("voice.asm"))
        music = re.findall(r"\.d([bw])([^;\n]+)", read("music.asm"))
        message = read("message.txt")
        for fact in (
            "%d COPPER BARS" % len(re.findall(r"^\s+bar_end\s+\d", read("copper.asm"), re.M)),
            "%d STARS, %d SPEEDS" % (len(art.stars()), len(art.STAR_SPEEDS)),
            "%d SPRITES" % sum(last - first for _, first, last in art.SPRITE_ROWS),
            "%d SAMPLES" % (2 * sum(map(int, voices))),
            "MUSIC IN %d BYTES" % sum(" bw".index(size) * len(data.split(",")) for size, data in music),
            "%d CYCLES" % (262 * 228),
        ):
            self.assertIn(fact, message)


if __name__ == "__main__":
    unittest.main()
