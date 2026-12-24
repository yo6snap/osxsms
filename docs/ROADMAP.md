<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Roadmap

osxsms is a Sega Master System emulator for macOS, with a 3D shelf to choose a
game from. It aims to bring back the whole moment, not only the picture: a dark
bedroom in the late 1980s, a shelf of games, a box you pull out, a cartridge you
push in, a television that lights up.

Status: the first version, `v0.1.0`, was finished on 2026-12-24. Its twelve
steps are done, and its "done when" list is true. This page describes it.
Everything that comes after it is in the [backlog](BACKLOG.md).

The roadmap was accepted on 2026-12-17, with steps 5, 7 and 8 added on
2026-12-18, and step 10 on 2026-12-22. The same day,
[ADR 0013](adr/0013-catalog.md) changed steps 4 and 5. Steps 9 and 11 became
smaller on 2026-12-23, and step 12 on 2026-12-24. No date is promised: a version
is out when its "done when" list is true.

## Principles

- **Exact first.** Speed, colors and sound follow the hardware. What is not
  exact is written down.
- **Dark and quiet.** A black background, and nothing that pulls the player out
  of the moment.
- **One kind of change per commit.** A commit moves code, or changes what the
  player sees and hears. Never both.
- **Proof before opinion.** Reference pictures and sounds tell whether a change
  broke something. For what only the eye can judge, the eye decides.
- **Avoid a bug or own up to it.** What cannot be fixed yet is unplugged, or
  written down as a known limit.
- **A real collection, and no piracy.** osxsms helps players rebuild the
  collection that they have, or once had: usually a reasonable number of games.
  It offers no game and downloads none, and does not say where to find a
  commercial one.
- **Nothing that belongs to others.** No game, no BIOS and no box art in the
  repository, homebrew games included.

## The first version, v0.1.0

osxsms starts from an emulator written between 2013 and 2019, and from the
prototype of a 3D shelf written in 2021. The first version makes them work
together and keeps them apart
([ADR 0003](adr/0003-two-programs-one-project.md)):

- **the shelf** shows the player's games and starts an emulator: osxsms, or
  RetroArch for the curious;
- **the emulator** plays one game, and still works alone.

Both keep their technologies, even the deprecated ones
([ADR 0001](adr/0001-merge-first.md)).

Steps, each one leaving programs that work:

1. **One project.** One Xcode project builds both programs. Pictures and sound
   stay the same, bit for bit.
2. **The bench.** A command line runs the test programs of the Z80 and of the
   video chip, and compares games with reference pictures and sounds, on both
   slices of the emulator: arm64, and x86_64 under Rosetta. One command records
   new references, and another writes pictures and sound as PNG and WAV files,
   to see and hear a change before it is accepted. Then the clock of the core
   becomes fully American, in a commit of its own.
3. **The emulator opens its door.** It plays the game that another program gives
   it, and can change games without quitting. Only one thread at a time touches
   the console, Escape freezes the game and its sound, and the save states are
   unplugged ([ADR 0005](adr/0005-one-core-one-owner.md)). A damaged file gives
   a message. A game does not run twice as fast on a 120 Hz display. The keys
   are places on the keyboard, and buttons 1 and 2 are no longer crossed
   ([ADR 0009](adr/0009-input-from-appkit.md)). Everything in the core and the
   emulator that depends on the region goes through `Region`, and `europe` is
   refused while the European console is in the backlog
   ([ADR 0007](adr/0007-region.md)).
4. **The library.** The shelf shows the games that its catalog names, `.sms` and
   `.zip` files, and nothing else. The app draws the covers that are missing.
   The catalog also states the region of each game, ready for the day the
   European console comes ([ADR 0013](adr/0013-catalog.md)).
5. **A shelf of your own.** The boxes of the prototype leave its code: from now
   on, a shelf is what its catalog says. This step follows the library at once,
   because the library replaces the list that the prototype keeps in its code.
   The player opens the catalog, wherever it is. [A page](SHELF.md) explains how
   to write one, to a player who has never written JSON. A new catalog, a few
   free homebrew games with their authors and their pages, shows how by example.
   The player brings the games and the covers: none of them enters the
   repository.
6. **The shelf starts the game.** A click brings a box forward, a second click
   starts the game, Escape goes back to the shelf. Both programs cover the
   screen, on black, without a change of Space, and the game is drawn at the
   largest whole multiple of its size that fits. One setting chooses the
   emulator. The shelf follows the display, up to 120 pictures per second. Its
   lighting sliders move to View > Lighting…, and the mouse wheel zooms like a
   pinch.
7. **A clean tree.** What osxsms does not use leaves it: the code of the Game
   Gear, which is [not planned](BACKLOG.md#not-planned), the MIDI code, and dead
   code. A `.gg` file is refused with a message. The save states stay,
   unplugged, and so do the country and the FM sound of the Japanese console.
   Before anything leaves, the bench learns to watch the colors that change on
   every line, with a small program of our own.
8. **Comments.** Few and short: they tell a reader what the code cannot say by
   itself. The ones of the video chip say more, so that nobody needs its
   documentation at hand: what each bit of the status and of the registers means
   where the code uses it, how an interrupt reaches the Z80, and the timing. A
   [page of its own](VDP.md) gathers these facts with their sources, under the
   MIT license, so that they can serve elsewhere. The sound chip gets more than
   comments: the recorded voices of the games are heard, and its noise is in
   tune.
9. **The picture.** The [README](../README.md) opens with a picture of the
   moment osxsms aims at, a 3D scene rendered with Cycles, the path tracer of
   Blender: a Master System, based on a model by dark_igorek, and a CRT
   television, based on a model by mittelwerk and seen through a CRT shader of
   RetroArch. Only its picture and the green light of the console light the
   scene. On its screen, [Copper](../demo/README.md), a demo that anyone can
   build: it is ours, so it needs no permission. It has copper bars as on the
   Amiga, a ball that bounces, a tune and two voices. Another picture shows the
   shelf, with the covers that the app draws.
10. **The story.** The README says why osxsms exists: the motivations and the
    philosophy of the project. A timeline follows its code from SMS Plus 0.9.4a,
    in 2003, to macOS today, through the machines that it ran on. Like the ship
    of Theseus, osxsms has changed its planks one by one: a table says which
    parts still come from SMS Plus and its third-party code, which were
    rewritten, and which are new.
11. **A tidy backlog.** All the ideas that came up along the way are in the
    [backlog](BACKLOG.md), each one once: the ones that overlapped are now one.
12. **Finish.** One app, licenses, README, measures, first version: `v0.1.0`.
    The [app to download](BACKLOG.md#an-app-to-download) comes after it.

Done when:

- ZEXDOC passes, 67 tests out of 67, ZEXALL keeps at least its 57, and SMS VDP
  Test its 31 out of 55;
- the reference games give the same pictures and sounds as before, except where
  a commit says why they change;
- new references take one command, and a change can be seen and heard next to
  the version before, as PNG pictures and WAV sound;
- the shelf looks at least as good as the one of the prototype, with the covers
  of a player and with the ones that the app draws;
- ten games can be played one after the other from the shelf, with a damaged
  file among them;
- a frozen game comes back where it was, with its music, and nothing is heard in
  the meantime;
- when the emulator quits or crashes, the shelf is still there, as it was;
- RetroArch takes the place of osxsms by changing one setting;
- Thread Sanitizer finds nothing in a session that covers the shelf and a game;
- the README tells why osxsms exists, and where each part of its code comes
  from;
- `reuse lint` passes.

Known limits of this version:

- the sound slowly falls behind the picture, up to a quarter of a second after
  eight minutes of play. A study of time is in the
  [backlog](BACKLOG.md#picture-sound-and-display-in-step);
- the colors are too dark: their bits are shifted instead of spread over the
  range, so white comes out at 192 out of 255. The fix is in the
  [backlog](BACKLOG.md#colors-as-the-console-makes-them);
- a color can change on every line, but not in the middle of one: the change
  shows on the next line;
- the border that the console draws around the game is left out. It is in the
  [backlog](BACKLOG.md#overscan-the-whole-picture-borders-included);
- the core departs from the console in other places, above all in its video
  chip. The
  [architecture](ARCHITECTURE.md#where-the-core-departs-from-the-console) lists
  them, and their correction is in the
  [backlog](BACKLOG.md#a-more-exact-console);
- there is one console, the American one. A European game says so, and can still
  run on it, faster than on its own. The European console is in the
  [backlog](BACKLOG.md#the-european-console);
- osxsms knows one kind of cartridge, the one with the mapper of Sega. The
  others are in the [backlog](BACKLOG.md#the-board-of-the-cartridge);
- the shelf has a single row, made for fewer than 60 games;
- there are no save states, and a game is lost when the emulator quits.
