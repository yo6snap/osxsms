<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# The bench

The core of the emulator alone, played by scripts and compared with its
references. It proves that a change of the core changes nothing, or shows what
it changes ([ADR 0012](../docs/adr/0012-proof.md)).

```sh
python3 tools/fetch.py                  # once: the test files, outside the repository
python3 bench/bench.py check            # every test, on each slice, in about 47 seconds
python3 bench/bench.py record NAME      # new references, in a commit that says why
python3 bench/bench.py show NAME HEAD   # PNG and WAV, next to those of HEAD
```

- `zexdoc` and `zexall` are the Z80 instruction exercisers of Frank D. Cringle.
  `zex.c` runs them on the Z80 of the core alone, about 15 seconds each. ZEXALL
  also checks the undocumented flags, and the core fails some of them: the
  reference keeps which ones.
- `sms-vdp-test` is SMS VDP Test, by FluBBa: 55 tests of the video chip, of its
  ports, its counters, its interrupts and its sprites. It writes its results on
  the screen. `play.c` turns its pages and reads their text in the memory of the
  chip, so the reference says which tests pass and which fail.
- `sky` is a [program of our own](sky/sky.asm): a dusk whose color changes on
  every line. The games hardly ever do that: on a core that reads its palettes
  once per picture, 11 of their 18,000 pictures change, and all those of `sky`.
- `copper` is [another one](copper/copper.asm): copper bars behind a ball. One
  color changes on every line, the one of the backdrop.
- `tools/assemble.py` makes the `.ihx` files of these two programs from their
  sources, with the assembler of SDCC. The bench only needs these files.
- The games are free homebrew games from SMS Power. `play.c` sets up the core
  as the emulator does, plays a game with the keys of `tests.txt`, and gives the
  CRC-32 of every picture and of every sound. The picture is the RGB that the
  emulator draws, and the sound is what it gives to OpenAL: 16-bit stereo,
  22,050 Hz.
- The emulator is built for arm64 and x86_64. `check` plays every test on each
  slice that this Mac can run, x86_64 under Rosetta, and compares each one with
  the same reference; `record` writes a reference only when the slices agree.
  Under Rosetta, ZEXDOC and ZEXALL take about 46 seconds instead of 17. Without
  Rosetta, the bench plays arm64 alone, and says so. `show` plays the slice of
  this Mac.
- `tests.txt` lists the tests, their files and their keys. To add a game, add
  its block, then record it. `references/` keeps what the tests gave when they
  were recorded.
- `show` writes into `~/Library/Caches/osxsms/show/NAME/`: the pictures of each
  version as PNG files and its sound as `sound.wav`, then the pictures that
  changed, side by side, with the pixels that changed in magenta.
