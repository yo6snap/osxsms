<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Copper

![Six moments of the demo. A red and white checkered ball bounces over a violet
checkerboard, in front of seven bars of bright colors. The sky goes from a
starry night to an orange horizon, then back to the night. Big letters say
COPPER, TERMINATOR, ACCESS GRANTED and I'LL BE
BACK.](../docs/pictures/copper.png)

A demo for the Master System. A ball bounces in time with the music, in front of
copper bars, while the sky goes from one night to the next. It lasts 110
seconds, then starts again. All of it fits in 32 KB. This is version 1.0.

<p align="center">
<a href="https://youtu.be/kgMfN2AL0CU"><picture>
<source media="(prefers-reduced-motion: reduce)"
srcset="../docs/pictures/copper-still.webp">
<img width="384" src="../docs/pictures/copper-loop.webp"
alt="Copper, moving: a red and white checkered ball bounces over a violet
checkerboard, in front of seven bars of bright colors, then big letters say CO,
COCO, COPPER. A click opens the film on YouTube.">
</picture></a>
</p>

[Watch it](https://youtu.be/kgMfN2AL0CU) on YouTube, or
[download it](https://github.com/yo6snap/osxsms/releases/tag/copper-v1.0): the
ROM, a manual, and a box, to print or to put on [the
shelf](../docs/SHELF.md#your-first-catalog).

## Build it

```sh
./configure
make
```

This makes `copper.sms`. Open it with osxsms, or with another emulator. Some of
them also draw the borders of the screen, which follow the sky and the floor.

It takes Python 3.8 or later, and the assembler of
[SDCC](https://sdcc.sourceforge.net): `brew install sdcc` on a Mac, `apt install
sdcc` on Debian or Ubuntu. We build it with SDCC 4.6.0. `./configure --help`
tells how to choose other tools.

The text that scrolls is in [message.txt](message.txt): change it, then `make`
again. `[THIS|THAT]` stops THIS in the middle of the screen, then turns it into
THAT.

## How it works

The Amiga has a coprocessor, the copper, that can change a color on every line
while the beam goes down the screen. The Master System has none: here, its Z80
does this work.

- **The lines.** One interrupt gives the start of each picture. From there on, a
  line of the program lasts exactly as long as a line of the screen, 228 cycles.
  On each line of the sky, it writes two colors and a scrolling; on each line of
  the floor, four colors. Nearly all the rest is done in the 70 lines that
  nobody sees.
- **The bars.** The sky and the seven bars are one color of the video chip, the
  backdrop, which changes on every line.
- **The stars.** There are 128 of them, on three planes. Each line of a tile
  belongs to one plane, and scrolls at its speed. Where the sky gets lighter,
  the farthest ones fade first.
- **The ball.** It is made of 36 sprites, and as wide as the chip allows: 8
  sprites on a line. Three drawings and four sets of colors make it turn.
- **The floor.** Its squares never move: their colors do. The borders beside it
  and under it have the color of its dark squares, up to the edge of the tube.
- **The message.** A column of letters that leaves the screen on the left takes
  the next column of the text, and comes back on the right. When a name turns
  into another one, each of its 16 lines scrolls on its own.
- **The music.** *Sous 109 Hz*, French for "Under 109 Hz", is an original tune
  in 2,472 bytes. A square wave of the sound chip cannot go lower than 109 Hz,
  so the bass plays on the noise channel.
- **The voices.** The sound chip cannot play a recording. But a square wave at
  its shortest period is only a level, which follows its volume: with three of
  them, the program makes a new level every two lines, 7,850 times per second.
  The voices are not recordings either: a small speech synthesizer of our own
  made them, the way computers talked in the 1980s.

[copper.asm](copper.asm) is the program, and says more, part by part.
[art.py](art.py) draws everything from formulas. [voice.asm](voice.asm) says
[the voices](voices.asm) while it keeps the picture on the screen.
[player.asm](player.asm) plays [the music](music.asm), and could do so in
another program.

## Limits

- It is made for 60 pictures per second. At 50, the picture is right, and the
  music is slower.
- The picture stands still while a voice speaks: the Z80 has no time for both.
- Some emulators can lift the limit of 8 sprites on a line. The demo relies on
  this limit to flatten the ball when it lands.
- It has only run in emulators, not on a console yet.

Who made it? The message tells, after a little suspense.
