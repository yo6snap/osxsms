#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Tests of the PSG, the sound chip: what the player hears when a game writes to
it. The test makes its own games: they only send bytes to the PSG.

Run:  python3 Tests/test_sound.py
"""
import array
import importlib.util
import os
import tempfile
import unittest

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TMP = tempfile.TemporaryDirectory()

CYCLES = 262 * 228 / 368  # of the Z80 and of the PSG, in a sample
LOUDEST = 10922           # a channel at volume 0
SILENCE = 0x9F, 0xBF, 0xDF, 0xFF
WAIT = None               # ten samples without a write


def load(*path):
    spec = importlib.util.spec_from_file_location(path[-1], os.path.join(ROOT, *path) + ".py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


bench = load("bench", "bench")


def setUpModule():
    global PLAY
    PLAY, = bench.build(bench.CORE, bench.HERE, TMP.name, ("play",))


def sound(frames, *steps):
    """The samples of a game that sends these bytes to the PSG, with a WAIT where
    there is one, and nothing more."""
    game, pcm = os.path.join(TMP.name, "game.sms"), os.path.join(TMP.name, "sound")
    code = b"\xF3"                                   # di
    for byte in steps:
        if byte is WAIT:
            code += b"\0" * 406                      # nop
        else:
            code += bytes([0x3E, byte, 0xD3, 0x7F])  # ld a, byte; out (0x7F), a
    code += b"\x18\xFE"                              # jr $
    with open(game, "wb") as f:
        f.write(code.ljust(0x8000, b"\0"))
    bench.play(PLAY, {"frames": str(frames), "keys": ""}, game, sound=pcm)
    with open(pcm, "rb") as f:
        return array.array("h", f.read())[::2]       # left only: right is the same


def noise(white, steps):
    """The noise of the chip, as its page on SMS Power! gives it: a register of
    16 bits starts with a single 1, its bit 0 is heard, and it moves right."""
    register, heard = 0x8000, ""
    for _ in range(steps):
        heard += str(register & 1)
        back = (register ^ register >> 3) & 1 if white else register & 1
        register = register >> 1 | back << 15
    return heard


class SoundTest(unittest.TestCase):
    def test_the_noises_are_those_of_the_chip(self):
        for value, white in ((0xE0, False), (0xE4, True)):
            with self.subTest(white=white):
                heard = sound(5, *SILENCE, value, 0xF0)
                first = next(i for i, sample in enumerate(heard) if sample)
                start = first + 1 - heard[first] / LOUDEST
                middles = (int(start + (step + 0.5) * 512 / CYCLES) for step in range(400))
                steps = "".join(str(heard[i] // LOUDEST) for i in middles)
                self.assertEqual(steps, noise(white, 415)[15:])

    def test_the_volumes_of_a_voice_are_heard_one_after_the_other(self):
        # This is how the games speak: a wave too fast for the ear, and new
        # volumes all along the frame
        fast = 0x81, 0x00
        steps = [step for volume in range(16) for step in (0x90 | volume, WAIT)]
        heard = sound(1, *SILENCE, *fast, *steps)
        for volume in range(15):
            first = int((6 * 18 + volume * 1642) / CYCLES) + 2
            with self.subTest(volume=volume):
                self.assertAlmostEqual(sum(heard[first:first + 8]) / 8,
                                       LOUDEST / 2 / 10 ** (volume / 10), delta=LOUDEST / 100)

    def test_a_new_period_counts_in_the_wave_that_is_playing(self):
        slow, fast = (0x8F, 0x3F), (0x81, 0x00)
        heard = sound(1, *SILENCE, *slow, 0x90, WAIT, *fast)
        self.assertIn(set(heard[2:10]), ({0}, {LOUDEST}))
        self.assertAlmostEqual(sum(heard[13:21]) / 8, LOUDEST / 2, delta=LOUDEST / 50)

    def test_a_wave_goes_on_in_silence(self):
        note = *SILENCE, 0x80, 0x02, 0x90, WAIT
        cut, whole = (sound(2, *note, volume, WAIT, 0x90) for volume in (0x9F, 0x90))
        self.assertEqual(max(cut[12:20]), 0)
        self.assertEqual(max(whole[12:20]), LOUDEST)
        self.assertTrue(cut[22:] == whole[22:])

    def test_a_byte_without_bit_7_goes_to_the_same_register(self):
        note = *SILENCE, 0x8E, 0x0F  # the low four bits of a period, then the high six
        for name, start, again, same in (("volume", (*note, 0x9F), 0x02, 0x92),
                                         ("noise", (*SILENCE, 0xF0, 0xE0), 0x04, 0xE4)):
            with self.subTest(name):
                self.assertTrue(sound(3, *start, again) == sound(3, *start, same))
                self.assertFalse(sound(3, *start, again) == sound(3, *start, start[-1]))


if __name__ == "__main__":
    unittest.main()
