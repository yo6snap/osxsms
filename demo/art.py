#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Draws everything that Copper shows, from formulas: the ball, the floor, the
stars, the letters, the sky from night to night, and the curves of the moves.
It also turns message.txt into what the letters of the top of the screen read.

  python3 art.py <folder>

copper.asm includes the files that it writes in this folder.
"""

import math
import os
import struct
import sys


def rgb(r, g, b):
    """A color of the video chip: two bits for each component."""
    return r | g << 2 | b << 4


# --- The ball -----------------------------------------------------------------

# A line shows 8 sprites, so 64 pixels at most. A pixel of an NTSC television is
# 8/7 as wide as tall: the ball is 74 lines tall to look round there.
BALL_WIDTH, BALL_HEIGHT = 64, 80                # its box: 8 x 5 sprites of 8 x 16 pixels
BALL_LAST = 76                                  # the last line of the ball in its box
TILT = .29
RED = (rgb(3, 0, 0), rgb(2, 0, 0), rgb(1, 0, 0))        # in the light, then in the shade
WHITE = (rgb(3, 3, 3), rgb(2, 2, 3), rgb(1, 1, 2))
BALL_FIRST = 4                                  # its 12 colors, from this one on

# The rows of sprites in the order of their table. A line shows the first 8 only:
# the rows 1 and 3 come before the row 2, so they hide it when the ball flattens.
SPRITE_ROWS = ((1, 0, 8), (3, 0, 8), (2, 0, 8), (0, 1, 7), (4, 1, 7))


def ball_pixel(x, y, turn):
    """The ball turns by 5 degrees 12 times, then looks the same. The tiles do the
    first three turns, and the colors turn by 15 degrees: 4 of them for each shade."""
    u, v = (x - 31.5) / 32, (y - 39.5) / 36.7
    q = u * u + v * v
    if q > 1:
        return 0
    z = math.sqrt(1 - q)
    across = u * math.cos(TILT) - v * math.sin(TILT)
    down = u * math.sin(TILT) + v * math.cos(TILT)
    longitude = math.degrees(math.atan2(across, z)) + 5 * turn
    latitude = math.degrees(math.asin(max(-1, min(1, down))))
    place = (math.floor(longitude / 15) + 2 * (math.floor(latitude / 30) + 9)) % 4
    light = -.5 * u - .62 * v + .6 * z + (.07 if (x + y) & 1 else -.07)
    shade = 0 if light > .42 else 1 if light > .06 else 2
    return BALL_FIRST + 4 * shade + place


def ball_tiles():
    out = b""
    for turn in range(3):
        for row, first, last in SPRITE_ROWS:
            for column in range(first, last):
                for y in range(16 * row, 16 * row + 16):
                    out += planes([ball_pixel(8 * column + x, y, turn) for x in range(8)])
    return out


def ball_colors():
    """The 12 colors, for each of the 4 turns of 15 degrees."""
    return bytes((WHITE if (place + turn) % 4 >= 2 else RED)[shade]
                 for turn in range(4) for shade in range(3) for place in range(4))


def planes(pixels):
    """The four bytes of a line of a tile."""
    return bytes(sum((p >> plane & 1) << 7 - i for i, p in enumerate(pixels)) for plane in range(4))


# --- The floor ----------------------------------------------------------------

HORIZON = 126
FLOOR = 128                                     # its first line of tiles; the two lines above are black
FLOOR_COLORS = (                                # the dark squares and the light ones: in the shadow, then outside
    (rgb(0, 0, 0), rgb(0, 0, 0), rgb(0, 0, 1), rgb(1, 0, 1)),
    (rgb(0, 0, 0), rgb(0, 0, 0), rgb(1, 0, 1), rgb(2, 0, 2)),
    (rgb(0, 0, 0), rgb(1, 0, 1), rgb(1, 0, 2), rgb(3, 1, 3)))
SHADOW_ROWS = (19, 20)                          # the rows of tiles where the shadow lives
SHADOW_COLUMNS = (6, 27)


def square(x, y):
    """0 or 1, every other square of the floor from the one in the middle. They never move."""
    return math.floor((x - 127.5) / (.78 * (y - HORIZON + .5)) + .5) & 1


def floor_lines():
    """For each line: where it is on the floor, in sixteenths of a square, times 8,
    plus the number of its colors."""
    out = []
    for y in range(FLOOR, 192):
        d = y - HORIZON + .5
        zone = 0 if d < 7 + (y & 1) * 3 else 1 if d < 22 + (y & 1) * 5 else 2
        out.append(math.floor(3520 / d) % 32 << 3 | zone)
    return bytes(out)


def floor_colors():
    """The four colors of a line, for each zone: for an even square, then an odd one."""
    return bytes(c for a, b, c, d in FLOOR_COLORS for c in (a, b, c, d, b, a, d, c))


def shadow_widths():
    """Half of the width of the shadow, for each height of the ball divided by 4,
    on its 8 pairs of lines, from the middle to the ends."""
    out = []
    for step in range(24):
        size = max(0, 1 - step * 4 / 130)
        for line in range(8):
            v = (line + .5) / (8 * size) if size else 1
            out.append(max(5, round(33 * size * math.sqrt(1 - v * v))) if v < 1 else 0)
    return bytes(out)


# --- The stars and the letters, in the sky ------------------------------------

STAR = 1                                        # its color, and the one of the letters
BLACK = 2                                       # around the letters
STAR_PLANES = (2, 0, 1, 0, 2, 1, 0, 1)          # for each line of a tile: 0 is the farthest one
STAR_SPEEDS = (112, 214, 326)                   # in 256ths of a pixel per picture

FONT = {
    "C": (14, 17, 16, 16, 16, 17, 14), "O": (14, 17, 17, 17, 17, 17, 14), "P": (30, 17, 17, 30, 16, 16, 16),
    "E": (31, 16, 16, 30, 16, 16, 31), "R": (30, 17, 17, 30, 20, 18, 17), "A": (14, 17, 17, 31, 17, 17, 17),
    "S": (15, 16, 16, 14, 1, 1, 30), "G": (14, 17, 16, 23, 17, 17, 15), "N": (17, 25, 21, 19, 17, 17, 17),
    "T": (31, 4, 4, 4, 4, 4, 4), "D": (30, 17, 17, 17, 17, 17, 30)}

# The size of a dot of a letter, the tiles of its box, its place in it, and the letters to draw
LETTERS = (("BIG", 6, 5, 7, 5, 7, "COPER"), ("SMALL", 5, 4, 6, 4, 6, "ACESGRNTD"))


def letter(name, dot, columns, rows, left, top):
    pixels = [[0] * (8 * columns) for _ in range(8 * rows)]
    for edge, color in ((3, BLACK), (0, STAR)):
        for j, bits in enumerate(FONT[name]):
            for i in range(5):
                if bits >> 4 - i & 1:
                    for y in range(top + j * dot - edge, top + j * dot + dot + edge):
                        for x in range(left + i * dot - edge, left + i * dot + dot + edge):
                            pixels[y][x] = color
    return pixels


def no_star(row, column):
    """These cells stay on the screen beside the words, whose colors would light a star."""
    side = min(column, 31 - column)
    return side < 4 and 2 <= row < 8 or side < 2 and 8 <= row < 14


STARS = 128
STAR_SHAPES = ((0, 1), (1, 3), (2, 0), (3, 2))                          # line and column: the flips make 16 of them


def stars():
    """Where they are: (row, column, shape, flips). The two upper rows are for the message."""
    seed, out, taken = 1985, [], set()

    def draw(n):
        nonlocal seed
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        return (seed >> 12) % n

    while len(out) < STARS:
        row, column, shape, flips = 2 + draw(14), draw(32), draw(len(STAR_SHAPES)), draw(4)
        line = STAR_SHAPES[shape][0]
        if (row, column) not in taken and not no_star(row, column) and 8 * row + (7 - line if flips & 2 else line) < HORIZON:
            taken.add((row, column))
            out.append((row, column, shape, flips))
    return out


# --- The sky ------------------------------------------------------------------

# When the pictures of the voices are taken away, the tune lasts 6432 pictures. The
# sky has four bands, each of a single color. Now and then, one of them changes, line
# after line: from the horizon up in the morning, from the top down in the evening. The
# sun stays low: in the middle of the tune, the horizon only starts to turn yellow.
SKY_LENGTH = 6432
BANDS = ((45, 0), (78, 46), (104, 79), (125, 105))              # from the top: the lowest line, then the highest one
UP, DOWN = 1, 0
SKY = (                                                         # when, the band, its new color, the way, pictures per line
    (360, 3, rgb(0, 0, 1), UP, 13), (667, 2, rgb(0, 0, 1), UP, 10), (948, 3, rgb(1, 0, 1), UP, 13),
    (1319, 1, rgb(0, 0, 1), UP, 8), (1587, 3, rgb(2, 0, 1), UP, 12), (1856, 2, rgb(1, 0, 1), UP, 10),
    (2150, 3, rgb(3, 1, 0), UP, 10), (2393, 0, rgb(0, 0, 1), UP, 6), (2700, 1, rgb(1, 0, 1), UP, 8),
    (2968, 2, rgb(2, 0, 1), UP, 9), (3224, 3, rgb(3, 2, 0), UP, 9),
    (3494, 3, rgb(3, 1, 0), DOWN, 9), (3733, 2, rgb(1, 0, 1), DOWN, 8), (3954, 1, rgb(0, 0, 1), DOWN, 7),
    (4227, 0, 0, DOWN, 5), (4505, 3, rgb(2, 0, 0), DOWN, 8), (4690, 2, rgb(0, 0, 1), DOWN, 8),
    (5005, 3, rgb(1, 0, 1), DOWN, 11), (5240, 1, 0, DOWN, 7), (5582, 3, rgb(0, 0, 1), DOWN, 12),
    (5853, 2, 0, DOWN, 9), (6130, 3, 0, DOWN, 12))
VOICES = (336, 4896)                             # when they speak


def sky_changes():
    """Seven bytes for each change: its first line, how many lines, the color, +1 or -1, the
    pictures from a line to the next one, then from the last line to the next change."""
    out = bytearray()
    for (time, band, color, way, pace), after in zip(SKY, SKY[1:] + ((SKY_LENGTH + SKY[0][0], 0, 0, 0, 0),)):
        low, high = BANDS[band]
        rest = after[0] - time - (low - high) * pace
        if rest < 1:
            sys.exit("art: two changes of the sky at the same time")
        out += struct.pack("<BBBbBH", low if way == UP else high, low - high + 1, color, -1 if way == UP else 1, pace, rest)
    return bytes(out) + b"\xFF"


def sky_top(when):
    """The color of the top of the sky, and of the border above it."""
    return ([0] + [color for time, band, color, _, _ in SKY if band == 0 and time < when])[-1]


def star_limits():
    """For each color of the sky, the darkest gray that still shows on it. The light of
    the day hides the stars, the farthest ones first."""
    out = []
    for color in range(64):
        light = .3 * (color & 3) + .59 * (color >> 2 & 3) + .11 * (color >> 4)
        out.append(0 if light < .1 else rgb(2, 2, 2) if light < .45 else rgb(3, 3, 3) if light < .8 else 64)
    return bytes(out)


# --- The moves ----------------------------------------------------------------

def hop(length, height):
    """The height of the ball at each picture, from the floor to the floor."""
    return bytes(round(height * 4 * n * (length - n) / length ** 2) for n in range(length))


def fall(length, height):
    return bytes(round(height * (1 - (n / length) ** 2)) for n in range(length))


HOPS = {"hop48": hop(48, 46), "hop24": hop(24, 21), "hop96": hop(96, 84), "hop12": hop(12, 7),
        "fall": fall(24, 84), "drop": fall(32, 170)}


def ball_moves():
    """Half of the move to the right and to the left, in 384 pictures."""
    return bytes(round(46 * math.sin(n * math.pi / 192)) for n in range(192))


BAR_STEP = 19                                   # from a bar to the next one, in 192nds of their circle


def bar_moves():
    """Where the push of a bar starts: two bytes for each line, from its end. The bars go from
    the line 17, under the message, to the line 111. 48 places further, how near the bar is."""
    return bytes(2 * (round(64 + 40 * math.sin(n * math.pi / 96)) + 8) for n in range(192 + 6 * BAR_STEP + 48))


# --- The tiles of the background ----------------------------------------------

def flip(tile, across, down):
    rows = [tuple(reversed(r)) for r in tile] if across else list(tile)
    return tuple(reversed(rows)) if down else tuple(rows)


class Tiles:
    """The different tiles, and the cells that show them, maybe flipped."""
    def __init__(self):
        self.tiles, self.where = [], {}

    def cell(self, tile):
        for down in (0, 1):
            for across in (0, 1):
                n = self.where.get(flip(tile, across, down))
                if n is not None:
                    return n | across << 9 | down << 10
        self.where[tile] = len(self.tiles)
        self.tiles.append(tile)
        return len(self.tiles) - 1


def cut(pixel, row, column):
    return tuple(tuple(pixel(x, y) for x in range(8 * column, 8 * column + 8)) for y in range(8 * row, 8 * row + 8))


def fewer(cells, count):
    """The memory of the video chip is full: the tiles of the floor that look the most alike
    become the same one. The pixels that this changes are near the horizon, where the
    squares are small and dark: elsewhere, they cost more. cells: {(row, column): tile}."""
    def shape(tile):
        return min((flip(tile, a, d), a, d) for a in (0, 1) for d in (0, 1))
    cost, into = {}, {}
    for (row, _), tile in cells.items():
        name = shape(tile)[0]
        cost[name] = cost.get(name, 0) + {16: 1, 17: 4}.get(row, 1000)
    while len(cost) > count:
        _, a, b, i, j = min((cost[a] * sum(p != q for x, y in zip(a, flip(b, i, j)) for p, q in zip(x, y)), a, b, i, j)
                            for a in cost for b in cost if a != b for i in (0, 1) for j in (0, 1))
        into[a] = b, i, j
        cost[b] += cost.pop(a)
    out = {}
    for cell, tile in cells.items():
        name, across, down = shape(tile)
        while name in into:
            name, i, j = into[name]
            across, down = across ^ i, down ^ j
        out[cell] = flip(name, across, down)
    return out


RING = 384                                      # the tiles of the message: 2 for each column of the screen
STAR_TILES = 496                                # behind the map, where the screen does not reach
HOLES = (506, 507, 511)                         # three tiles that the table of the sprites does not use
EMPTY = 48                                      # a corner of the ball


def background(shadow):
    """The files of the background: its tiles, the map of the screen, and the cells of the letters.
    The tiles of the shadow start at the number given, then the floor, then the letters. The
    floor ends behind the stars, then in the holes."""
    lines = []
    shadow_count = (SHADOW_COLUMNS[1] - SHADOW_COLUMNS[0]) * len(SHADOW_ROWS)
    letters, boxes = Tiles(), []
    for size, dot, columns, rows, left, top, names in LETTERS:
        for name in names:
            pixels = letter(name, dot, columns, rows, left, top)
            lines.append("%s_%s = %d" % (size, name, 2 * len(boxes)))
            boxes += [letters.cell(cut(lambda x, y: pixels[y][x], r, c)) for r in range(rows) for c in range(columns)]
    first = RING - len(letters.tiles)
    behind = STAR_TILES + len(STAR_SHAPES)
    places = list(range(shadow + shadow_count, first)) + list(range(behind, STAR_TILES + 8)) + list(HOLES)

    # In the zone of the shadow, the tiles go down, then to the right
    floor, cells = Tiles(), []
    still = {(row, column): cut(square, row, column) for row in range(16, 24) for column in range(32)
             if row not in SHADOW_ROWS or column not in range(*SHADOW_COLUMNS)}
    still = fewer(still, len(places))
    for row in range(16, 24):
        for column in range(32):
            if (row, column) in still:
                n = floor.cell(still[row, column])
                cells.append(places[n & 511] | n & 0x600)
            else:
                cells.append(shadow + 2 * (column - SHADOW_COLUMNS[0]) + row - SHADOW_ROWS[0])
    zone = [cut(square, row, column) for column in range(*SHADOW_COLUMNS) for row in SHADOW_ROWS]
    here = first - shadow - shadow_count
    # The sky has the second palette, and the floor the first one. The message passes in front of the ball
    top = [0x1800 | RING + 2 * column + row for row in range(2) for column in range(32)] + [0x0800 | EMPTY] * 448
    for row, column, shape, flips in stars():
        top[32 * row + column] = 0x0800 | STAR_TILES + shape | flips << 9
    lines += ["SHADOW_TILES = %d" % shadow, "FLOOR_BYTES = %d" % (8 * (shadow_count + here)),
              "LETTER_LINES = %d" % (8 * len(letters.tiles)), "RING = %d" % RING]

    def plane(tiles):
        return b"".join(planes(line)[:1] for tile in tiles for line in tile)
    return lines, {
        "floor": plane(zone + floor.tiles[:here]),
        "letters": b"".join(planes(line)[:2] for tile in letters.tiles for line in tile),
        "stars": bytes(0x80 >> column if y == line else 0 for line, column in STAR_SHAPES for y in range(8)) + plane(floor.tiles[here:]),
        "map": struct.pack("<768H", *top + cells), "cells": struct.pack("<%dH" % len(boxes), *(0x1800 | n + first for n in boxes))}


# --- The message --------------------------------------------------------------

GLYPHS = {
    "A": "..###.. .##.##. ##...## ##...## ####### ##...## ##...##", "B": "######. ##...## ##...## ######. ##...## ##...## ######.",
    "C": ".#####. ##...## ##..... ##..... ##..... ##...## .#####.", "D": "#####.. ##..##. ##...## ##...## ##...## ##..##. #####..",
    "E": "####### ##..... ##..... #####.. ##..... ##..... #######", "F": "####### ##..... ##..... #####.. ##..... ##..... ##.....",
    "G": ".#####. ##..... ##..... ##.#### ##...## ##...## .#####.", "H": "##...## ##...## ##...## ####### ##...## ##...## ##...##",
    "I": "## ## ## ## ## ## ##", "J": ".....## .....## .....## .....## ##...## ##...## .#####.",
    "K": "##...## ##..##. ##.##.. ####... ##.##.. ##..##. ##...##", "L": "##..... ##..... ##..... ##..... ##..... ##..... #######",
    "M": "##...## ###.### ####### ##.#.## ##...## ##...## ##...##", "N": "##...## ###..## ####.## ##.#### ##..### ##...## ##...##",
    "O": ".#####. ##...## ##...## ##...## ##...## ##...## .#####.", "P": "######. ##...## ##...## ######. ##..... ##..... ##.....",
    "Q": ".#####. ##...## ##...## ##...## ##.#.## ##..##. .###.##", "R": "######. ##...## ##...## ######. ##.##.. ##..##. ##...##",
    "S": ".#####. ##...## ##..... .#####. .....## ##...## .#####.", "T": "###### ..##.. ..##.. ..##.. ..##.. ..##.. ..##..",
    "U": "##...## ##...## ##...## ##...## ##...## ##...## .#####.", "V": "##...## ##...## ##...## ##...## .##.##. ..###.. ...#...",
    "W": "##...## ##...## ##...## ##.#.## ####### ###.### ##...##", "X": "##...## .##.##. ..###.. ..###.. ..###.. .##.##. ##...##",
    "Y": "##..## ##..## ##..## .####. ..##.. ..##.. ..##..", "Z": "####### ....##. ...##.. ..##... .##.... ##..... #######",
    "0": ".#####. ##..### ##.#### ##.#.## ####.## ###..## .#####.", "1": "..##.. .###.. ####.. ..##.. ..##.. ..##.. ######",
    "2": ".#####. ##...## .....## ..####. .##.... ##..... #######", "3": ".#####. ##...## .....## ..####. .....## ##...## .#####.",
    "4": "...###. ..####. .##.##. ##..##. ####### ....##. ....##.", "5": "####### ##..... ######. .....## .....## ##...## .#####.",
    "6": ".#####. ##..... ##..... ######. ##...## ##...## .#####.", "7": "####### .....## ....##. ...##.. ..##... ..##... ..##...",
    "8": ".#####. ##...## ##...## .#####. ##...## ##...## .#####.", "9": ".#####. ##...## ##...## .###### .....## .....## .#####.",
    ".": ".. .. .. .. .. ## ##", ",": ".. .. .. .. ## ## #.", ":": ".. ## ## .. ## ## ..", "'": "## ## #. .. .. .. ..",
    "!": "## ## ## ## ## .. ##", "-": "..... ..... ..... ##### ..... ..... .....", "?": ".#####. ##...## .....## ...###. ...##.. ....... ...##.."}
LIGHT = 3                                       # the upper edges of a letter shine


def twice(rows):
    """Twice as wide and as tall, and the stairs of the diagonals become smoother."""
    height, width = len(rows), len(rows[0])

    def at(x, y):
        return 0 <= x < width and 0 <= y < height and rows[y][x] == "#"
    out = [[0] * (2 * width) for _ in range(2 * height)]
    for y in range(height):
        for x in range(width):
            p, up, right, left, down = at(x, y), at(x, y - 1), at(x + 1, y), at(x - 1, y), at(x, y + 1)
            out[2 * y][2 * x] = up if left == up and left != down and up != right else p
            out[2 * y][2 * x + 1] = right if up == right and up != left and right != down else p
            out[2 * y + 1][2 * x] = left if down == left and down != right and left != up else p
            out[2 * y + 1][2 * x + 1] = down if right == down and right != up and down != left else p
    return out


def glyph(name):
    """One or two columns of 8 x 16 pixels: the letter, its light, and black around it."""
    dots = twice(GLYPHS[name].split())
    wide = 8 if len(dots[0]) <= 6 else 16
    left = (wide - len(dots[0])) // 2

    def ink(x, y):
        return 0 <= y - 1 < 14 and 0 <= x - left < len(dots[0]) and dots[y - 1][x - left]
    pixels = [[(LIGHT if not ink(x, y - 1) and y < 9 else STAR) if ink(x, y) else
               BLACK if any(ink(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)) else 0
               for x in range(wide)] for y in range(16)]
    return [b"".join(planes(line[x:x + 8])[:2] for line in pixels) for x in range(0, wide, 8)]


HOLD, SWAP, SWAP_END, INK, END = 0xE0, 0xF0, 0xF1, 0xF2, 0xFF
INKS = (                                        # for each line: the copper, then the red eye
    (0x3F, 0x2F, 0x2F, 0x1F, 0x1F, 0x0F, 0x0F, 0x0B, 0x0B, 0x07, 0x07, 0x06, 0x06, 0x06, 0x02, 0x02),
    (0x3F, 0x2B, 0x2B, 0x17, 0x17, 0x03, 0x03, 0x03, 0x03, 0x03, 0x03, 0x02, 0x02, 0x02, 0x01, 0x01))


def message(path):
    """The columns of the letters, then the two texts, one for each voice. A letter is the number
    of its first column, with bit 7 when it has a second one. [THIS|THAT] stops in the middle of
    the screen, waits for the ball to land, then turns into something else."""
    columns, codes = [bytes(32)], {" ": 0}

    def code(letters):
        out = []
        for name in letters:
            if name not in codes:
                shapes = glyph(name)
                codes[name] = len(columns) | (0x80 if len(shapes) > 1 else 0)
                columns.extend(shapes)
            out.append(codes[name])
        return out

    def width(word):
        return sum(1 + (c >> 7) for c in code(word))
    texts = []
    with open(path) as f:
        parts = f.read().rstrip("\n").split("\n\n")
    for part in parts:
        out = []
        for line in part.split("\n"):
            if not line.startswith("["):
                out += code(line + "  ")
                continue
            before, after = line.strip("[]").split("|")
            w, v = width(before), width(after)
            if before:
                left = (33 - w) // 2
                out += [0] * left + code(before) + [0] * (32 - left - w) + [INK, 16, HOLD + 3]
                start = min(left, (33 - v) // 2)
                out += [SWAP, start] + [0] * ((33 - v) // 2 - start) + code(after) + [0] * (left + w - (33 - v) // 2 - v) + [INK, 0, SWAP_END, HOLD + 3]
            else:
                left = (33 - v) // 2
                out += [0] * left + code(after) + [0] * (32 - left - v) + [HOLD + 4]
        texts.append(bytes(out + [END]))
    if len(columns) > 0x60:
        sys.exit("art: too many letters")
    return ["TEXT_2 = %d" % len(texts[0])], {"font": b"".join(columns), "text": b"".join(texts), "inks": bytes(c for ink in INKS for c in ink)}


def main(folder):
    if any(map(sky_top, VOICES)):
        sys.exit("art: the top of the sky must be black when a voice speaks")
    ball = ball_tiles()
    lines, files = background(len(ball) // 32)
    more, texts = message(os.path.join(os.path.dirname(os.path.abspath(__file__)), "message.txt"))
    files.update(HOPS, ball=ball, ballcolors=ball_colors(), rows=floor_lines(), zones=floor_colors(), **texts,
                 shadow=shadow_widths(), sky=sky_changes(), limits=star_limits(), moves=ball_moves(), bars=bar_moves())
    lines += more + ["DARK = %d" % FLOOR_COLORS[2][2], "SKY_START = %d" % SKY[0][0], "BAR_STEP = %d" % BAR_STEP]
    lines += ["STAR_SPEED_%d = %d" % pair for pair in enumerate(STAR_SPEEDS)]
    os.makedirs(folder, exist_ok=True)
    for name, content in files.items():
        with open(os.path.join(folder, name + ".bin"), "wb") as f:
            f.write(content)
    with open(os.path.join(folder, "art.inc"), "w") as f:
        f.write("\n".join(["; art.py wrote this file."] + lines) + "\n")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
