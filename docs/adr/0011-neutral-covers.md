<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0011. The app draws neutral covers

Status: accepted on 2026-12-17

## Context

A cover belongs to the publisher of the game, or to its author when the game is
a homebrew one, and we do not publish the work of others. Without covers, a
shelf of black boxes is of no use.

## Decision

- The app draws the cover of every game that has none: title, author and year,
  on white, with a fine metallic gray grid, in the spirit of the boxes of the
  time. No logo, no trademark, no picture from the game.
- The player can give their own picture, as a flat insert: back, spine, front.
- The app adds the dark margin of the plastic around the paper, about 2 mm. The
  mesh stays a simple box.

## Consequences

- The repository contains no box art.
- Real materials, plastic, film and metallic ink, will come with RealityKit. The
  catalog already says whether the grid is metallic.
