<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0014. One setting chooses the emulator

Status: accepted on 2026-12-22. It completes the second point of
[ADR 0003](0003-two-programs-one-project.md)

## Context

The shelf asks macOS to open a game with an application, and ADR 0003 says that
it knows nothing else about the emulator, so that a setting can choose another
one, like RetroArch. We tried it with RetroArch 1.22.2, and a file is not
enough. RetroArch plays many consoles, each with a program of its own that it
calls a core, and it does not choose the core by itself:

| What RetroArch gets | What it does |
|---|---|
| the game, through macOS | it opens its menu, even with a single core |
| the game, through macOS, and the core on its command line | it says that the core has no content |
| the game, through macOS, and the core and the game on its command line | it plays |
| another game, while it runs | it plays it with the same core |

## Decision

- One setting, the emulator, in Settings… (⌘,). It is the path of an app, or of
  a core of RetroArch. Without it, osxsms plays.
- An app gets the game through macOS, as osxsms does. For a core, RetroArch gets
  it in the same way, with the core and the game on its command line as well.
- The list of the setting has osxsms, and the cores that play `.sms` files among
  those that RetroArch has downloaded: it describes each of them in a file. The
  button Other… chooses any app, or a core from elsewhere.

## Consequences

- The shelf knows one emulator by name besides osxsms: the identifiers of
  RetroArch, the folder of its cores, and two words of its command line.
- macOS gives no command line to an app that already runs. If RetroArch runs
  without a core, or with the one of another console, the player quits it first.
- The region of a game does not reach another emulator, which has its own way to
  choose a console. So only osxsms says that it has no European one.
- The window of RetroArch, its full screen and what Escape does there are its
  own settings.
- No test starts RetroArch: a tiny application takes its place, and checks what
  it receives.
