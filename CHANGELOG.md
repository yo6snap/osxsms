<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# Changelog

What changes from one version to the next. The format follows [Keep a
Changelog](https://keepachangelog.com/en/1.1.0/), and the numbers follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- [Copper Xmas](demo-xmas/README.md) 1.0 is the Christmas version of Copper. A
  new catalog puts it on the shelf, in the thin box of the card games.
- The two demos can be [downloaded](https://github.com/yo6snap/osxsms/releases),
  each with a manual and a box, to print or to put on the shelf. The shelf
  offers their pages.
- A cover can be a PDF. The shelf draws it as sharp as its other covers, without
  the crop marks of the printer.
- A [script](docs/SHELF.md#a-cover-of-your-own) fetches the covers that their
  authors let us show, starting with those of our two demos.

## [0.1.0] - 2026-12-24

The first version. It brings together two programs that lived apart: an emulator
and a 3D shelf.

### Added

- The shelf shows the games that your [catalog](docs/SHELF.md) names, and draws
  the covers that are missing. A click brings a box forward, a second click
  starts the game, and Escape takes you back while the game waits.
- osxsms plays `.sms` and `.zip` files on the American console, at its own
  speed.
- Settings… can put another emulator in the place of osxsms.
- The [bench](bench/README.md) checks the core, picture by picture and sound by
  sound.
- [Copper](demo/README.md) 1.0 is a demo for the Master System.

The [roadmap](docs/ROADMAP.md#the-first-version-v010) lists the known limits.

[Unreleased]: https://github.com/yo6snap/osxsms/compare/v0.1.0...main
[0.1.0]: https://github.com/yo6snap/osxsms/releases/tag/v0.1.0
