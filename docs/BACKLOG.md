<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Backlog

What comes after the [first version](ROADMAP.md). The items are a set, grouped
by subject, in no particular order. Only technical dependencies link them: an
arrow goes from an item to an item that needs it. An item that is not in the
graph stands alone.

```mermaid
flowchart LR
  poc["POC: the display at<br>the rate of the console"] --> time["Picture, sound and<br>display in step"]
  time --> europe["The European console"]
  europe --> board["The console of your choice,<br>down to its board"]
  colors["Colors as the<br>console makes them"] --> board
  ui["What the player<br>sees and sets"] --> board
  ui --> controllers["The controllers<br>of the console"]
  ui --> states["Save states that last"]
  door["A door to the core"] --> inside["The game inside the shelf"]
  door --> host["A modern host"]
  host --> crt["A CRT shader"]
  overscan["Overscan: the whole picture,<br>borders included"] --> crt
```

Each item says what the problem is, what we already know, and when it is done.

- **Status.** `poc`: a small throwaway program has to answer a question first.
  `study`: something has to be decided first, and the study ends with a
  [decision record](adr/README.md). `ready`: nothing is left to find out or to
  decide. `idea`: not thought through yet.
- **Size.** S, M or L: an order of magnitude, and nothing more.
- **Needs.** The items that have to be done first.

Status: proposed on 2026-12-16, made a set on 2026-12-17, completed on
2026-12-18. On 2026-12-23, the items that overlapped became one. On 2026-12-24,
our demo brought two more, and the first version left one.

## The console

### Colors as the console makes them

`study`, size M

- **Problem.** Each color has two bits, and the core turns them into 0, 64, 128
  and 192 with a shift to the left. So white comes out at 75%, and the whole
  picture is darker than on a console.
- **Known.** Spread evenly, the four levels are 0, 85, 170 and 255. That is what
  the video chip does: on [its die](https://www.smspower.org/forums/post114901),
  the taps of red and green are evenly spaced. At the output of a console, TmEE
  [measured](https://www.smspower.org/forums/15700) 0, 90, 173 and 255.
- **To find out.** Whether the picture gives the levels of the chip, or the ones
  measured at the output of a console. Whether macOS shows it with the colors
  of a television of the time, or with the wider ones of a recent display.
- **Done when** white is white, the levels on the screen are the ones that the
  study chose, and the bench has recorded its new references
  ([ADR 0012](adr/0012-proof.md)) in a commit of its own.

### Overscan: the whole picture, borders included

`study`, size M

- **Problem.** A console sends more than the game: it draws a border around it,
  in a color that can change on every line. The core leaves the border out, and
  its picture has the same size for every region. So a shader that imitates a
  CRT cannot be right about the edges of the screen.
- **Known.** The size of the whole picture only depends on the region, as the
  table shows.
- **To find out.** How much of the border a television of the time left out of
  sight, so that a shader can cut the picture at the same place, even in the
  middle of a line.
- **Default.** The game alone, as today. The borders are for the shaders, and
  for whoever asks to see them. A shader gets the whole picture, and the place
  of the game in it.
- **Done when** the core draws the borders of each region, a program of the
  bench changes their color on every line, and the pixels of the game are the
  same as before.

| | America | Europe |
|---|---|---|
| Lines: top border, game, bottom border | 27 + 192 + 24 = 243 | 54 + 192 + 48 = 294 |
| Lines of a frame, with the blanking | 262 | 313 |
| Pixels: left border, game, right border | 13 + 256 + 15 = 284 | 284 |
| Pixels of a line, with the blanking | 342 | 342 |
| Width of a pixel, for a height of 1 | 1.14 (8/7) | 1.39 |
| Frames per second | 59.92 | 49.70 |

The lines and the pixels come from the notes of Charles MacDonald on the video
chip, which [our page](VDP.md#a-line) compares with other sources. A frame is
made of whole lines: the picture is not interlaced, and there is no half line.

### The shape of the pixels

`study`, size S

- **Problem.** On a television, a pixel of the console is wider than tall: by
  14% in America, and by 39% in Europe. osxsms shows it square, so its picture
  is too narrow. The ball of [Copper](../demo/README.md) looks round on a
  television, and like an egg in osxsms.
- **Known.** The [table](#overscan-the-whole-picture-borders-included) gives the
  shape of a pixel for each region. For America, a picture 7 times as high as
  the one of the console is exact: each pixel becomes 8 wide and 7 high. At
  another size, the columns cannot all have the same width.
- **Options.** Columns that differ by one pixel of the display. Or a soft edge,
  one pixel wide, between two columns.
- **To find out.** Which of the two the eye accepts when the picture scrolls, on
  a recent display and on an older one. Whether an expert wants the square
  pixels back.
- **Done when** the ball of Copper is as wide as it is tall, and nothing
  shimmers when a game scrolls.

### A CRT shader

`study`, size M

- **Needs.** [Overscan: the whole picture, borders included](#overscan-the-whole-picture-borders-included),
  [A modern host](#a-modern-host).
- **Problem.** The games of the time were drawn for a CRT, which softens the
  pixels and leaves dark lines between them. osxsms shows them sharp and square.
- **Known.** RetroArch has many shaders of this kind, and the shelf can start it
  in place of osxsms. The mask of a CRT turns into moiré when the picture is not
  [seen face on](#the-game-inside-the-shelf).
- **To find out.** Which shader, and under which license. Whether it is on from
  the first launch. Whether the brightness of a recent display (HDR) can give
  back the light that the mask takes away.
- **Done when** a trained eye accepts the picture next to a real CRT, and one
  key shows the plain pixels again.

### A more exact console

`ready`, size M

- **Problem.** The core departs from the console in
  [a list of places](ARCHITECTURE.md#where-the-core-departs-from-the-console),
  all inherited from SMS Plus: most of them in the video chip, the others in the
  mapper, in the ports of the controllers, and when nobody answers the Z80. For
  example, no flag tells the game that a line has more than eight sprites, and
  the Z80 gets 1 to 4% too many cycles.
- **Known.** The bench runs
  [SMS VDP Test](https://www.smspower.org/Homebrew/SMSVDPTest-SMS), by FluBBa.
  It is to the video chip what ZEXDOC is to the Z80, and its author
  [ran it](https://www.smspower.org/forums/viewtopic.php?t=10695) on real
  consoles. Today, 31 of its 55 tests pass. On a throwaway copy of the core,
  corrections of a few lines each brought them to 49. The last six measure the
  place of an event inside a line, to the cycle. [Our page](VDP.md) on the chip
  gives these places, with their sources.
- **Known too.** A color that changes in the middle of a line shows from the
  next line on. On a console it shows
  [at once](https://www.smspower.org/Development/Palette), with
  [a stray pixel](https://www.smspower.org/forums/13110-MidScanlineChanges)
  where the Z80 writes. We do not know of a demo that plays with it.
- **Rule.** One correction per commit, with new references when a picture or a
  sound changes ([ADR 0012](adr/0012-proof.md)).
- **Done when** the test program finds nothing wrong, and each place is
  corrected or says why it is not.

### The console of your choice, down to its board

`study`, size M

- **Needs.** [The European console](#the-european-console),
  [Colors as the console makes them](#colors-as-the-console-makes-them),
  [What the player sees and sets](#what-the-player-sees-and-sets).
- **Problem.** A player may want the console they grew up with, whatever the
  game. And the region is not all: the first Master System had several boards
  (PCB), and they did not all give the same colors.
- **Known.** With the first video chip, the 315-5124, the lowest level of blue
  is about 20% higher than the one of red and green: 0, 104, 170, 255 instead of
  0, 85, 170, 255. The dark gray turns a little blue, and white stays white.
  bfbiii [measured it](https://www.smspower.org/forums/18235) with a capture
  card and an oscilloscope. Then Furrtek
  [opened the chip](https://www.smspower.org/forums/post114901): each color has
  its strip of resistance, and the first tap of blue is not at the same place.
  The next chip, the 315-5246, does not do this.
- **Known too.** The first boards give a
  [dimmer picture](https://www.smspower.org/Development/VideoOutput), white
  included, because of the resistors between the video chip and the encoder.
- **To find out.** Which boards have the 315-5124, and what else changes between
  them: the composite picture, the FM sound of the Japanese console.
- **Limit.** The later boards of this console got the 315-5246, the chip of the
  [Master System 2](#not-planned). They stay out.
- **Default.** Nothing to choose: each game gets the console of its region. The
  player can also pick a console, and the shelf keeps the games of its region.
- **Expert.** The player also picks the board.
- **Done when** the choice of a console changes the shelf, and each board in the
  list shows the levels measured on a real one.

### The European console

`ready`, size M

- **Needs.** [Picture, sound and display in step](#picture-sound-and-display-in-step).
- **Problem.** Some games were made in Europe for 50 Hz, and only play right at
  that speed. And players who grew up there remember all of them a little slower
  and a little lower.
- **Known.** The region changes the speed, the board and the games
  ([ADR 0007](adr/0007-region.md)): 313 lines instead of 262, and a slower
  clock. The catalog states the region of each game, so the shelf knows it. But
  it only gives a file to the emulator: the region needs a way through that
  door, and [ADR 0013](adr/0013-catalog.md) tells of one that works.
- **Default.** A game starts on the console of its region.
- **Expert.** The player forces the use of a game meant for one region with a
  console of another region.
- **Done when** a European game starts on its own console, and scrolls without a
  hitch on a display set to 50 Hz, at 49.70 frames per second or less than 1%
  away, with the sound in tune.

### The board of the cartridge

`study`, size M

- **Problem.** A cartridge is more than a ROM. Once in the slot, its board and
  the console make one machine, as the board of an arcade game does: it can
  bring a mapper, RAM or a battery. osxsms knows one board, the one with the
  mapper of Sega, and takes every game for one. A game made for another board
  goes wrong, and nothing says why.
- **Known.** The board is a fact of the file: the region of the box says nothing
  of it. [FBNeo](https://github.com/finalburnneo/FBNeo) has a record for each
  arcade game, which names the function that sets up its machine.
  [Genesis Plus GX](https://github.com/ekeeke/Genesis-Plus-GX) and
  [MEKA](https://github.com/ocornut/meka) know the board of a cartridge by its
  checksum. The cartridges of Codemasters also give themselves away: their ROM
  holds a checksum of its own.
- **Rule.** The player does not have to know a board.
- **To find out.** Which boards the American and the European consoles met. How
  osxsms recognizes them: by what the ROM holds, by a table of checksums, or,
  for a game that nobody knows, by a key of the catalog.
- **Done when** a game of each board in the list starts by itself, and a game
  whose board is not in the list gets a message.

### Start from a BIOS

`study`, size M

- **Problem.** A console starts from its BIOS: the logo, the check of the
  cartridge, and on some models a game of its own when the slot is empty.
  osxsms starts the cartridge at once, as if the BIOS had already run.
- **Known.** The core maps the cartridge at address 0 from the start, and
  ignores the writes to port $3E, which turn the BIOS, the cartridge, the card
  slot, the expansion port and the RAM on and off. A BIOS also leaves traces
  that a few games read, such as the last value that it wrote to that port,
  which it keeps in RAM.
- **Rule.** The player brings the BIOS, as the games: osxsms neither ships nor
  downloads one. Without a BIOS, the console starts as it does today.
- **To find out.** Where the player puts it, and how osxsms knows its console.
  Which checks each BIOS makes before it starts a cartridge, and whether the
  homebrew games pass them. Which games behave otherwise after a BIOS.
- **Done when** a BIOS shows its logo and starts the game in the slot, or its
  own game when the slot is empty, and the bench gives the same results as
  before when there is no BIOS.

## Time

### POC: the display at the rate of the console

`poc`, size S

- **Question.** While a game is played, can the display of the Mac run at the
  rate of the console, 50 Hz for Europe and 59.94 Hz for America?
- **Known.** `CGDisplaySetDisplayMode` changes the rate. Apple says that the
  player's own setting comes back when the program ends. The display of a recent
  MacBook Pro offers both rates. They are 0.6% away from a European console, and
  0.03% away from an American one.
- **To find out.** How long the picture stays black at each change. What to do
  when Escape freezes the game, because the emulator is still there and the
  shelf wants its 120 Hz back. What happens after a crash, with a second
  display, and with a display that does not offer the rate.
- **Default.** The display follows the region that the player chose.
- **Expert.** The player forces a rate, and is in charge of the result.
- **Done when** a small program, apart from osxsms, has answered all this.

### Picture, sound and display in step

`study`, size L

- **Needs.** [POC: the display at the rate of the console](#poc-the-display-at-the-rate-of-the-console).
- **Problem.** A console, a display and a sound card have three different
  clocks. The first version follows the display, so the speed is only right near
  60 and 120 Hz, and the sound slowly falls behind.
- **Known.** An American console draws 59.92 frames per second, a European one
  49.70. Displays refresh 50, 59.94, 60 or 120 times per second, or at a
  variable rate. Measured at 59.94 Hz: the sound queue is full after eight
  minutes, a quarter of a second late, and starts to skip frames of sound.
- **Options.** For the expert, one by one or together: follow the display;
  throttle on the clock; drop or repeat a frame; stretch the sound by less than
  0.5%; change the rate of the display, if the POC says that it can be done; let
  a variable display follow the game.
- **Default.** Automatic, with nothing to understand and nothing to set.
- **Done when** one hour of play goes by without a gap in the sound, a lag or an
  uneven scroll, at 50, 59.94, 60 and 120 Hz.

## The shelf

### RealityKit

`ready`, size L

- **Problem.** SceneKit still works but no longer evolves.
- **Known.** The rules of the shelf do not depend on the 3D engine
  ([ADR 0008](adr/0008-shelf-and-3d-engine.md)). RealityKit brings materials
  based on physics, and the boxes of the time deserve them: black plastic, a
  clear and slightly grainy film, white paper, and a metallic gray grid that
  catches the light. It has no reflective floor of its own.
- **Done when** SceneKit is gone, and the reflection of the boxes on the floor
  is at least as good as before.

### The game inside the shelf

`study`, size L

- **Needs.** [A door to the core](#a-door-to-the-core).
- **Problem.** The shelf and the game are two programs, so the camera cannot
  travel from a box to a television that is already on. And on the way, seen
  from afar or at an angle, the mask and the scanlines of a CRT filter beat
  against the pixels of the display and turn into moiré.
- **Known.** It can work: the OpenGL view of the emulator, put in the window of
  the shelf, played three games in a row with the same pictures. RetroArch
  cannot do this, because it keeps its picture in its own window.
- **Tried.** Fading the mask with distance removes the large patterns and leaves
  a finer moiré. Rejected: the eye still sees it.
- **Rule.** The game is played face on, never at an angle.
- **Options for the program.** The core inside the shelf; or the core in its own
  process, which shares its pictures with the shelf and cannot take it down.
- **Options for the picture.** Two renderers, with a hidden cut between them; or
  one, with the filters off until the camera stops.
- **Done when** one movement goes from the shelf to the game and back, a trained
  eye sees no moiré at any moment, and the emulator still works alone.

### Games known by their checksum

`study`, size M

- **Problem.** The player writes a block of the catalog for each game: its file,
  its title, its box and its cover. For a whole collection, that takes a long
  time. And nothing says that a file is damaged before the game goes wrong.
- **Known.** Two public lists hold the checksums of almost every known game: the
  one of No-Intro, in the
  [database of libretro](https://github.com/libretro/libretro-database), and the
  one of [MEKA](https://github.com/ocornut/meka). A game often has several: its
  versions, its countries, and its bad dumps, some of which play just as well.
- **To find out.** What the checksum is for: to find the title and the box of a
  game, to warn the player, or both. Which list, under which license, and who
  keeps it up to date.
- **Options.** Any game starts; or an unknown one starts after a warning, as in
  MAME, which looks like the best way today; or it is refused, as in FBNeo.
- **Done when** a decision record says what osxsms does with a game that it does
  not know, and a folder of known games gets its catalog without a line written
  by hand.

### A catalog from a RetroArch playlist

`ready`, size S

- **Problem.** The player writes a block of the catalog for each game. Whoever
  uses RetroArch already has the list of their games: a playlist, a `.lpl` file.
- **Known.** The format is
  [documented](https://docs.libretro.com/guides/roms-playlists-thumbnails/). An
  entry gives the path of a file, a label and a CRC32, but not the region of the
  box, nor its cover, its author or its year. So a playlist can fill a catalog,
  not take its place: for RetroArch, two boxes with the same file are a
  duplicate, and when it saves a playlist, the keys that it does not know are
  gone (tested with the code of version 1.22.2).
- **Rule.** A playlist makes a new catalog. The shelf writes neither in the
  playlist, nor in a catalog that is already there.
- **Default.** The title is the label, without what is between brackets. The
  region comes from the label, or from the name of the folder when the label
  names several.
- **Done when** a playlist of Master System games becomes a catalog that the
  shelf opens, with a block for each game, and the playlist has not changed.

### Games in more formats

`study`, size M

- **Problem.** The shelf and the emulator open the raw dump of a cartridge, a
  `.sms` file, alone or in a zip. Collections come in other shapes: other
  archives, other extensions, and patches that translate or repair a game.
- **Known.** osxsms reads a zip by itself, with the zlib of macOS: the first
  `.sms` inside, stored or deflated, without a password. The same zlib reads
  gzip. The header of 512 bytes that some copiers put before a game is already
  dropped, in a zip as in a raw file. macOS links libarchive, which reads 7z,
  RAR, gzip, bzip2 and xz, but its SDK has no header for it. The decoder of 7z
  in the LZMA SDK is in the public domain. The license of unrar forbids the use
  of its code to rebuild the compressor, so it cannot enter a GPL program;
  libarchive reads RAR with code of its own, under the BSD license.
- **Options.** Archives: `.7z`, `.gz`, `.rar`, and the other methods of a zip,
  such as Deflate64, bzip2, LZMA and Zstandard. Raw dumps named `.bin`, which
  can hold a game of any console: the header `TMR SEGA` tells most Master System
  games apart, but many Japanese ones lack it. Patches in IPS, BPS or UPS,
  applied as the game loads, with the file of the game untouched. The
  extensions of other consoles, such as `.gg` for the Game Gear and `.sg` for
  the SG-1000, stay out: they are [not planned](#not-planned).
- **To find out.** Which archives are worth their code. What an archive with
  several games means: the first one, as today, or a box for each. Whether a
  patch is a key of the catalog, or a file of the same name next to the game.
- **Done when** the same game, raw, in a zip, a 7z and a gzip, gives the same
  pictures and sounds on the bench, a patched game plays while its file stays as
  it was, and a file that osxsms cannot read gets a message that names its
  format.

### Your own boxes on the shelf

`study`, size M

- **Problem.** A player who kept their games may have scans of the boxes. But a
  raw scan makes an ugly box: the cover is tilted, and its folds miss the edges
  of the box. And a shelf of raw scans clashes: the boxes of this console were
  never standardized, and each scanner has its own colors.
- **Known.** By hand, the work is to straighten the cover, to put its folds
  where the model of the box has its edges, then to set the white, the black and
  the levels, so that it agrees with its neighbors. The gray grid printed on the
  paper has the same step on every box: it gives the scale and the tilt of the
  scan. The proportions tell a normal box from a thin one: about 1.57 and 1.48.
  macOS can find the corners of a sheet of paper and straighten it, with nothing
  to install.
- **Rule.** The player brings the games and the scans. osxsms downloads neither.
- **To find out.** Where to stop for a player who knows nothing of all this:
  what osxsms does alone, what it asks in simple words, next to a live view of
  the box, and when a cover drawn by the app looks better than a poor scan.
- **Options.** A scan dropped on a box of the shelf; or a command line, for a
  whole folder at once; or, for a scan that anybody can find, a recipe. It says
  how the scan becomes a cover, step by step, and never holds the picture: it
  knows the scan by its checksum, and the player brings it. The recipes would
  have a repository of their own.
- **Done when** a raw scan becomes the cover of a game without an image editor,
  and does not clash with its neighbors.

## The player

### What the player sees and sets

`study`, size L

- **Problem.** The shelf and the emulator were born apart, each with its own
  keys, menus and settings. Nobody has drawn the whole yet.
- **Questions.** What does a newcomer see, with nothing to read and nothing to
  set? Where does the expert find the region, the board, the controllers, the
  rate of the display, the sound, the keys and the emulator? How does a player
  save a game, and what do they see before they go back to it?
- **Known.** The code of the save states is in the tree, unplugged
  ([ADR 0005](adr/0005-one-core-one-owner.md)).
- **Done when** a decision record shows every screen, and somebody who has never
  seen osxsms plays a game without asking anything.

### Gamepad, and keys of your choice

`ready`, size M

- **Problem.** The keys are the same for everybody, and a console is played with
  a pad.
- **Known.** The console reads its keys in one place, once per frame
  ([ADR 0005](adr/0005-one-core-one-owner.md)), so a gamepad only fills the same
  word.
- **Done when** the shelf and a game can be used from beginning to end without
  touching the keyboard.

### The controllers of the console

`study`, size M

- **Needs.** [What the player sees and sets](#what-the-player-sees-and-sets).
- **Problem.** The console was not only played with a pad: there were a light
  gun, the Light Phaser, a paddle and a trackball. The games made for them
  cannot be played with osxsms.
- **Known.** When the gun sees the beam of the television, it pulls a line of
  its port, TH. The video chip then keeps the place of the beam in its H
  counter, and the game
  [reads it](https://www.smspower.org/Development/LightPhaser). The mouse can
  aim in place of the gun, but the core has to keep this counter, which it works
  out from the cycles of the Z80 today. The
  [paddle](https://www.smspower.org/Development/Paddle) is a knob with 256
  positions. The place of the mouse can reach the console as the keys do, in one
  atomic word ([ADR 0005](adr/0005-one-core-one-owner.md)).
- **To find out.** What stands for the paddle and the trackball on a Mac: the
  mouse, the trackpad, or the stick of a gamepad. Whether the catalog can say
  which controller a game needs.
- **Default.** The controller that the game needs, and the pad for all the
  others, with nothing to set.
- **Expert.** The player picks what is plugged into each port.
- **Done when** a homebrew game made for the Light Phaser can be played with the
  mouse.

### Save states that last

`ready`, size M

- **Needs.** [What the player sees and sets](#what-the-player-sees-and-sets).
- **Problem.** The save states wait unplugged, for two reasons. They could be
  taken in the middle of a frame. And they are a raw copy of the memory of the
  program, which a new version may not be able to read.
- **Known.** A state is 66 KB. Between two frames, 2,100 saves and restores gave
  no error ([ADR 0005](adr/0005-one-core-one-owner.md)). The FM sound does not
  survive a state: its registers are saved from a copy that nothing fills.
- **Options.** A format with a version and a name for each part, so that an old
  file can always be read.
- **Done when** a state saved by one version is read by the next one, and a
  damaged file is refused with a message.

### Games that remember

`ready`, size S

- **Problem.** Some cartridges had a battery that kept the player's progress.
  Today the emulator forgets it when it quits.
- **Done when** a long game goes on the next day where it was saved.

### A message before osxsms quits

`ready`, size S

- **Problem.** A game that cannot be played gets a message. But when OpenGL, the
  sound or a file of its own fails, osxsms writes a line in a log that nobody
  reads, and quits.
- **Options.** The message box of a game that cannot be played, then osxsms
  quits. Without sound, it could also go on in silence.
- **Done when** the player reads why osxsms quits, for each of these failures.

### Screenshots

`ready`, size S

- **Problem.** To keep a moment of a game, the player only has the screenshots
  of macOS. They take the window at the size of the display, and the pixels of
  the console are lost.
- **Known.** The bench already writes the pictures of the core as PNG files,
  pixel for pixel. The [CRT shader](#a-crt-shader) changes every pixel of the
  display: its picture is the one that the player sees.
- **Options.** A key that macOS does not keep for itself, as it keeps ⌘⇧3, ⌘⇧4
  and ⌘⇧5. The files in the folder of the pictures, named after the game and the
  time. The picture of the console with or without its borders, as
  [overscan](#overscan-the-whole-picture-borders-included) shows them.
- **Done when** one key writes two PNG files: the picture of the console, pixel
  for pixel and at its own size, and the picture as the player sees it, through
  the CRT shader when it is on.

### Internationalization

`study`, size M

- **Problem.** osxsms and its shelf speak only English. On a Mac set to French,
  even the menus that macOS gives the shelf, such as Hide, Quit and Edit, are in
  English: an app runs in a language that it declares, and both programs declare
  only English.
- **Known.** Xcode keeps the words of an app in a string catalog, with their
  plural forms, for Swift, Objective-C and nibs alike. The menus of the shelf
  are already keys of translation, but its messages are plain strings, as are
  the sentences in the code of the emulator. A translation used to mean finding
  translators and paying them by the word: a language model now drafts one in
  minutes, and a player who speaks the language reads it before it ships.
- **Known too.** The words will change with
  [What the player sees and sets](#what-the-player-sees-and-sets): what is
  translated before it will be translated again.
- **Rule.** The keys of a catalog, the bench and the code stay in English:
  they are a format and tools, not words that a player reads.
- **To find out.** Which languages come after French. Whether a new catalog
  speaks the language of the Mac, comments included, since it teaches by
  example. Whether the docs follow. Whether a language written from right to
  left also puts the boxes from right to left.
- **Done when** both programs speak French on a Mac set to French, the menus of
  macOS and every message included, the tests read the messages in both
  languages, and a new language only needs its column in the string catalog.

## The demo

### Copper on a console

`study`, size S

- **Problem.** [Copper](../demo/README.md) counts every cycle of the Z80, and
  has only run in emulators. At 50 pictures per second, its music is 17% slower,
  and parts of the borders get a wrong color while a voice speaks.
- **Known.** A program can tell the region of its console: the Z80 measures the
  time between two pictures. The song and the voices are in the tree as the data
  that the Z80 reads. What makes them is not there yet: a song for
  [Furnace](https://github.com/tildearrow/furnace), and our small speech
  synthesizer.
- **To find out.** Whether the sky, the borders and the voices come out of a
  console as they do from the emulators. How the music keeps its speed at 50
  pictures per second.
- **Done when** the demo runs on an American console and on a European one, at
  the right speed, and the tree has what it takes to change the song and the
  words.

## Under the hood

### An app to download

`study`, size S

- **Problem.** You need Xcode to play. macOS blocks an app that comes from the
  web, until its developer has signed it and Apple has checked it.
- **Known.** The app is whole: osxsms is inside the shelf. Apple also asks for
  its hardened runtime, which the shelf has and osxsms has not. And the app has
  no icon yet: macOS gives it the one of any program.
- **To find out.** The best way to give the app to the players.
- **Done when** a player gets the app of each version without Xcode, and a
  double click opens it on a Mac that did not build it.

### Tests at every push

`ready`, size S

- **Problem.** The bench and the tests only run when somebody thinks of it.
- **Known.** The test programs and the games cannot be in the repository: a
  script downloads them and checks their SHA-256.
- **Done when** GitHub builds both programs and runs the tests at every push,
  and the README shows the result.

### A door to the core

`study`, size M

- **Problem.** The host reads and writes the global variables of the core, so
  every new host has to know its inside.
- **Options.** A small API of our own; or the one of libretro, which would let
  RetroArch play with our core, and our window play with other cores.
- **Known.** A prototype of the second option takes 71 lines and does not change
  the core. Five homebrew games, 3,600 frames each: same pictures, same sounds.
- **Done when** no file outside the core names one of its variables.

### A modern host

`ready`, size L

- **Needs.** [A door to the core](#a-door-to-the-core).
- **Problem.** The Objective-C host of 2013 uses OpenGL, OpenAL and
  `CVDisplayLink`, all deprecated. Xcode says so in about 120 warnings, so
  nobody would notice a new one.
- **Known.** Metal, AVAudioEngine and the display link of `NSView` replace them,
  in Swift. All the warnings but one leave with the old host, and the last one
  comes from the linker. `-Wall -Wextra` finds ten more, in the host and in the
  core. Apple has a switch that hides the ones of OpenGL, but hiding is not
  removing. On a display of 3024 × 1964 pixels, osxsms takes about 490 MB of
  memory, nearly all of it for OpenGL and its window, after ten games in a row
  as after one.
- **Done when** the new host gives the same pictures as the old one, which then
  leaves the tree, both programs build with `-Wall -Wextra` and without a
  warning, and a new warning stops the build.

### A more recent C

`study`, size M

- **Problem.** The core is written in the C of its time: structures filled by
  position, constants as macros, the bits of the hardware in hexadecimal.
- **Known.** The emulator compiles as C23 today without a new warning, and the
  bench gives the same pictures and sounds. So C23 is the target.
- **To find out.** The short list of what the code uses from it: structures
  filled by name (`.lines_per_frame = 262`, C99), atomic words (C11: the keys
  already use one), checks during the build (C11), numbers in binary
  (`0b0010'0000`) and constants with a type (C23).
- **Limits.** Only the files that osxsms wrote or changed. The ones of other
  authors stay as they are, `z80.c` first.
- **Done when** a decision record gives this list, the files of osxsms follow
  it, and the bench gives the same pictures and sounds.

## Ideas

- **A bigger shelf.** More than one row, or a row that scrolls, past 60 games.
- **The room.** The picture of the [README](../README.md), for real: the shelf
  becomes a part of the desk. The consoles of each region stand in the dark as
  the boxes do on the shelf: the player takes one, and its games appear. An
  expert opens it, down to its board. The cartridge clicks into it. The
  television has its tube, its snow and its glow, and a key gives the plain 2D
  picture.
- **A debugger.** Z80, video and sound, frame by frame.
- **A hardware dock.** It reads the cartridges of your own collection, and
  programs the rewritable ones.
- **Homebrew games from the app.** With the consent of their authors.
- **3-D glasses.** The
  [ones of the console](https://www.smspower.org/Development/3DGlasses) have
  active shutters: they open one eye, then the other, while the picture shows
  the view of each in turn. On a Mac, it could be one view only, without the
  flicker; or both, in red and cyan, for glasses made of cardboard; and much
  later, one for each eye in a headset.
- **The game as a 3D scene.** Research, and a long way off: rebuild the scene
  while the game plays, and show it with a 3D engine. The games made for the 3-D
  glasses give two views, so their depth can be computed. The others only give
  hints, such as lines that scroll at different speeds.
- **The FM sound.** The Japanese console has a second sound chip, the YM2413,
  and [add-ons](https://www.smspower.org/Development/AudioControlPort) bring it
  to the others. Its emulation is in the tree, unplugged.
- **Copper Santa.** [Our demo](../demo/README.md) at Christmas: the ball wears a
  red hat, and the stars slowly turn into snow.
- **A game as sheet music.** The notes of the sound chip, sent as MIDI to an app
  such as Logic Pro or GarageBand. An experiment of 2015 did it, and
  [can come back](ARCHITECTURE.md#the-core).

## Not planned

- **The Game Gear.** Its small screen, its colors and its keys call for another
  interface.
- **The Master System 2.** osxsms follows the first console and its video chip,
  the 315-5124. The next chip, the 315-5246, stays out, even in the later boards
  of the first console, and so do the few European games that need its taller
  pictures.
- **iOS, and other consoles.**
