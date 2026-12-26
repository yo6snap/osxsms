<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Copper Xmas

![Six moments of the demo. A red and white checkered ball wears a red hat with a
white pompom, in front of seven red and white bars. At first the night has
stars, and the floor is violet. Then it snows: the floor turns white, and snow
covers the letters. Big letters say COPPER, then IT'S CHRISTMAS DAY. At the end
the floor turns violet again, and the message says I'LL BE
BACK.](../docs/pictures/copper-xmas.png)

The Christmas version of [Copper](../demo/README.md), a demo for the Master
System. The ball wears a hat, the bars are candy canes, and the stars turn into
snow, which settles on the floor and on the letters. It lasts 110 seconds, then
starts again. This is version 1.0.

All of it fits in 32 KB, as much as a card of the console can hold. So
[on the shelf](../docs/SHELF.md#your-first-catalog), its box is a thin one, like
those of the card games.

<p align="center">
<a href="https://youtu.be/NU_2MICz2pE"><picture>
<source media="(prefers-reduced-motion: reduce)"
srcset="../docs/pictures/copper-xmas-still.webp">
<img width="384" src="../docs/pictures/copper-xmas-loop.webp"
alt="Copper Xmas, moving: it snows, and the ball wears a red hat with a white
pompom. It bounces over a white checkerboard, in front of red and white bars,
then big letters say IT'S CHRISTMAS DAY. A click opens the film on YouTube.">
</picture></a>
</p>

[Watch it](https://youtu.be/NU_2MICz2pE) on YouTube, or
[download it](https://github.com/yo6snap/osxsms/releases/tag/copper-xmas-v1.0):
the ROM, a manual, and this box, to print or to put on the shelf.

## Build it

```sh
./configure
make
```

This makes `copper-xmas.sms`. It takes the same tools as Copper, whose README
tells [where to find them](../demo/README.md#build-it).

The text that scrolls is in [message.txt](message.txt): change it, then `make`
again. `[THIS|THAT]` stops THIS in the middle of the screen, then turns it into
THAT.

## What is new

The lines, the bars, the floor and the voices
[work as in Copper](../demo/README.md#how-it-works). Here is the rest:

- **The snow.** The sky repeats three strips of 8 tiles, and the stars are dots
  on them. When the snow comes, the 128 dots become flakes of three sizes, and
  each strip goes down at its own speed. Its tiles stay in place: only the lines
  at the edges of its flakes change. The biggest flakes are the nearest ones, so
  they pass in front of the ball.
- **The wind.** Each line of the sky has its own scrolling: a wave of 128 lines
  pushes the flakes to one side, then to the other.
- **The hat.** It takes 16 sprites, and the ball the 30 others. The ball is
  already as wide as the chip allows, 8 sprites on a line, so the bottom of the
  white edge is drawn in the tiles of the ball.
- **The pompom.** It is a mass at the end of a spring: it follows the ball a
  little late, and goes a little too far.
- **The white floor.** Nothing is drawn for it: the colors of the floor get
  lighter one after the other, from the horizon to the front.
- **The snow on the letters.** It is a second drawing, over each letter, in
  three depths. A column of the message takes the one of the moment when it
  comes back on the right.
- **The music.** It is still *Sous 109 Hz*, with the same bass and the same
  drums. The melody plays on bells.
- **The voice.** The speech synthesizer of Copper learned a new sentence. Each
  word shows on the screen when the voice says it.

[copper-xmas.asm](copper-xmas.asm) is the program, and says more, part by part.
[art.py](art.py) draws everything from formulas.

## Limits

- It is made for 60 pictures per second. At 50, the music is slower, and parts
  of the borders take another color while a voice speaks.
- The picture stands still while a voice speaks: the Z80 has no time for both.
- The shadow of the ball gets the time that is left: its edges can be a few
  pictures late.
- Some emulators can lift the limit of 8 sprites on a line. The demo relies on
  this limit to flatten the ball when it lands.
- It has only run in emulators, not on a console yet.

Who made it? The message tells, with the first flakes.
