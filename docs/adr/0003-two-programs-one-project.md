<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0003. Two programs, one project

Status: accepted on 2026-12-17. RetroArch needs more than a file:
[ADR 0014](0014-emulator-setting.md) completes the second point

## Context

The shelf shows the games, and the emulator plays them. They could be one app:
we tried, and the picture of a game does fit in the window of the shelf. What
would make one app worth it is a camera that travels from a box to a television
that is already on. This movement depends on a choice that is still open,
because a CRT filter seen from afar turns into moiré (see the
[backlog](../BACKLOG.md#the-game-inside-the-shelf)).

## Decision

- One Xcode project builds two programs: the shelf, named osxsms Shelf, and the
  emulator, osxsms. Their bundle identifiers are `com.olivierparra.osxsms.shelf`
  and `com.olivierparra.osxsms`.
- The shelf asks macOS to open a game with an application. It knows nothing else
  about the emulator, so a setting can choose another one, like RetroArch.
- osxsms comes inside the shelf, for a single download, and still works alone.
- The emulator keeps its files and its shape. The core keeps its global
  variables, and the bench builds the same files without a window.

We tried the door with two small applications on macOS 27: closed or running,
the second one gets the file, in the same process when it is running, and the
first one knows when it ends, even after a crash.

## Consequences

- A crash of the emulator leaves the shelf as it was.
- Each program has its own clock: the shelf follows the display, the emulator
  follows the console.
- The player sees two programs: two icons in the Dock, and a cut between the box
  and the game.
- The door only carries a file. A setting of a game, like its region, needs
  another way.
- One app is still possible later. It is in the
  [backlog](../BACKLOG.md#the-game-inside-the-shelf), with the door to the core
  that it needs.
