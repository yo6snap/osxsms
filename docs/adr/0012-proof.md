<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0012. Reference pictures and sounds are the proof

Status: accepted on 2026-12-17

## Context

The core is old, proven code, and the program around it will be rewritten piece
by piece. "It looks the same" is not enough to accept such a change.

## Decision

- The bench plays a game with scripted keys and computes a checksum of every
  picture and of every sound. The references are in the repository: name of the
  game, SHA-256 of its file, keys, checksums. The games are not.
- The Z80 runs ZEXDOC and ZEXALL, 15 seconds each. The video chip runs SMS VDP
  Test. For these programs, the reference is the text they write: which tests
  pass, and which fail.
- A commit that changes a reference does nothing else, and says why.
- One command records the references again. Another writes the pictures as PNG
  files and the sound as WAV files, next to the ones of the version before, so
  that a change can be seen and heard before it is accepted. These files stay
  outside the repository, like the games they come from.
- The host is compared picture by picture with the old one before it replaces
  it.

## Consequences

- A change that should be invisible is proved invisible.
- Changing what the player sees or hears costs one command, then the eye and
  the ear decide.
- The tests need files that are not in the repository. A script downloads them
  and checks them; without them, the tests are skipped and say so.
