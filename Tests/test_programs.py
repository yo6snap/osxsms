#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the programs of the bench: what the bench plays comes from their
sources, a console can start them, and a damaged file is refused.

Run:  python3 Tests/test_programs.py
Without the assembler of SDCC, the first test is skipped.
"""
import importlib.util
import os
import shutil
import tempfile
import unittest

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SKY = os.path.join(ROOT, "bench", "sky", "sky")
COPPER = os.path.join(ROOT, "bench", "copper", "copper")


def load(*path):
    spec = importlib.util.spec_from_file_location(path[-1], os.path.join(ROOT, *path) + ".py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


bench = load("bench", "bench")
assemble = load("tools", "assemble")


class ProgramsTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.file = os.path.join(folder.name, "new.ihx")

    @unittest.skipUnless(shutil.which("sdasz80") and shutil.which("sdldz80"), "SDCC is not installed")
    def test_they_come_from_their_sources(self):
        for program in (SKY, COPPER):
            with self.subTest(program):
                assemble.assemble(program + ".asm", self.file)
                self.assertEqual(bench.rom(self.file), bench.rom(program + ".ihx"), "python3 tools/assemble.py")

    def test_a_console_can_start_them(self):
        for program in (SKY, COPPER):
            with self.subTest(program):
                rom = bench.rom(program + ".ihx")
                self.assertEqual(len(rom), 0x8000)
                self.assertEqual(rom[0x7FF0:0x7FF8], b"TMR SEGA")
                self.assertEqual(int.from_bytes(rom[0x7FFA:0x7FFC], "little"), sum(rom[:0x7FF0]) & 0xFFFF)
                self.assertEqual(rom[0x7FFF], 0x4C)

    def test_another_picture_is_refused(self):
        bench.write_png(self.file, 256, 192, bytes(256 * 192 * 3))
        with self.assertRaises(SystemExit) as refusal:
            assemble.convert(self.file, os.path.dirname(self.file))
        self.assertIn("not a PNG of 256 x 192 pixels and 16 colors", str(refusal.exception))

    def test_a_damaged_file_is_refused(self):
        with open(SKY + ".ihx") as f:
            text = f.read()
        for wrong in (text.replace("C38B", "C38A", 1), text.replace("\n", "0\n", 1), text[:-3],
                      ":0180000000007F\n", "hello\n"):
            self.assertNotEqual(wrong, text)
            with open(self.file, "w") as f:
                f.write(wrong)
            with self.assertRaises(bench.Failure):
                bench.rom(self.file)


if __name__ == "__main__":
    unittest.main()
