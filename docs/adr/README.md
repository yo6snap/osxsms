<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Decision records

One file per decision that shapes osxsms, or that would be costly to undo: the
context, the decision, and what it costs. A record tells how things were on its
date. For the code as it is now, read the [architecture](../ARCHITECTURE.md).

A new record takes the next number, and no number serves twice, even when a
record is withdrawn. Once accepted, a record does not change. When we change our
mind, a new record replaces it, and the old one says so.

| # | Decision | Status |
|---|---|---|
| [0001](0001-merge-first.md) | Bring the two programs together first, modernize later | Accepted |
| [0002](0002-macos-15.md) | macOS 15 or later | Accepted |
| [0003](0003-two-programs-one-project.md) | Two programs, one project | Accepted, completed by [0014](0014-emulator-setting.md) |
| [0004](0004-licenses.md) | Each file says who wrote it and under which license | Accepted |
| [0005](0005-one-core-one-owner.md) | One core, one owner | Accepted |
| 0006 | Withdrawn: time needs a study first, see the [backlog](../BACKLOG.md#picture-sound-and-display-in-step) | |
| [0007](0007-region.md) | The region is a central notion | Accepted, except its second point: see [0013](0013-catalog.md) |
| [0008](0008-shelf-and-3d-engine.md) | The shelf does not know the 3D engine | Accepted |
| [0009](0009-input-from-appkit.md) | Mouse, trackpad and keys come from AppKit | Accepted |
| [0010](0010-games-folder.md) | Games stay in the player's folder | Replaced by [0013](0013-catalog.md) |
| [0011](0011-neutral-covers.md) | The app draws neutral covers | Accepted, completed by [0015](0015-covers.md) |
| [0012](0012-proof.md) | Reference pictures and sounds are the proof | Accepted |
| [0013](0013-catalog.md) | A shelf is a catalog that the player opens | Accepted |
| [0014](0014-emulator-setting.md) | One setting chooses the emulator | Accepted |
| [0015](0015-covers.md) | Covers come from their authors | Accepted |
