<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0007. The region is a central notion

Status: accepted on 2026-12-17. Its second point, one shelf for each console,
was replaced by [ADR 0013](0013-catalog.md) on 2026-12-22

## Context

The European and American consoles differ in speed, and also in their games and
their board. Today the core mixes them: European clock, 3,546,893 Hz, with 262
American lines, and 227 cycles per line where the hardware has 228.

## Decision

- `Region` is a type of its own from the first version: `us` or `europe`.
  Everything that depends on the region goes through it.
- Each console has its shelf, with the games of its region in the boxes of that
  region. The folder of a game gives its region
  ([ADR 0010](0010-games-folder.md)).
- The first version runs the American console only, with its real values:
  3,579,545 Hz, 228 cycles per line, 262 lines, so 59.92 frames per second.
- The European console is in the [backlog](../BACKLOG.md#the-european-console):
  3,546,895 Hz, 228 cycles per line, 313 lines, so 49.70 frames per second. Its
  shelf comes with it.

## Consequences

- The pitch of the sound rises by 16 cents, a sixth of a semitone: tone
  register 254 of the PSG goes from 436.4 Hz to 440.4 Hz. This change has its
  own commit, with new reference pictures and sounds.
- A frame gives the Z80 262 more cycles. The five homebrew games of our tests
  all run. One keeps the same pictures, two change a few pixels, and two take
  another course: the bench presses their keys at fixed frames, blind to what
  the game shows.
