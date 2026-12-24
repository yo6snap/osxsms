<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0008. The shelf does not know the 3D engine

Status: accepted on 2026-12-17

## Context

SceneKit no longer evolves, and RealityKit will replace it later. In the
prototype, one class holds both the rules of the shelf and the SceneKit
nodes.

## Decision

- The rules of the shelf are plain Swift: boxes and their positions, selection,
  camera, what a click does.
- The renderer draws this state, and tells which box is under a point. It
  decides nothing.
- The look of the prototype stays, with its numbers: black background, two
  spots, and the reflection of the boxes that fades on the floor. This
  reflection is a signature of osxsms. A new renderer has to reproduce it, even
  if its engine has no ready-made effect for that.

## Consequences

- The rules are tested without opening a window.
- The change of engine will be a new renderer, not a new shelf.
