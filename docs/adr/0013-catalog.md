<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0013. A shelf is a catalog that the player opens

Status: accepted on 2026-12-22. It replaces [ADR 0010](0010-games-folder.md),
and the second point of [ADR 0007](0007-region.md)

## Context

The first shelf lived in a fixed folder, with one folder inside for each region,
and the app wrote a first catalog there. It did not stand up to use. Players
already keep their games and their covers where they want, the Finder hides that
folder, and the app made files that nobody had asked for.

The folder also gave the region of a game. So a game sold in both regions had
its file and its block twice, in two folders.

## Decision

- A shelf is a catalog: a JSON5 file that the player opens, wherever it is. The
  next time, the shelf opens it again. Its settings apart, the app makes no file
  that the player did not ask for.
- The catalog has one block per game. What it names is on the shelf, even when
  its file or its cover is missing, and nothing else shows.
- `file` and `cover` are paths. They start from the folder of the catalog, or
  from the folders that `files` and `covers` name at its top.
- `region` qualifies the complete product, that is, the game: its box, the
  cartridge or the card, the manual, and so on. It states the geographical area
  targeted for the sale of this product: `"US"`, the default, or `"EU"`. It can
  serve as a hint to select the console to use. An expert mode, not planned yet,
  will be able to force the use of a game meant for one area with a console of
  another area.
- The board of a cartridge is not in the catalog: the emulator will have to find
  it. It is [in the backlog](../BACKLOG.md#the-board-of-the-cartridge).
- What does not change: the repository contains no game, not even a homebrew
  one, and the shelf leads to the pages where authors give theirs. Nothing ever
  writes in a game, and an archive is unpacked in memory. osxsms does not guess
  which game a file is: knowing it by its checksum is
  [a study](../BACKLOG.md#games-known-by-their-checksum) for later. And started
  alone, osxsms still plays a file from anywhere.

## Consequences

- The first time, the shelf is empty. It offers to open a catalog, or to make a
  new one, where the player says: a few free homebrew games, with their authors
  and their pages. Their boxes are there at once, the player gets the files from
  the authors, and the catalog shows how to write one.
- One shelf mixes both regions, and the same file can be in two boxes, one for
  each. The first version only has the American console: a European game says
  so, and the player can still run it there.
- The door only carries a file today. The region will go through it with the
  European console, in an address that osxsms declares. We tried it: it arrives
  whole, whether osxsms is closed or running.
- macOS asks the player once before the shelf reads a folder like Documents.
- An argument can open another catalog, for the tests, and for a picture or a
  video made with free games.
- An archive with several games plays the first one. The catalog can name
  another one later, if the need appears.
- The app is not sandboxed, so that a catalog can name a file anywhere on the
  disk.
