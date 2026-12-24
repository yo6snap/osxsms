<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0001. Bring the two programs together first, modernize later

Status: accepted on 2026-12-17

## Context

osxsms starts from two programs by the same author: an emulator written between
2013 and 2019, whose host is in Objective-C with OpenGL, OpenAL and
`CVDisplayLink`, and the prototype of a 3D shelf, written in 2021 with SwiftUI
and SceneKit. Apple has deprecated the three technologies of the host, and
SceneKit no longer evolves. All of them still work on macOS 27.

Doing both at the same time would leave no reference: if a picture changed,
nobody could tell what changed it.

## Decision

The first version brings the two programs together
([ADR 0003](0003-two-programs-one-project.md)) and keeps their technologies.
Replacing the host, then SceneKit, is in the [backlog](../BACKLOG.md). The old
host leaves the tree only when the new one gives the same pictures.

## Consequences

- Every later step has a working program to compare with.
- The build keeps its warnings until the host is replaced: 147 on the day of
  this decision. None is in the core: 146 are Apple deprecations in the host,
  the ones of [ADR 0002](0002-macos-15.md) included, and one comes from the
  linker.
- The old host only gets the changes that the shelf needs: opening a game,
  giving way, errors, keys, and the right speed at 120 Hz.
