<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0010. Games stay in the player's folder

Status: accepted on 2026-12-17, replaced by [ADR 0013](0013-catalog.md) on
2026-12-22

## Context

The prototype reads one fixed folder, and a list of titles in the code. A game
belongs to its author or publisher, whether it is sold or given away. And the
same game often came out in America and in Europe, in two different boxes.

## Decision

- The repository contains no game, not even a homebrew one. The shelf leads to
  the pages where authors give theirs.
- Games live in `~/Library/Application Support/osxsms/Games`, in one folder per
  region, `USA` and `Europe`. Each folder is a shelf, and gives the region of
  its games. A game with a box in both regions is in both folders.
- The first version shows the American shelf. The other one waits for
  [its console](../BACKLOG.md#the-european-console).
- In each folder, a catalog, `catalog.json`, says what is on the shelf: one
  block per game, with its file, its title, its box and its cover. It is written
  by hand, so it accepts comments (JSON5). What it does not name does not show.
- Every game of the catalog is on the shelf, even when its cover or its file is
  missing. Nothing ever writes in a game, and an archive is unpacked in memory.
- osxsms does not guess which game a file is. Knowing it by its checksum is
  [a study](../BACKLOG.md#games-known-by-their-checksum) for later.
- osxsms started alone still plays a file from anywhere.

## Consequences

- A file added to the folder needs a block in the catalog before its box shows.
- When the catalog is missing, the shelf writes a first one, and its folder with
  it: a few free homebrew games, with their authors and their pages. Their boxes
  are there at once, the player gets the files from the authors, and the catalog
  shows how to write one. The shelf never writes in a catalog that exists.
- An argument can name another games folder, for the tests, and for a picture or
  a video made with free games.
- The games of both regions are there twice. They are small, and each shelf
  stays simple: one folder, one catalog.
- An archive with several games plays the first one. The catalog can name
  another one later, if the need appears.
- The app is not sandboxed, so that the folder is easy to find.
