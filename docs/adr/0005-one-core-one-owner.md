<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0005. One core, one owner

Status: accepted on 2026-12-17

## Context

osxsms has two threads. The main thread receives the keys and the menus. The
thread of the display link wakes up at each refresh of the display: it runs one
frame of the console, draws it and queues its sound.

The core keeps the console in global variables, so both threads can touch it at
any time. Today the main thread does it in two ways:

- it writes the keys while the other thread reads them;
- it saves and restores the console, even in the middle of a frame.

We did the second one at random moments in five homebrew games, in a debug
build. Out of 1,500 saves, 28 caught a frame half done, and 4 of these still
showed another picture one second later. Out of 600 restores, 7 did not bring
back the saved game. It is rare, it is real, and very hard to find by playing.

## Decision

1. While the frames run, the console belongs to the thread that runs them. The
   main thread does not touch it, not even to read it.
2. Only the keys cross. The main thread writes them in one atomic word, and the
   frame reads this word just before it starts. A key pressed and released
   between two frames still counts for one frame.
3. To do anything else, the main thread stops the frames, does it, and starts
   them again: load a game, change games, freeze, quit.

One condition: the main thread never stops the frames while it holds the lock of
the OpenGL context, because a frame needs it to draw. Otherwise each would wait
for the other forever.

`CVDisplayLinkStop` makes this possible. It returned after the end of the frame
in progress 150 times out of 150, 68 of them in the middle of a frame.

Done this way, 2,100 saves and restores gave no wrong state. The next picture
came 2.3 frames after the last one at worst, instead of 1.

### Escape freezes the game

The main thread stops the frames, then pauses the sound source. The console and
its sound queue stay as they are, and the same box brings both back.

We captured what OpenAL renders in 60 freezes, in three homebrew games. With the
pause, silence comes in 21 ms at worst, because OpenAL fades the sound out by
itself. The music comes back where it stopped, within 4 ms, and without a gap.
Without the pause, the queue plays on for up to 232 ms, and the sound breaks up
when the game comes back. In no case does it loop: a source that runs out of
buffers stops.

### Save states are unplugged

They break this rule today. Their code stays in the tree, but no key reaches it
in the first version. They come back, under this rule, with a real design of
[what the player sees](../BACKLOG.md#what-the-player-sees-and-sets).

## Consequences

- There is no lock around the console, and a menu never delays a frame.
- Today the keys are read just after a frame, for the next one. Reading them
  just before removes almost one frame of lag.
- A frozen game is not a paused one. "P" is the pause button of the console, and
  the game decides what it does.
- One process, one console. A second game takes the place of the first one, and
  two games at once are two processes.
- Thread Sanitizer does not prove this rule alone. With its default settings on
  macOS, it sees a restore in the middle of a frame and misses a save.
- The rule does not say who wakes the thread up. If the console gets a thread
  and a clock of its own one day, the rule still holds.
