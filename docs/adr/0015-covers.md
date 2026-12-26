<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0015. Covers come from their authors

Status: accepted on 2026-12-26. It completes [ADR 0011](0011-neutral-covers.md)

## Context

A shelf is livelier with the real boxes of its games. Several authors of
homebrew games publish their covers, next to the game. But a cover that anybody
can download still belongs to its author, and the repository holds no work of
others.

## Decision

- We ask each author, even when a license already says yes.
- `tools/covers.txt` lists the covers whose authors agreed: what lets us show
  each one, the address where its author publishes it, and its SHA-256. Our two
  demos open the list.
- `tools/fetch.py --covers` brings them from there to a folder of the player.
  The repository holds no copy.
- The app does not download them, and a catalog cannot give the address of a
  picture. The same line would bring the scan of any commercial box.

## Consequences

- Real boxes take one command, or a visit to the page of each game. Without
  them, the app still draws the covers.
- An author can change their mind: their cover leaves the list.
- When an author publishes a new version of a cover, its SHA-256 differs, and
  the script refuses it until the list follows.
