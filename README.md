<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# osxsms

![A black stage. On a desk of black lacquer, a Sega Master System with a
cartridge in its slot, its pad, and a row of game boxes: the last spine says
"Copper" across bars of bright colors. Next to it, a thin box shows its cover,
"Copper Xmas" under the snow, with a red and white ball that wears a Santa hat.
A small card leans on it, with the same ball. Behind them, a CRT television
shows the ball without its hat, and its shadow on a violet checkerboard, in
front of five bars of bright colors and a few stars. The desk reflects this
picture like a mirror, and a small green light shines on the
console.](docs/pictures/room.jpg)

osxsms is a Sega Master System emulator for macOS, with a 3D interface. It aims
to bring back the whole moment, not only the picture: a dark bedroom in the late
1980s, a shelf of games, a box you pull out, a cartridge you push in, a
television that lights up.

For now, this interface is a shelf to choose a game from. I hope it grows into
the desk above, with a console to choose in 3D, down to its board for an expert.
The [backlog](docs/BACKLOG.md#ideas) says where it could go from there.

This desk is not a screenshot, but a 3D scene, rendered with Cycles, the path
tracer of Blender. Only two things light it: the picture of the television, and
the green light of the console. What the television shows is real: a picture of
[Copper](demo/README.md), our own demo for the Master System, seen through one
of my CRT shaders. The card is its Christmas version,
[Copper Xmas](demo-xmas/README.md). You can print their
[boxes](https://github.com/yo6snap/osxsms/releases). The console, the card and
the television are based on models by dark_igorek and mittelwerk
([credits](#credits)).

Here are both demos. Click on one to watch it on YouTube, with its music:

<p align="center">
<a href="https://youtu.be/kgMfN2AL0CU"><picture>
<source media="(prefers-reduced-motion: reduce)"
srcset="docs/pictures/copper-still.webp">
<img width="384" src="docs/pictures/copper-loop.webp"
alt="Copper, moving: a red and white checkered ball bounces over a violet
checkerboard, in front of seven bars of bright colors, then big letters say CO,
COCO, COPPER. A click opens the film on YouTube.">
</picture></a>
<a href="https://youtu.be/NU_2MICz2pE"><picture>
<source media="(prefers-reduced-motion: reduce)"
srcset="docs/pictures/copper-xmas-still.webp">
<img width="384" src="docs/pictures/copper-xmas-loop.webp"
alt="Copper Xmas, moving: it snows, and the ball wears a red hat with a white
pompom. It bounces over a white checkerboard, in front of red and white bars,
then big letters say IT'S CHRISTMAS DAY. A click opens the film on YouTube.">
</picture></a>
</p>

## Who

I am Olivier Parra, and quite a few people call me yo6. I started on the PC
scene, in the days of MS-DOS, as Snap. Then I made demos as yo6, in the group
Cyberline. Hence yo6snap, my name on GitHub.

Long before GitHub, our productions traveled from BBS to BBS, and by post, on
3.5-inch floppy disks. Among sceners, we talked on IRC, or dialed 3614 for the
chat rooms of the Minitel, the online service that France had before the web.

I also write CRT shaders for RetroArch:
[crt-yo6](https://github.com/libretro/slang-shaders/tree/master/crt/shaders/crt-yo6).
Two of the televisions they imitate have a page on the forum of libretro, both
Sony Trinitrons: the
[KV-M1420B](https://forums.libretro.com/t/sony-tv-trinitron-kv-m1420b/22901), in
2019, and the
[KV-21CL10B](https://forums.libretro.com/t/sony-tv-trinitron-kv-21cl10b/45517),
in 2024.

This version of osxsms is the work of two: Claude, an AI model made by
Anthropic, and me. Sceners aside, when a page says "we", it means both of us.

## For now, a shelf

![The shelf of osxsms, on a black background: five white boxes with their title
on the spine, then the colorful ones of Copper and Copper Xmas, side by side. In
a second view, the box of Copper Xmas is in front of the
others.](docs/pictures/shelf.png)

This picture is real: two views, as the app draws them. Drag to turn around your
games, and pinch to come closer. A click brings a box forward, a second click
starts the game, and Escape takes you back to the shelf, while the game waits
for you.

You bring the games, and the scans of their boxes if you have some, like the
last two here. The app draws the covers that are missing, like the first five.
[A page](docs/SHELF.md) explains how to make a shelf of your own.

## Build and play

There is no app to download yet, so you build it, with macOS 15 or later and
Xcode:

```sh
git clone https://github.com/yo6snap/osxsms.git
cd osxsms
xcodebuild -target Shelf
open "build/Release/osxsms Shelf.app"
```

The first time, the shelf is empty. File > New Catalog… puts five free homebrew
games on it, and our two demos. Click a box twice: the shelf offers the page
where its author gives the game.

osxsms itself is inside the app of the shelf. It also works alone, and Settings…
can put RetroArch in its place.

| Console | Key | On a French keyboard |
|---|---|---|
| Direction pad | arrows | arrows |
| Button 1 | Z | W |
| Button 2 | X | X |
| Pause | P | P |
| Reset | R | R |

Escape takes you back to the shelf, and ⌃⌘F leaves the full screen. The keys are
places on the keyboard, not letters.

What a player meets first among the [known
limits](docs/ROADMAP.md#the-first-version-v010):

- There is one console, the American one. A European game plays on it too, but
  faster than on its own.
- A cartridge with another mapper than the one of Sega does not work.
- The colors are too dark: white comes out at 75%.
- The sound slowly falls behind the picture, up to a quarter of a second after
  eight minutes.
- There is no gamepad and no save state yet, and a game is lost when osxsms
  quits.
- We have only tried it on Apple silicon, with macOS 27 and Xcode 27. The app is
  built for Intel too, but no Intel Mac has run it.

## Why

Many of my projects revolve around one machine, the Master System. Their goal is
simple: to play on it.

CRT televisions are disappearing, and I want to keep playing my Master System
with the picture of a CRT. I spent several years emulating this picture. I have
been working on many other retrogaming subjects for years, and osxsms is where
they come together.

The shelf began as an experiment: a 3D model of the shelves in my childhood
bedroom. It taught me to stay as neutral as possible, so that you can dive into
that time without my own details in the way. Hence the black background, which
is a bedroom in the dark, and the reflection of a television on a desk.

## How

- **Think first.** When I was young, I jumped headfirst into the code. Now I
  like to take the time to think before I write any. So this version began with
  a [roadmap](docs/ROADMAP.md), an [architecture](docs/ARCHITECTURE.md) and
  [decision records](docs/adr/README.md).
- **Avoid a bug or own up to it.** What is not right yet is unplugged, or
  written down as a [known limit](docs/ROADMAP.md#the-first-version-v010).
- **A game is more than a ROM.** Once in its slot, a cartridge becomes one with
  the console, and extends what it can do.
- **Almost nothing to set for a newcomer, fine settings for an expert.** The
  first half is there. The second one is in the [backlog](docs/BACKLOG.md).
- **Your real collection.** One of the goals of osxsms is to help you rebuild
  your own collection in ROM form, the one you have or the one you once had.
  That is usually a reasonable number of games, not every game ever made.
- **No piracy, out of respect for the creators.** osxsms comes with no game, not
  even a homebrew one, no BIOS and no box art. It sells none, downloads none,
  and does not say where to find a commercial one. It does not support piracy in
  any form. You bring your own games, and you answer for what you play. The only
  ROMs to [download](https://github.com/yo6snap/osxsms/releases) here are those
  of our two demos, with their boxes and their manuals.

I call osxsms mine the way a maintainer does. It brings together my own code,
code by other authors, and code written with Claude. The first lines of each
file name its authors, and [REUSE.toml](REUSE.toml) speaks for the files that
cannot.

## From machine to machine

The code of osxsms is older than its name.

```mermaid
flowchart LR
  plus["2003<br>SMS Plus"] --> linux["2003<br>Linux"]
  linux --> ps2["2006<br>PS2"]
  ps2 --> psp["2008<br>PSP"]
  psp --> iphone["2011<br>iPhone"]
  iphone --> imac["2013<br>iMac, Intel"]
  imac --> mac["2026<br>macOS,<br>Apple silicon"]
  shelf["2021<br>The 3D shelf"] --> mac
  %% Two hidden boxes keep the last one clear of the buttons of GitHub
  imac ~~~ above["<br>"]:::hidden
  shelf ~~~ below["<br><br><br><br>"]:::hidden
  classDef hidden opacity:0
```

It starts with SMS Plus 0.9.4a, an emulator for DOS that Charles MacDonald
released under the GPL. In 2003, Gregory Montoir brought it to SDL, and so to
Linux. Then I took it from machine to machine, and it became osxsms on an iMac,
in 2013. The shelf was born apart, in 2021, to launch games in RetroArch. The
two meet here, and this repository only holds this last stage.

## The ship of Theseus

The planks of the ship of Theseus were replaced one by one, until none was left
of the first ones. Was it still the same ship? osxsms is on its way. Here is how
much of each age is left, in lines of code.

| Part | Lines | 2003 | 2008–2021 | 2026 | What happened |
|---|--:|--:|--:|--:|---|
| Z80 | 5,703 | 100% | | | By Juergen Buchmueller, for MAME. Not a byte has changed. |
| Sound chip | 168 | 71% | 1% | 29% | By Nicola Salmoria, for MAME. It now obeys each write at its cycle, so recorded voices can be heard. |
| FM sound | 1,020 | 100% | | | emu2413, by Mitsutaka Okazaki. It is unplugged: only the Japanese console had this chip. |
| Video chip, memory and registers | 154 | 94% | 3% | 3% | By Charles MacDonald. |
| Video chip, drawing | 256 | 21% | 74% | 5% | By Charles MacDonald, then mostly rewritten in 2008: a game can change its colors on every line. |
| Rest of the console | 444 | 70% | 10% | 21% | By Charles MacDonald. It now counts time like the American console, and the code of the Game Gear is gone. |
| Mac side of the emulator | 1,340 | 1% | 58% | 41% | The window, the keys, the picture, the sound and the files. Its save states began with Gregory Montoir. |
| Shelf | 1,041 | | 1% | 99% | The prototype left its boxes, its light and its black background, and almost none of its code. |
| Bench, tests and tools | 3,059 | | 2% | 98% | They check that a change of planks does not sink the ship. |

2003 is SMS Plus and SMS+SDL, with the code of other authors that they carry.
2008–2021 is my code, and 2026 is Claude and me. Comments do not count, nor does
the demo, which is all new. Each file was compared, line by line, with the
sources of 2003, then with the ones from before 2026. The percentages are
rounded.

## Measures

The bench plays the core of the emulator alone, and compares every picture and
every sound with a reference. It does so twice: on Apple silicon, then with the
code for Intel, under Rosetta.

| What it plays | Result |
|---|---|
| ZEXDOC: the documented instructions of the Z80 | 67 tests out of 67 |
| ZEXALL: its undocumented flags too | 57 tests out of 67 |
| SMS VDP Test: the video chip | 31 tests out of 55 |
| Five homebrew games, and two programs of our own | 19,620 pictures and their sound, all as in the references |

The tests that fail have a name: [the
architecture](docs/ARCHITECTURE.md#where-the-core-departs-from-the-console)
lists every place where the core departs from the console.

## Read more

- [A shelf of your own](docs/SHELF.md): how to put your games on the shelf.
- [Roadmap](docs/ROADMAP.md): the first version, its principles and its limits.
- [Backlog](docs/BACKLOG.md): what comes after.
- [Architecture](docs/ARCHITECTURE.md): how the two programs work, and where the
  core departs from the console.
- [The video chip](docs/VDP.md): what we know of the 315-5124, with the sources.
- [The bench](bench/README.md): how pictures and sounds are checked, bit for
  bit.
- [Copper](demo/README.md): a demo for the Master System, to download or to
  build.
- [Copper Xmas](demo-xmas/README.md): the same ball at Christmas, under the
  snow.

## Credits

- **Charles MacDonald** wrote SMS Plus, where osxsms comes from, and notes on
  the video chip that helped us check it.
- **Juergen Buchmueller** wrote the Z80, and **Nicola Salmoria** the sound chip,
  both for MAME.
- **Mitsutaka Okazaki** wrote emu2413, the FM sound.
- **Gregory Montoir** wrote SMS+SDL, which took SMS Plus to Linux.
- **Claude** wrote a part of the code and of the pages of osxsms, with me.
- **dark_igorek** made ["Sega Master
  System"](https://sketchfab.com/3d-models/sega-master-system-0ec998c9b9de4e7f956cab56bbca3c0f),
  and **mittelwerk** ["Sony Trinitron Profeel
  Pro"](https://sketchfab.com/3d-models/sony-trinitron-profeel-pro-c2571c6c61f141b69d5751988c53992d),
  the 3D models behind the first picture, both under [CC BY
  4.0](https://creativecommons.org/licenses/by/4.0/). We changed the labels of
  the cartridge and of the card, and the wire of the pad. We switched the
  console on, erased the names on the television, and put our picture on its
  screen.

Thank you to Frank D. Cringle for ZEXDOC and ZEXALL, to FluBBa for SMS VDP Test,
to emu-russia for the circuit of the video chip, to the authors of the homebrew
games, and to everyone at [SMS Power!](https://www.smspower.org), who keep the
memory of this console alive.

## License

osxsms as a whole is free software, under the [GNU General Public
License](LICENSE), version 2 or later. The files written for osxsms are under
the MIT license, so that they can serve elsewhere, and the files of other
authors keep their own terms. The Z80 is free for non-commercial use only: this
matters if you want to sell something. Each file names its license, and [a
decision record](docs/adr/0004-licenses.md) says why.

osxsms is not affiliated with Sega. The names of consoles and games belong to
their owners.
