#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the demos: they build, a console can start them, and their messages
tell the truth.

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

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
DEMOS = (("demo", "copper"), ("demo-xmas", "copper-xmas"))


def read(demo, name):
    with open(os.path.join(ROOT, demo, name)) as f:
        return f.read()


def load_art(demo):
    spec = importlib.util.spec_from_file_location("art", os.path.join(ROOT, demo, "art.py"))
    art = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(art)
    return art


def count_bars(source):
    return len(re.findall(r"^\s+bar_end\s+\d", source, re.M))


class DemoTest(unittest.TestCase):
    @unittest.skipUnless(shutil.which("sdasz80") and shutil.which("sdldz80"), "SDCC is not installed")
    def test_they_build_and_a_console_can_start_them(self):
        for demo, name in DEMOS:
            with self.subTest(demo), tempfile.TemporaryDirectory() as folder:
                copy = shutil.copytree(os.path.join(ROOT, demo), os.path.join(folder, "demo"),
                                       ignore=shutil.ignore_patterns("build", "config.mk", "*.sms"))
                for command in ("./configure", "make"):
                    subprocess.run([command], cwd=copy, check=True, capture_output=True)
                with open(os.path.join(copy, name + ".sms"), "rb") as f:
                    rom = f.read()
                self.assertEqual(len(rom), 0x8000)
                self.assertEqual(rom[0x7FF0:0x7FF8], b"TMR SEGA")
                self.assertEqual(int.from_bytes(rom[0x7FFA:0x7FFC], "little"), sum(rom[:0x7FF0]) & 0xFFFF)
                self.assertEqual(rom[0x7FFF], 0x4C)

    def test_the_message_tells_the_truth(self):
        art = load_art("demo")
        voices = re.findall(r"\.dw\s+voice_\w+,(\d+)", read("demo", "voice.asm"))
        music = re.findall(r"\.d([bw])([^;\n]+)", read("demo", "music.asm"))
        message = read("demo", "message.txt")
        for fact in (
            "%d COPPER BARS" % count_bars(read("demo", "copper.asm")),
            "%d STARS, %d SPEEDS" % (len(art.stars()), len(art.STAR_SPEEDS)),
            "%d SPRITES" % sum(last - first for _, first, last in art.SPRITE_ROWS),
            "%d SAMPLES" % (2 * sum(map(int, voices))),
            "MUSIC IN %d BYTES" % sum(" bw".index(size) * len(data.split(",")) for size, data in music),
            "%d CYCLES" % (262 * 228),
        ):
            self.assertIn(fact, message)

    def test_the_message_tells_the_truth_at_christmas_too(self):
        art = load_art("demo-xmas")
        message = read("demo-xmas", "message.txt")
        for fact in (
            "%d SNOWFLAKES" % art.STARS,
            "%d SHAPES" % len(art.FLAKES),
            "%d BARS" % count_bars(read("demo-xmas", "copper-xmas.asm")),
        ):
            self.assertIn(fact, message)


if __name__ == "__main__":
    unittest.main()
