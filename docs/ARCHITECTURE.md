<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Architecture

This is how the first version, `v0.1.0`, is made (see the
[roadmap](ROADMAP.md)). The [decision records](adr/README.md) say why it looks
like this.

## The big picture

Two programs, and one door between them. The shelf is an app of its own,
osxsms Shelf, and the emulator is osxsms.

```
 the shelf                                osxsms, the emulator
 +-------------------------------+        +-------------------------------+
 | App      one window, menus    |        | App      one window, menus,   |
 |          starts the emulator  |        |          keys                 |
 +---------------+---------------+        +-------------------------------+
 | Library       | Shelf         |        | Host     picture (OpenGL),    |
 | catalog,      | boxes,        |        |          sound (OpenAL),      |
 | files,        | selection,    |        |          display link         |
 | covers        | camera        |        +-------------------------------+
 |               +---------------+        | Core     Z80, video, sound,   |
 |               | SceneKit      |        |          cartridge, zip       |
 +---------------+---------------+        +-------------------------------+
   Swift                |                   Objective-C and C   ^
                        |                                       |
                        +--- "open this game", through macOS ---+
                             or RetroArch instead
```

In each program, a part only knows the parts below it. The two programs share no
code: the shelf does not know how a game runs, and the emulator does not know
where a game comes from.

```
osxsms.xcodeproj
Shelf/
  App.swift             the menus
  ShelfWindow.swift     the window, which covers the screen
  Emulator.swift        which emulator, and how it gets a game
  SettingsView.swift    the setting that chooses it
  LightingView.swift    the sliders of the light
  Library/              catalog, files, covers
  Shelf/                model, input, SceneKit renderer
  Assets/               box meshes, icon
ShelfTests/             library, shelf
osxsms/                 the emulator: its host, and the core in emu/
bench/                  the bench, a command line around the same core
Tests/                  loading, region, picture size, sound chip, zip reader,
                        and the programs of our own
demo/                   Copper, a demo for the console, built apart with make
demo-xmas/              its Christmas version, built the same way
docs/                   this file, the roadmap, the backlog, the decisions, the
                        facts about the video chip, and the pictures
tools/                  scripts: fetch test programs and covers, make the boxes,
                        measure
LICENSES/               the text of each license
REUSE.toml              the license of the files that cannot say it themselves
```

The Xcode project uses synchronized folders: a file added to a folder is part of
the program, and the project file does not change.

## The door

The shelf asks macOS to open a game with an application, as the Finder does.
That is all it needs, so the emulator can be any application that opens a `.sms`
or a `.zip` file. One setting chooses it, in osxsms Shelf > Settings… (⌘,).
Without it, this is the osxsms that comes inside the app of the shelf, in
`Contents/Helpers`.

RetroArch needs more: it plays nothing without the name of a core, the part of
it that knows a console. So the setting can also be one of its cores, and the
shelf writes this core and the game on the command line of RetroArch as well
([ADR 0014](adr/0014-emulator-setting.md)).

- **Closed or running, the emulator gets the file.** If it is closed, macOS
  starts it and gives it the file just before it says that the launch is over.
  If it is running, the same process gets the second file.
- **The same game goes on, another one takes its place.** osxsms never runs two
  games at once.
- **The shelf knows when the emulator ends**, whether it quit or crashed, and
  comes back to the front.

Started alone, osxsms asks for a file, as it always did. File > Open… (⌘O) asks
for another one: the game waits meanwhile, and goes on if no other takes its
place.

## From the shelf to the game, and back

```
             click a box           click it again
  +-------+ -------------> +-----+ --------------> +---------+
  | Shelf |                | Box |                 | Playing |
  +-------+ <------------- +-----+ <-------------- +---------+
            click elsewhere            Escape
               or Escape
```

- **Shelf.** All the boxes are in one row, made for fewer than 60 games. Drag
  turns around it; a pinch or the mouse wheel zooms. Pushed away, the wheel
  brings the shelf closer, whatever the direction of the scrolling in macOS.
- **Box.** One box came forward.
- **Playing.** The emulator is in front, on black, at the largest whole multiple
  of 256 × 192 pixels that fits, so that all the pixels of the console have the
  same size. The picture stays below the camera of a MacBook, which hides the
  top rows of its display.

Both programs cover the screen, in windows without borders: macOS does not
switch Spaces between them, and nothing slides from one to the other. The Dock
and the menu bar come back when the pointer goes to the edge of the screen. In
either program, View > Exit Full Screen (⌃⌘F) makes its window an ordinary one,
and the same item covers the screen again. Each program remembers it.

osxsms plays when it is in front and freezes when it is not, picture and sound
([ADR 0005](adr/0005-one-core-one-owner.md)). So Escape only has to hide it: the
shelf is behind, and the same box finds the game and its music where they were.
macOS brings back the app that was in front before the game: the shelf or, after
a detour, another one, as everywhere else on a Mac.

Reading a game takes a few milliseconds, even from a zip file, so there is no
waiting screen. If osxsms cannot read it, it says why and gives way to the
shelf.

## One frame

At each refresh of the display, on the thread of the display link:

1. **Time.** One frame of the console every N refreshes, N being the rate of
   the display over that of the console, rounded: 1 at 60 Hz, 2 at 120 Hz. This
   is the minimum; the rest is in the
   [backlog](BACKLOG.md#picture-sound-and-display-in-step).
2. **Keys.** They are read just before the frame runs.
3. **Core.** `sms_frame` runs 262 lines of 228 cycles, or
   [a little more](#where-the-core-departs-from-the-console). Before a write to a
   sound chip, this chip plays up to the cycle of the write.
4. **Picture.** 256 × 192 bytes, two bits each for red, green and blue, become
   a texture.
5. **Sound.** The 368 samples of the frame, at 22,050 Hz, stereo, join the
   OpenAL queue.

## Threads

| Program | Thread | Owns |
|---|---|---|
| Shelf | Main | everything, except the drawing and the covers |
| Shelf | SceneKit | nothing of ours: it draws the nodes that the main thread moves |
| Shelf | Covers, up to eight | one picture each, until it is a texture |
| osxsms | Main | window, menus, keys; the console while no frame can run |
| osxsms | Display link | the console and its sound queue, from the first frame to the last |

In osxsms, three things cross threads, and nothing else does:

- the keys, as one atomic word ([ADR 0005](adr/0005-one-core-one-owner.md));
- the console itself, handed over when the display link starts and stops;
- the OpenGL context, under its own lock, when the window changes size.

## The core

The core is C, written between 1998 and 2008, with one console in global
variables. It works and it is tested, so it changes as little as possible:

- **the clock**, which mixed European and American values, is fully American,
  and everything that depends on the region goes through `Region`
  ([ADR 0007](adr/0007-region.md));
- **the sound chip** obeys each write at its cycle. In SMS Plus, the last values
  of a frame made its whole sound, and the recorded voices of the games were
  lost. We checked it against
  [its circuit](https://github.com/emu-russia/SEGAChips/tree/main/SMS-VDP),
  drawn by emu-russia: with what five homebrew games send in a minute, the same
  waves change in the same 16 cycles;
- **loading** returns the reason of a failure, and accepts games up to 4 MB;
- **the code of the Game Gear** left the tree, as this console is
  [not planned](BACKLOG.md#not-planned);
- **the MIDI code**, an experiment of 2015, left it too. It can come back
  through `snd.callback`, which SMS Plus already had: the core gives it each
  byte written to the sound chips. Nothing uses it yet.

`z80.c` is not touched at all. It passes the 67 tests of ZEXDOC. In ZEXALL it
fails 10 tests out of 67, all in flags that the maker of the Z80 left
undocumented and that ZEXDOC ignores.

The picture is drawn one line at a time, as in SMS Plus by Charles MacDonald:
the core draws a line, then runs the Z80 for the 228 cycles that the line lasts.
So a game can change what comes next while the picture goes down the screen: the
scrolling, the registers, the colors.

The colors needed more. In SMS Plus, a picture of one byte per pixel has a
single palette, so all its lines end up with the last colors of the frame. This
limit has been gone since 2008: each pixel takes its final color when its line
is drawn. A game can then change its colors on every line, to part the sky from
the ground, for example. The line is the limit that remains: a color changed in
the middle of one shows on the next.

The comments say what each bit of the video chip means where the code uses it,
and [a page of its own](VDP.md) gathers what we know of this chip, with the
sources.

The host still uses the variables of the core directly. A real door to the core
is [in the backlog](BACKLOG.md#a-door-to-the-core).

### Where the core departs from the console

The core imitates the first Master System one line at a time. What it does not
do like the console was already so in SMS Plus, and stays so in the first
version. The corrections are
[in the backlog](BACKLOG.md#a-more-exact-console). A comment marks each place in
the code.

The bench measures the video chip with SMS VDP Test. Of its 55 tests, 31 pass
and 24 fail, and three of the 31 pass by chance: they look for the flag of too
many sprites, and find the one of the line interrupt in its place.

**Time**

- **The end of a line.** The Z80 ends the instruction that it has started, and
  the next line does not take these cycles back. In the games of the bench, the
  Z80 gets 1 to 4% too many.
- **The middle of a line.** The chip draws while the Z80 runs. The core draws
  the whole line, then runs the Z80. So a color changed in the middle of a line
  shows on the next one, and the flags of the sprites are up from the start.
- **The H counter.** The chip keeps the count of the moment when the TH pin of a
  controller port goes up. The core gives a new one at each read, and it goes
  backwards. It also goes up to A8, when the chip jumps from 93 to E9.
- **The frame flag.** It goes up at the start of line 0xC0 instead of its end.
- **The two interrupts.** The chip looks at the bits that allow them, IE0 and
  IE1, at any time. The core does so once per line: IE1 up to line 0xC0, then
  IE0 up to line 0xDF.

**Ports and registers**

- **The address.** The first byte written to the control port already changes
  the low half of the address. In the core, only the second one does.
- **The read buffer.** A byte written to the data port also goes to the buffer
  of the next read. In the core, it does not.
- **The mirrors.** The console looks at three bits of a port, so the counters
  and the PSG answer from 0x40 to 0x7F, and the video chip from 0x80 to 0xBF.
  The core only knows 0x7E, 0x7F, 0xBD, 0xBE and 0xBF.
- **The masks.** In registers 2 to 6, some bits cut the address of a table when
  they are 0. The core ignores them, except bit 0 of register 2: then the chip
  shows rows 0 to 11 in place of rows 16 to 27, and the core nothing.
- **The low bits of the status.** On the chip, bits 4 to 0 hold noise. In the
  core, 0.
- **The vertical scroll.** The chip reads register 9 once per frame, the core on
  every line.
- **The modes of the TMS9918**, for the games of the SG-1000, are not drawn.

**Sprites and background**

- **More than eight sprites on a line.** The chip tells it in bit 6 of its
  status, even when the display is off. The core never does, and uses this bit
  for the line interrupt.
- **Collisions.** The chip also tells those that nobody sees, behind a tile with
  priority or in the border. The core does not.
- **Zoomed sprites.** The chip doubles the width of the first four of a line
  only, the core that of all eight.
- **The fine scroll.** On the left, the chip fills with one color the pixels
  that a scroll uncovers. The core draws the end of a tile there.

**Around the video chip**

- **The mapper.** On a cartridge, the first KB never leaves page 0, where the
  interrupts are. In the core, it goes with the rest of the page. And after a
  reset, the Z80 finds page 0 at 0x8000, when the mapper of Sega puts page 2.
- **The controllers.** They answer at every port from 0xC0 to 0xFF, and the core
  only knows 0xC0, 0xC1, 0xDC and 0xDD. Their TH pins give 1 when nothing drives
  them. In the core, they give 0, then what the game last wrote to port 0x3F.
- **The empty bus.** Nobody answers at ports 0x00 to 0x3F, nor when an interrupt
  looks for a byte: the console gives the last byte of the instruction, or a
  random one. The core gives 0xFF, like the Master System 2.
- **The start of a noise.** The clock of the noise goes on while the noise
  follows tone 2. In the core, it does not. So after a write to its register, a
  noise can start one step earlier or later than on the console.

## Games and catalog

A shelf is a catalog: a JSON5 file that the player opens, wherever it is
([ADR 0013](adr/0013-catalog.md)). It says what is on the shelf: one block per
game, in the order of the shelf, and nothing else shows. The games, `.sms` and
`.zip` files, stay where the player keeps them. The player writes the catalog by
hand, as [A shelf of your own](SHELF.md) explains:

```json5
{
  files: "~/Games",              // default: the folder of the catalog
  covers: "~/Pictures/Boxes",    // the same
  games: [
    {
      file: "Example.zip",       // the only required key
      title: "Example",          // default: the name of the file
      author: "A. Developer",    // printed on the cover that the app draws
      year: 2024,
      region: "US",              // or "EU": the area targeted for its sale
      box: "fat",                // or "slim", the thin box of the card games
      cover: "Example.png",      // default: a cover drawn by the app
      page: "https://…",         // where its author gives it away
      silver_grid: true,         // for later: the gray grid is metallic
    },
  ],
}
```

- `file` and `cover` are paths. They start from `files` and `covers`, or from
  the folder of the catalog when these keys are not there. A path can also start
  from the root of the disk, `/`, or from the home folder, `~`.
- `region` qualifies the complete product, that is, the game: its box, the
  cartridge or the card, the manual, and so on. It states the geographical area
  targeted for the sale of this product, `"US"` when the key is not there. It
  can serve as a hint to select the console to use. The first version only has
  the American one: a European game says so, and can still run there.
- Two games of the catalog can name the same file: a game often came out in more
  than one box, and in both regions.
- A game stays on the shelf even when its cover or its file is missing. The app
  draws the cover. It names the missing file when the player wants to play, and
  offers to open the page, or the folder where the file should be.
- A `*` in the name of a file stands for any characters, because the name of a
  homebrew game often holds its version. When several files match, the last one
  by name is the game.
- Comments and trailing commas are allowed (JSON5), unknown keys are ignored.
- A mistake in the catalog gives a message that says where it is: the line, or
  the game and the key. A mistake in one game leaves the others on the shelf. A
  catalog that cannot be read leaves the shelf as it was.
- The messages are one gray line at the bottom of the shelf: the first mistake,
  how many more there are, and buttons for what the player can do about it.
- The first time, the shelf is empty, and its line has two buttons: one opens a
  catalog, the other asks where to put a new one. A new catalog names five
  homebrew games that their authors give away, and our two demos, with their
  pages. The player brings the files. Its settings apart, the app makes no other
  file.
- The next time, the shelf opens the last catalog again. The File menu keeps the
  last ten.
- The shelf reads the catalog when it starts, and again each time it comes to
  the front. The box that came forward stays there if its game does.
- The argument `-Catalog <path>` opens another catalog, for the tests, and for a
  picture made with free games. The shelf does not remember it. A path with
  spaces goes between quotes, in the arguments of a scheme in Xcode as in a
  shell: `-Catalog "~/Some Games/catalog.json"`. The app expands the tilde
  itself.

## The shelf

The rules are plain Swift and know nothing about 3D: which boxes, in which
order, at which position in meters; which one is selected; what a click does;
how far the camera can go. The renderer draws this state and answers one
question: which box is under this point?

A box is 129 × 178 mm, and 26 mm thick, or 13 mm for the slim one. Its cover is
one picture of the paper insert laid flat: back, spine, front. The app adds the
dark margin of the plastic around it.

Every cover has smaller copies of itself (mipmaps), and a box shows the one that
fits its size on the screen. Without them, thin lines shimmer from afar as soon
as the camera moves. The GPU makes the copies of a picture. The app draws its
own covers again at each size, because a plain copy loses the grid and turns the
titles pale.

A cover is at most 2,048 pixels high, and less from 29 games on, so that all of
them never take more than 1 GB of memory, copies included.

The look comes from the prototype, and its numbers are kept: black background,
two spots, and the reflection of the boxes that fades on the floor. Its eight
lighting sliders are in a panel that opens from View > Lighting… (⌥⌘L). The app
remembers them, and a button gives the numbers of the prototype back.

The shelf has its own clock, the one of the display, up to 120 pictures per
second. It only draws when something moves. The speed of a game is none of its
business.

## Errors

No game makes a program quit. A function that can fail returns the reason, and
the program shows it. A missing cover or a missing file never hides a game.

One thing is left: when OpenGL, the sound or a file of its own fails, osxsms
quits without a message. It is in the
[backlog](BACKLOG.md#a-message-before-osxsms-quits).

## Tests

| What | How |
|---|---|
| Z80 | ZEXDOC must pass; ZEXALL must not lose any of its 57 passes |
| Video chip | SMS VDP Test must not lose any of its 31 passes, out of 55 |
| Core | five homebrew games, and a program of our own that changes its colors on every line, played by a script: checksums of every picture and every sound |
| Sound chip | tiny games that the test makes: the two noises step by step, the volumes of a voice, new periods, silence |
| Size of the picture | the largest whole multiple, on several displays and in windows |
| Zip reader | archives made by the test, truncated and damaged ones, with the sanitizers of clang |
| Library, shelf | unit tests, without a window: the scheme `ShelfTests` in Xcode, or `xcodebuild -scheme ShelfTests test` |
| The door | a tiny application plays the part of the emulator: closed, running, crashed |
| Threads | a session under Thread Sanitizer |
| Licenses | `reuse lint` |

The test programs and the games are not in the repository, except our own: a
script downloads them and checks their SHA-256. Without them, their tests are
skipped and say so.

When a change is meant to be seen or heard, one command records the references
again, and the bench writes the pictures and the sound as PNG and WAV files,
outside the repository ([ADR 0012](adr/0012-proof.md)).
