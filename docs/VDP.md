<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# The video chip

What we know of the 315-5124, the video chip (VDP) of the first Master System,
in mode 4, the one of its games. osxsms follows this page, except
[where it departs from the console](ARCHITECTURE.md#where-the-core-departs-from-the-console).
A number in brackets is a [source](#sources). Where two sources disagree, both
are there.

This page holds facts, in our own words, and no code. It is under the MIT
license, so that it can serve elsewhere.

## The chip

Yamaha made it, as the [YM2602](https://segaretro.org/Yamaha). It also holds the
PSG, a sound chip that this page leaves out. It has 16 KB of memory for the
picture (VRAM) and 32 bytes for the colors (CRAM). The Z80 only reaches them
through the chip.

One clock drives the console, at 10.73858 MHz in America. A pixel takes 2 of its
ticks, and a cycle of the Z80 takes 3 [2].

| | Ticks | Pixels | Cycles of the Z80 |
|---|---|---|---|
| a line | 684 | 342 | 228 |
| a frame, 262 lines | 179,208 | 89,604 | 59,736 |

That makes 59.92 frames per second. A European frame has 313 lines [1].

## Ports

The chip looks at three lines of the address, A7, A6 and A0 [1, 5], so a port
answers at 32 addresses. Games use the last pair of each range.

| Address | Read | Write |
|---|---|---|
| 0x40 to 0x7E, even | V counter | PSG |
| 0x41 to 0x7F, odd | H counter | PSG |
| 0x80 to 0xBE, even | data | data |
| 0x81 to 0xBF, odd | status | control |

### Control

A command takes two bytes [1]:

| | 7 | 6 | 5 | 4 | 3 | 2 | 1 | 0 |
|---|---|---|---|---|---|---|---|---|
| first | A7 | A6 | A5 | A4 | A3 | A2 | A1 | A0 |
| second | C1 | C0 | A13 | A12 | A11 | A10 | A9 | A8 |

| C1 C0 | What it does |
|---|---|
| 0 0 | gets ready to read the VRAM: the first byte is read at once |
| 0 1 | gets ready to write to the VRAM |
| 1 0 | puts the first byte in a register, whose number is in A11 to A8 |
| 1 1 | gets ready to write to the CRAM |

The first byte changes the low half of the address without waiting for the
second [3, 4]. A flag tells the chip which of the two comes next. The second
byte lowers it, and so do a read of the status and any use of the data port [1].

### Data

- **A write** goes to the CRAM after the command 1 1, to the VRAM after the
  three others. It also goes to the read buffer [1, 3, 4].
- **A read** gives the buffer, then fills it with the next byte of the VRAM. So
  it is one byte late, and the command 0 0 makes up for it.

Then the address goes up by 1, and from 0x3FFF back to 0. The CRAM uses its five
lower bits [1].

### Status

| Bit | Name | It goes up when |
|---|---|---|
| 7 | INT | the picture is done: a [frame interrupt](#interrupts) waits |
| 6 | OVR | a line has more than eight sprites, even with the display off [3, 4] |
| 5 | COL | two sprites have a pixel in the same place, even behind a tile [3, 4] |
| 4 to 0 | | no flag: noise [1], or values that MAME computes [3] |

A read lowers the three flags, and the one of the line interrupt, which has no
bit here [1].

## Registers

The Z80 can write them, not read them. A bit that is not in the table does
nothing, and neither do registers 11 to 15 [1].

| Register | Bits | What they do |
|---|---|---|
| 0 | 7 | 1 = columns 24 to 31 ignore the vertical scroll |
| | 6 | 1 = rows 0 and 1 ignore the horizontal scroll |
| | 5 | 1 = the 8 pixels on the left take the backdrop color |
| | 4 | IE1: 1 = line interrupts allowed |
| | 3 | 1 = every sprite moves 8 pixels to the left |
| | 2 | 1 = mode 4 |
| | 0 | 1 = the sync comes from outside: a console loses its picture |
| 1 | 6 | 1 = display on, 0 = the backdrop color everywhere |
| | 5 | IE0: 1 = frame interrupts allowed |
| | 1 | 1 = sprites of 8 × 16 pixels, 0 = 8 × 8 |
| | 0 | 1 = zoomed sprites, twice as large |
| 2 | 3 to 1 | bits 13 to 11 of the address of the name table |
| | 0 | mask, normally 1 |
| 3 | 7 to 0 | mask, normally 1 |
| 4 | 2 to 0 | mask, normally 1 |
| 5 | 6 to 1 | bits 13 to 8 of the address of the sprite table |
| | 0 | mask, normally 1 |
| 6 | 2 | bit 13 of the address of the tiles of the sprites |
| | 1 to 0 | mask, normally 1 |
| 7 | 3 to 0 | the backdrop color, in the second palette |
| 8 | 7 to 0 | horizontal scroll |
| 9 | 7 to 0 | vertical scroll |
| 10 | 7 to 0 | n = one line interrupt every n + 1 lines |

Bit 1 of register 0 and bits 4 and 3 of register 1 choose the modes of the
TMS9918, the chip that this one comes from. In mode 4, games leave the last two
at 0.

**The masks.** A game that leaves a mask at 0 cuts bits out of an address:

- register 2, bit 0: the rows 16 to 27 show the rows 0 to 11 [1]. One Japanese
  game relies on it;
- register 5, bit 0: X and tile are read in the first half of the sprite table
  [1, 3];
- register 6, bits 1 and 0: they cut bits 7 and 6 of the number of a tile [3],
  or 8 and 6 [1].

## Memory

### Tiles

A tile has 8 × 8 pixels of 16 colors, in 32 bytes: four for each line, from top
to bottom. Each of the four gives one bit to the eight pixels, the first byte
bit 0 and the last one bit 3 [1]. The pixel on the left is in bit 7. The VRAM
could hold 512 tiles, but the two tables below take the place of some.

### Name table

The background has 32 columns and 28 rows of tiles, and 24 rows are on the
screen. Each place is a word, low byte first [1]:

| Bits | What they say |
|---|---|
| 15 to 13 | nothing: some games keep data there |
| 12 | 1 = in front of the sprites, except its pixels of color 0 |
| 11 | which of the two palettes |
| 10 | 1 = upside down |
| 9 | 1 = left and right swapped |
| 8 to 0 | which tile |

### Sprite table

It has room for 64 sprites, in 256 bytes [1]:

| Bytes | What they hold |
|---|---|
| 0x00 to 0x3F | Y of each sprite, minus 1. 0xD0 ends the list |
| 0x40 to 0x7F | nothing |
| 0x80 to 0xFF | X, then the number of the tile, for each sprite |

### Colors

The CRAM holds two palettes of 16 colors. The background takes one or the other,
sprites and backdrop the second. A color is a byte, `--BBGGRR`, two bits each
for blue, green and red [1]. The four levels are evenly spaced, except on this
chip the first one of blue: 22 to 23% too high [8].

## The counters

The chip counts the pixels of a line and the lines of a frame, with 9 bits each.
The Z80 reads the upper eight bits of the first one, the H counter, and the
lower eight of the second, the V counter. Each of them jumps once [1]:

| | Values | How many | Read by the Z80 |
|---|---|---|---|
| pixels | 0 to 295, 466 to 511 | 342 | 00 to 93, E9 to FF |
| lines, America | 0 to 218, 469 to 511 | 262 | 00 to DA, D5 to FF |
| lines, Europe | 0 to 242, 442 to 511 | 313 | 00 to F2, BA to FF |

The last column was read on consoles [1, 4]. The two counters were also redrawn
from the silicon [5]: simulated, they give these very values.

The V counter runs freely. The H counter does not: it keeps the value that it
had when the TH pin of a controller port last went up [4].

## A line

Pixel 0 is the first one of the picture.

| Pixels | Width | What | H counter |
|---|---|---|---|
| 0 to 255 | 256 | picture | 08 to 87 |
| 256 to 270 | 15 | right border | 88 to 8F |
| 271 to 278 | 8 | blank | 8F to 93 |
| 279 to 304 | 26 | horizontal sync | 93, then E9 to F5 |
| 305 to 306 | 2 | blank | F5 to F6 |
| 307 to 320 | 14 | color burst | F6 to FD |
| 321 to 328 | 8 | blank | FD to 01 |
| 329 to 341 | 13 | left border | 01 to 07 |

The widths are those of [1], and a logic analyzer found the sync in the same
place [2]. The silicon agrees: among other values, the chip compares its pixel
counter with 284, 292, 488, 490, 504 and 0 [5]. The file does not say what for,
but from one to the next that makes 8, 26, 2, 14, 8, and 284 for the picture and
its borders.

The H counter of the table is the one of MAME [3]. It means that a signal
reaches the screen 3 pixels after its comparison, a delay that [5] does not
tell. The document of 2002 gives 8 less, 00 to 7F for the picture [1]. That does
not fit the silicon: the sync would start at 279, before the 292 that triggers
it.

Here is what happens after the picture, in pixels of the same line:

| Event | Logic analyzer [2] | MAME [3] | SMS VDP Test [4] |
|---|---|---|---|
| the horizontal scroll is read, for the next line | | 300 | 300 to 301 |
| the V counter goes to the next line | 299.5, seen by a read | 302 | 302 to 303 |
| frame interrupt, on line 192 | 303.5 | 303 | 300 to 301 |
| INT and OVR go up | | 303 | 304 to 305 |
| line interrupt | 304 | 305 | 300 to 301 |
| NMI, the PAUSE button | | 307, not verified | 302 to 303 |

The three agree within 5 pixels, 3 cycles of the Z80: all of this happens around
the end of the sync. MAME cites the forum, but does not say how its numbers were
measured. Those of [4] are made from the H counter that it gives for each event.
It also gives a pixel, about 7 further, that agrees with no other source: we do
not know why.

## A frame

| | America | V counter | Europe | V counter |
|---|---|---|---|---|
| picture | 192 | 00 to BF | 192 | 00 to BF |
| bottom border | 24 | C0 to D7 | 48 | C0 to EF |
| blank | 3 | D8 to DA | 3 | F0 to F2 |
| vertical sync | 3 | D5 to D7 | 3 | BA to BC |
| blank | 13 | D8 to E4 | 13 | BD to C9 |
| top border | 27 | E5 to FF | 54 | CA to FF |
| lines | 262 | | 313 | |

The numbers of lines are those of [1], and the chip compares its line counter
with the start of each part [5]. Some values of the V counter come twice in a
frame: D5 to DA in America, BA to F2 in Europe.

## Interrupts

The chip has two reasons to interrupt the Z80, and one pin for both, INT:

- **The frame.** At the end of line 192, the first one below the picture, bit 7
  of the status goes up. The V counter goes to 0xC1 at the same moment.
- **The line.** A counter goes down by 1 on each line from 0 to 192. When it
  would go below 0, it takes the value n of register 10 again and a flag goes
  up. So the interrupt comes first on line n, then every n + 1 lines. On the
  other lines, the counter takes the value of register 10 each time: a new value
  waits for one of these two moments [1].

The pin is low while one of the flags is up and its bit allows it: IE0 for the
frame, IE1 for the line. So a flag that nobody allows is not lost: the
interrupt comes when its bit goes to 1. Only a read of the status lowers the
flags, both at once. An interrupt that ends without this read starts again [1].

The Z80 looks at the pin at the end of each instruction, when the program allows
interrupts. In mode 1, it jumps to 0x0038. In the two other modes, it also needs
a byte from the bus, and on the first Master System this byte is random [7].

The PAUSE button uses another pin of the Z80, NMI, which no program can refuse:
it jumps to 0x0066. The chip pulls it at the start of line 261, the last one
[2].

## Background

- **Vertical scroll.** Register 9 says which line of the background comes at the
  top. After the last of its 28 rows, the first one comes back. The chip reads
  the register once per frame [1, 3].
- **Horizontal scroll.** Register 8 moves the picture to the right, and what
  leaves on one side comes back on the other. The chip reads it on every line.
- **The pixels on the left.** A tile that comes in there does not show until it
  is whole. In its place, 1 to 7 pixels have one color: the backdrop [1], or
  color 0 of a palette [3]. Bit 5 of register 0 hides them.

## Sprites

- **Which ones.** For each line, the chip goes through the table and keeps the
  first eight sprites that touch it. It stops there, or at a Y of 0xD0 [1].
- **When.** Probably one line ahead: a sprite shows from line Y + 1 [1], and the
  chip compares its line counter with 511, the line before the picture [5].
- **Which one in front.** The first of the table.
- **Color 0** is transparent. A pixel of color 0 collides with nothing.
- **8 × 16.** The number of the tile loses its bit 0: a sprite takes this tile
  and the next one.
- **Zoom.** Every sprite is twice as high, but only the first four of a line are
  twice as wide [1, 3].
- **Edges.** A sprite with a Y of 240 to 255 comes from above the picture [3]. A
  sprite cut by the right edge does not come back on the left [1].
- **Too many.** OVR goes up even when the ninth sprite shows nothing [1], but
  not in the borders above and below the picture [3, 4].
- **Collisions** count even where nobody sees them, in these borders [4]. MAME
  only looks at the 13 lines above the picture, and leaves out the 8 pixels that
  bit 5 of register 0 hides [3]. With the display off, nothing collides [3, 4].

## Changes in the middle of the picture

| What changes | When it shows |
|---|---|
| vertical scroll | on the next frame [1, 3, 6] |
| horizontal scroll | on the next line [3, 4, 6] |
| address of the name table | at once [4], or on the next line [6] |
| display on or off, zoom | on the next line [6] |
| a color | the write shows at once, as a dot. The new color: at once, or on the next line, the forum does not agree [6] |

The Z80 can write at any time, but not at any speed: during the picture, writes
that follow each other too closely are lost. On a European Master System 2, 26
cycles between two colors are enough, and 25 are not. Several registers written
in a row can also get wrong values, until a few NOPs part them [6].

## The next chips

The 315-5246 of the Master System 2 and the 315-5378 of the Game Gear differ on
a few points:

- pictures of 224 and 240 lines [1];
- no more masks in registers 2 to 6 [9];
- all eight sprites of a line zoomed in both directions [1];
- evenly spaced levels of blue, on the 315-5246 [8];
- on the Game Gear, colors of 12 bits [1].

## What we do not know

- How far apart two accesses to the memory must be on the 315-5124, during the
  picture and out of it. The only measure that we found is the one above.
- When a color written in the middle of a line shows.
- The color of the pixels on the left that a scroll uncovers.
- What the lower five bits of the status hold.
- The delay between the pixel counter and the screen: 3 pixels in MAME, which
  does not say where they come from.
- The inside of the chip, apart from its counters: [5] has neither the
  registers, nor the memory, nor the sprites.

## Sources

1. Charles MacDonald, *Sega Master System VDP documentation*, 2002, in the
   [index of SMS Power!](https://www.smspower.org/Development/VDP-Index)
2. Charles MacDonald, FluBBa and others,
   [SMS Display Timing](https://www.smspower.org/forums/8161-SMSDisplayTiming),
   2006 to 2008: a logic analyzer on an American console
3. Wilbert Pol and Enik Land,
   [315_5124.cpp](https://github.com/mamedev/mame/blob/master/src/devices/video/315_5124.cpp),
   in MAME
4. FluBBa, the read-me of
   [SMS VDP Test](https://www.smspower.org/Homebrew/SMSVDPTest-SMS) 1.31
5. emu-russia,
   [ym2602.circ](https://github.com/emu-russia/SEGAChips/tree/main/SMS-VDP), the
   counters of the chip as a circuit for Logisim. We ran it in a simulator of
   our own
6. SMS Power!,
   [Mid scanline changes](https://www.smspower.org/forums/13110-MidScanlineChanges),
   2011, and
   [Horizontal scroll and palette change mid-frame](https://www.smspower.org/forums/14997-HorizontalScrollPaletteChangeMidFrame),
   2014, where sverx measured the 26 cycles
7. Charles MacDonald, *SMS/GG hardware notes*, 2002, on
   [SMS Power!](https://www.smspower.org/Development/Index)
8. bfbiii,
   [measures of the levels of blue](https://www.smspower.org/forums/18235),
   2020
9. SMS Power!,
   [the registers of the chip](https://www.smspower.org/Development/VDPRegisters)
