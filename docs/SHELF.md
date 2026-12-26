<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# A shelf of your own

The shelf shows the games that one small text file names: the catalog. This
page explains how to make one, step by step, even if you have never written such
a file.

The shelf is made for a real collection, the one you have or the one you once
had. It is [not made for piracy](../README.md#how): you bring your own games.

## Your first catalog

The first time, the shelf is empty. File > New Catalog… (⌘N) asks where to put
your catalog. Next to your games is a good place, but any folder will do.

It names five games that their authors give away, and their boxes are there at
once. Click a box twice: the shelf offers the page where its author gives the
game. Put the file that you download next to the catalog, as it is: there is no
need to rename or unzip it. Click the box twice again, and osxsms plays the
game.

The last two boxes are demos of our own, [Copper](../demo/README.md) and its
Christmas version, [Copper Xmas](../demo-xmas/README.md). The page that the
shelf offers has the ROM, and the picture of its box, such as `copper-box.png`.
Put both next to the catalog. Then remove the `//` before the line `cover` of
the demo, in the catalog, and its real box is on the shelf.

The next time, the shelf opens your catalog by itself. You can have several:
File > Open Catalog… (⌘O) opens another one, and File > Open Recent has the last
ones.

The shelf shows the games of its catalog, and nothing else: a file that the
catalog does not name stays out of sight. It only reads your games and your
covers, it never changes them.

## Add a game

1. File > Edit Catalog opens the catalog in the app that your Mac uses for JSON
   files. Any text editor will do, TextEdit included: File > Show Catalog in
   Finder leads to the file.
2. Copy the block of one game, from its `{` to its `},`, and paste it after the
   last block.
3. Write the name of your file after `file`, and the name of the game after
   `title`. Delete the lines that you do not need.
4. Put the file next to the catalog, or say
   [where your games are](#where-your-games-are).
5. Save, and come back to the shelf: it reads the catalog again.

TextEdit may turn your quotes into curly ones as you type, and the shelf only
reads straight ones: there, Edit > Substitutions > Smart Quotes turns this off.

## Where your games are

The shelf looks for your games and your covers next to the catalog. If you keep
them elsewhere, say where once, at the top of the catalog, before `games`:

```json5
{
  files: "~/Games",
  covers: "~/Pictures/Boxes",
  games: [
```

`files` is the folder of your games, and `covers` the one of the pictures of
their boxes. The `~` stands for your home folder. In a new catalog, these two
lines are there already: remove the `//` before them, and write your folders.

Your files can stay in folders inside: `file: "Homebrew/Example.zip"` looks in
the folder `Homebrew` of your games.

macOS may ask you once whether the shelf can read a folder such as Documents or
Downloads. Say yes: it looks for your games and your covers there.

## How a catalog is written

Three rules are enough:

- Names go between straight quotes: `"Example"`. Numbers do not: `2024`.
- The block of a game goes between braces, and each line in it ends with a
  comma.
- Outside the quotes, what follows `//` on a line is a note for you: the shelf
  skips it.

Here is a catalog with one game, and every key:

```json5
{
  files: "~/Games",
  covers: "~/Pictures/Boxes",
  games: [
    {
      file: "Example-*.zip",
      title: "Example",
      author: "A. Developer",
      year: 2024,
      region: "US",
      box: "fat",
      cover: "Example.png",
      page: "https://example.org/example",
    },
  ],
}
```

At the top, for the whole shelf:

| Key      | What it says                  | Without it                |
| -------- | ----------------------------- | ------------------------- |
| `files`  | the folder of the games       | the folder of the catalog |
| `covers` | the folder of the pictures    | the folder of the catalog |
| `games`  | the games, one block for each | required                  |

In the block of a game:

| Key      | What it says                                         | Without it    |
| -------- | ---------------------------------------------------- | ------------- |
| `file`   | the name of the file                                 | required      |
| `title`  | the name of the game                                 | the file name |
| `author` | who made it, on the cover that the shelf draws       | nothing       |
| `year`   | the year it came out, next to the author             | nothing       |
| `region` | `"US"` or `"EU"`: see [below](#the-region-of-a-game) | `"US"`        |
| `box`    | `"fat"`, or `"slim"`: the thin box of card games     | `"fat"`       |
| `cover`  | the name of a picture                                | a drawn cover |
| `page`   | the address where its author gives it away           | no page       |

A `*` in the name of a file stands for any characters, so that the catalog does
not change with each new version of a game: `Example-*.zip` finds
`Example-1.2.zip`. When several files match, the last one by name is the game,
as in the Finder: version 1.10 comes after 1.9.

The boxes stand in the order of the catalog, from left to right. A game can be
there twice, in two boxes: many games came out in more than one.

## The region of a game

`region` is about the complete product, that is, the game: its box, the
cartridge or the card, the manual, and so on. It states the part of the world
targeted for the sale of this product: `"US"` for America, `"EU"` for Europe. A
game sold in both has two boxes, so two blocks. They can name the same file,
each with its region and its cover.

The shelf takes the region as a hint to choose the console. There is only an
American one for now: a European game says so, and offers to run there, faster
than on its own. The European console waits in the
[backlog](BACKLOG.md#the-european-console).

## A cover of your own

The cover is the paper insert of the box, laid flat as one picture: the back,
the spine, then the front, from left to right. A PNG, a JPEG or a PDF will do.
The shelf adds the dark margin of the plastic around it, and stretches the
picture over the box: crop it about 1.6 times as wide as high for a fat box, and
1.5 for a slim one. A picture 2,048 pixels high is as sharp as the shelf gets. A
PDF gets that size by itself, and loses the crop marks of the printer when it
says where they are.

Without a picture, the shelf draws a cover: the title, the author and the year,
on white paper with a gray grid.

The covers that their authors let us show are in a
[list](../tools/covers.txt): those of our two demos, for now. From the folder of
the sources of osxsms, one command brings them to a folder of yours:

```sh
python3 tools/fetch.py --covers ~/Pictures/Boxes
```

The shelf itself does not download them ([why](adr/0015-covers.md)).

## Around the shelf

- Drag to turn around the boxes. Pinch, or turn the mouse wheel, to come closer.
- Click a box to take it out, and click it again to play.
- Escape goes back: from the game to its box, then from the box to the shelf.
  The game waits where it was, until you start another one. If you came back to
  the game from another app, Escape takes you back to that app.
- View > Lighting… (⌥⌘L) changes the light, with eight sliders to play with.
  Reset gives the one of the app back.

The shelf and osxsms cover the screen. The menu bar comes back when the pointer
goes to the top. In either app, View > Exit Full Screen (⌃⌘F) makes an ordinary
window, and the same item covers the screen again. Each app remembers it.

## Another emulator

osxsms plays the games, unless you choose another emulator in osxsms Shelf >
Settings… (⌘,):

- **a core of RetroArch.** RetroArch plays many consoles, each with a core of
  its own. If you have it, the list shows its cores that play Master System
  games. Its window, its keys and the way back to the shelf are its own;
- **any other app**, with the button Other…, as long as it opens the files of
  your games.

RetroArch keeps the core that it runs with. If a game does not start, or starts
on another console, quit RetroArch and click the box again.

The region of a game is a hint for osxsms alone: another emulator chooses the
console in its own way.

## When something is wrong

A gray line at the bottom of the shelf says what is wrong, and where. The
buttons next to it open what you have to change, or to find. For example:

- `Line 23, column 7 of catalog.json: a comma or a quote is missing before “a”.`
  The comma at the end of the line above is missing.
- `Game 5 of catalog.json, “Example”: "box" must be "fat" or "slim".` The fifth
  game asks for a box that does not exist.
- `"files" names “~/Games”, which is not a folder.` The folder has another name,
  or another place.
- `The cover of “Example” is not there: “~/Pictures/Boxes/Example.png”.` The
  shelf draws a cover until it finds this one.
- `There is no “Example.zip” in “~/Games”.` It comes when you click a box twice:
  the file is not in the folder, or its name is not the one of the catalog.
- `osxsms did not start.` The rest of the line says why. osxsms is inside the
  app of the shelf, and another emulator is where you chose it.

A mistake in one game leaves the others on the shelf. A catalog that cannot be
read at all leaves the shelf as it was, until you repair it.

## Start again

File > New Catalog… makes another catalog, where you say. The one that you leave
stays where it is.
