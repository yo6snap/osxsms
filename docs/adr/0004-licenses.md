<!--
SPDX-FileCopyrightText: 2026 Olivier Parra
SPDX-FileContributor: Claude (Anthropic)
SPDX-License-Identifier: MIT
-->

# 0004. Each file says who wrote it and under which license

Status: accepted on 2026-12-17

## Context

The core comes from SMS Plus by Charles MacDonald, under the GNU General Public
License, version 2 or later. It includes work by other authors, each with their
own terms. The rest was written for osxsms.

## Decision

- osxsms as a whole is under GPL-2.0-or-later, like SMS Plus.
- The files written for osxsms are under the MIT license, so that they can serve
  elsewhere.
- The files of other authors keep their terms and their notices.
- A file that several authors wrote names them all, with the years of their
  work. A line can say who did what.
- The app and the README credit all the authors.
- Every file carries SPDX tags, following the REUSE specification. A file that
  must keep its bytes is described in `REUSE.toml` instead. `reuse lint` checks
  the whole tree.

## Consequences

- The Z80 core, `z80.c`, is free for non-commercial use only. osxsms is not
  sold. Whoever wants to sell something built on it has to replace this file or
  ask its author.
- The first version lists every file of another author, with its origin and
  its terms.
- A new file without an author and a license does not enter the repository.
