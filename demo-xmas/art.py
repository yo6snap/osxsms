#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Draws everything that Copper Xmas shows, from formulas: the ball and its hat, the
floor and its snow, the stars that become flakes, the letters, and the curves of the
moves. It also writes when each thing happens, and turns message.txt into what the
letters of the top of the screen read.

  python3 art.py <folder>

copper-xmas.asm includes the files that it writes in this folder.
"""

import math
import os
import struct
import sys


def rgb(r, g, b):
    """A color of the video chip: two bits for each component."""
    return r | g << 2 | b << 4


# The sprites, the stars and the letters share a palette. Its first four colors:
SKY, INK, SNOW, FROST = 0, 1, 2, 3              # INK changes on each line, SNOW and FROST never do


# --- The ball and its hat -----------------------------------------------------

# A line shows 8 sprites, so 64 pixels at most. A pixel of an NTSC television is
# 8/7 as wide as tall: the ball is 74 lines tall to look round there.
TILT = .29
RED = (rgb(3, 0, 0), rgb(2, 0, 0), rgb(1, 0, 0))        # in the light, then in the shade
WHITE = (rgb(3, 3, 3), rgb(2, 2, 3), rgb(1, 1, 2))
BALL_FIRST = 4                                  # its 12 colors, from this one on

# The hat takes the place of the upper row of sprites of the ball. The other rows, and
# their columns:
BALL_ROWS = ((1, 0, 8), (3, 0, 8), (2, 0, 8), (4, 1, 7))


def light(across, down, ahead, x, y):
    """How much light a point of a round thing gets, with the grain that mixes two colors."""
    return -.5 * across - .62 * down + .6 * ahead + (.07 if (x + y) & 1 else -.07)


def shade(level):
    return 0 if level > .42 else 1 if level > .06 else 2


def frosted(level):
    """The white parts of the hat only have two colors."""
    return SNOW if level > .3 else FROST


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
    return BALL_FIRST + 4 * shade(light(u, v, z, x, y)) + place


def ball_colors():
    """The 12 colors, for each of the 4 turns of 15 degrees."""
    return bytes((WHITE if (place + turn) % 4 >= 2 else RED)[shade]
                 for turn in range(4) for shade in range(3) for place in range(4))


def fur_middle(x):
    return 13 + 2.5 * (1 - ((x - 31) / 26) ** 2) - .07 * (x - 31)


def fur(x, y):
    """The white edge of the hat goes around the ball, a little lower on the left. Its lower
    lines are in the tiles of the ball."""
    if not 5 <= x < 58:
        return None
    thick = 4.6 * math.sqrt(1 - (abs(x - 31) / 26.6) ** 6) + (.5 if x % 6 < 3 else 0)
    v = (y - fur_middle(x)) / thick
    return frosted(.38 - .6 * v - .012 * (x - 31) + (.07 if (x + y) & 1 else -.07)) if abs(v) <= 1 else None


def cone(x, y):
    """The red cone: disks on a curve, smaller and smaller up to the pompom. The color is a
    place of the ball that is red for the first two turns of its colors."""
    best, at = 1, None
    for i in range(61):
        u = i / 60
        w = 1 - u
        size = 21 * w ** 1.3 + 3.4 * u
        dx = (x - (w * w * 31 + 46 * w * u + u * u * 53)) / size
        dy = (y - (w * w * 16 - 30 * w * u - 6 * u * u)) / size
        if dx * dx + dy * dy < best:
            best, at = dx * dx + dy * dy, (dx, dy)
    if at is None or y >= fur_middle(x):
        return None
    return BALL_FIRST + 4 * shade(light(at[0], at[1], math.sqrt(1 - best), x, y))


def pompom(x, y):
    """From its middle."""
    size = 6.2 + math.fmod(x * 7 + y * 13, 3) * .35
    q = (x * x + y * y) / size ** 2
    return frosted(light(x / size, y / size, math.sqrt(1 - q), x, y)) if q <= 1 else 0


def planes(pixels):
    """The four bytes of a line of a tile."""
    return bytes(sum((p >> plane & 1) << 7 - i for i, p in enumerate(pixels)) for plane in range(4))


def sprite(pixel, left, top):
    """The two tiles of a sprite of 8 x 16."""
    return b"".join(planes([pixel(left + x, top + y) for x in range(8)]) for y in range(16))


def ball_tiles():
    def pixel(turn):
        return lambda x, y: ball_pixel(x, y, turn) if fur(x, y) is None else fur(x, y)
    return b"".join(sprite(pixel(turn), 8 * column, 16 * row)
                    for turn in range(3) for row, first, last in BALL_ROWS for column in range(first, last))


def hat_tiles():
    """12 sprites, on two rows: they exist twice, since the colors turn under them. Then what
    never changes: the two ends of the edge, and the pompom."""
    def pixel(x, y):
        return fur(x, y) or cone(x, y) or 0
    out = b"".join(sprite(pixel, 8 * column, top) for top in (0, -16) for column in range(1, 7))
    return out + sprite(pixel, 0, 0) + sprite(pixel, 56, 0) + b"".join(sprite(pompom, left, -8) for left in (-7, 1))


def sprite_lists():
    """The tile of each of the 46 sprites: 3 drawings of the ball with the first hat, then with
    the second one. A line shows 8 sprites, the first ones of this list: the row 1 of the ball
    hides the row 2 when it goes down, and the pompom hides the two ends of the edge, where they
    are empty. copper-xmas.asm writes their places in the same order."""
    out = []
    for hat in (180, 204):
        for ball in (0, 60, 120):
            out += [232, 234]
            for c in range(6):                  # the columns 1 to 6: the rows 1, 3 and 4, then the hat
                out += [ball + 2 + 2 * c, ball + 18 + 2 * c, ball + 48 + 2 * c, hat + 2 * c, hat + 12 + 2 * c]
            for c in (0, 7):
                out += [ball + 2 * c, ball + 16 + 2 * c]
            out += [ball + 32 + 2 * c for c in range(8)] + [228, 230]
    return bytes(out)


# --- The floor ----------------------------------------------------------------

HORIZON = 126
FLOOR = 128                                     # its first line of tiles; the two lines above are black
FLOORS = (                                      # from the violet to the snow: for each zone, from the horizon,
    ((0x00, 0x00, 0x10, 0x11), (0x00, 0x00, 0x11, 0x22), (0x00, 0x11, 0x21, 0x37)),     # the dark squares and
    ((0x00, 0x00, 0x10, 0x21), (0x00, 0x10, 0x21, 0x36), (0x10, 0x11, 0x21, 0x3B)),     # the light ones, in the
    ((0x00, 0x10, 0x21, 0x25), (0x10, 0x11, 0x25, 0x3B), (0x10, 0x21, 0x36, 0x3F)),     # shadow, then outside
    ((0x10, 0x10, 0x25, 0x3A), (0x10, 0x24, 0x3A, 0x3F), (0x24, 0x25, 0x3A, 0x3F)))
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


def floor_colors(floor):
    """The four colors of a line, for each zone: for an even square, then an odd one."""
    return bytes(c for a, b, c, d in floor for c in (a, b, c, d, b, a, d, c))


def floor_steps(floors):
    """The snow takes the zones one after the other from the horizon, the light squares first.
    Each step: a place in the table of the colors, then the color in the shadow, and outside."""
    out = []
    for before, after in zip(floors, floors[1:]):
        for zone in range(3):
            for light in (1, 0):
                if before[zone][light::2] != after[zone][light::2]:
                    out.append((8 * zone + light, after[zone][light], after[zone][2 + light]))
    return out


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


# --- The stars and the snow ---------------------------------------------------

# A column of the sky shows one of three strips of 8 tiles, again and again. The dots of a
# strip are stars, until it starts to go down: then they are flakes. A bigger flake is nearer.
STRIP_TILES = 360                               # their bytes fill three pages of the video memory
STRIPS = (((2, 9), (5, 37), (0, 54)), ((1, 3), (5, 24), (3, 47)), ((4, 12), (1, 42)))   # column and line
FLAKES = (((0, 0, 1),), ((0, 0, 2), (0, 1, 2)), ((-1, 0, 3), (0, -1, 1), (0, 1, 1)))    # column, line, width
STAR_PLANES = (2, 0, 1, 0, 2, 1, 0, 1)          # for each line of a tile: 0 is the farthest one
STARS = 128
NO_STAR = (0, 11, 20, 31)                       # empty columns. COPPER has nothing beside it


def sky_columns():
    """For each column: its strip, the tile that its first row shows, and whether it is flipped."""
    seed = 1994

    def draw(n):
        nonlocal seed
        seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
        return (seed >> 12) % n

    while True:
        out = [None if c in NO_STAR else (c % 3, draw(8), draw(2)) for c in range(32)]
        shown = sum(line >> 3 == (row + first) % 8 and 8 * row + (line & 7) < HORIZON - 16
                    for c in out if c for strip, first, _ in [c] for _, line in STRIPS[strip] for row in range(14))
        near = any(a and b and a[1] == b[1] for a, b in zip(out, out[3:]))
        if shown == STARS and not near:
            return out


# --- When it happens ----------------------------------------------------------

# When the pictures of the voices are taken away, the tune lasts 6432 pictures.
LENGTH = 6432
START = -32                                     # the ball falls before the music
VOICES = (336, 4896)                            # when they speak
WINTER, THAW = 1488, 5840                       # it snows in between: the snow starts on the 16th bar

# The sky has four bands, each of a single color. Now and then, one of them changes, line
# after line: from the horizon up when it gets lighter, from the top down when it gets darker.
BANDS = ((45, 0), (78, 46), (104, 79), (125, 105))              # from the top: the lowest line, then the highest one
UP, DOWN = 1, 0
SKIES = (                                                       # when, the band, its new color, the way, pictures per line
    (360, 3, rgb(0, 0, 1), UP, 13), (667, 2, rgb(0, 0, 1), UP, 10), (1100, 3, rgb(0, 0, 2), UP, 12),
    (1500, 1, rgb(0, 0, 1), UP, 8), (2000, 2, rgb(0, 0, 2), UP, 9), (2500, 3, rgb(1, 1, 2), UP, 10),
    (4300, 3, rgb(0, 0, 2), DOWN, 8), (4905, 3, rgb(0, 0, 1), DOWN, 8), (5240, 1, 0, DOWN, 7),
    (5582, 2, rgb(0, 0, 1), DOWN, 9), (5853, 2, 0, DOWN, 9), (6130, 3, 0, DOWN, 12))

# The stars go to the left on three planes, 1, 2 and 3 times as fast as the farthest one.
# They stand on the first pixel when a voice speaks, and when the snow starts.
STAR_SPEED = 0x8000                             # half a pixel per picture, in 65536ths
STAR_BRAKE, STAR_PUSH = 128, 64                 # from a picture to the next one
STAR_AWAY = 6000                                # when they leave again
STAR_REST = 0x4800                              # where they stand, in 65536ths of a pixel

# A strip starts to go down, gets faster for 256 pictures, and slows down in the same way: it
# then stands where it was. In 1024ths of a pixel, for the small flakes first.
FALL_PUSH = (2, 3, 4)
FALL_START = (WINTER + 512, WINTER + 256, WINTER)
FALL_RAMP = 256

DEPTHS = ((WINTER, 1), (2300, 2), (3100, 3), (6000, 1), (6250, 0))                      # the snow on the letters
FREEZE = (1750, 88)                             # the first step of the snow on the floor, and the pictures between two steps
MELT = (5880, 21)
WINDS = ((WINTER + 48, 1), (VOICES[1] - 300, 0), (VOICES[1] + 4, 1), (THAW - 300, 0))   # it rises, or it falls


def star_course():
    """Where the farthest stars are, and their speed, when each picture starts."""
    where, speed, out = STAR_REST, 0, {}
    for t in range(STAR_AWAY, STAR_AWAY + LENGTH):
        m = t % LENGTH
        out[m] = where, speed
        if STAR_AWAY <= t < STAR_AWAY + STAR_SPEED // STAR_PUSH:
            speed += STAR_PUSH
        elif WINTER - STAR_SPEED // STAR_BRAKE <= m < WINTER:
            speed -= STAR_BRAKE
        where = (where - speed) & 0xFFFFFF
    if (where, speed) != (STAR_REST, 0) or any(3 * out[m][0] >> 16 for m in VOICES[:1] + (WINTER,)):
        sys.exit("art: the stars do not come back to their place")
    return out


def fall_course(strip):
    """How far a strip has gone down when each picture starts, in 1024ths of a pixel, and its speed."""
    at, speed, out = 0, 0, {}
    push = FALL_PUSH[strip]
    for m in range(FALL_START[strip], THAW + 1):
        out[m] = at & 0xFFFF, speed
        speed += push if m < FALL_START[strip] + FALL_RAMP else -push if THAW - FALL_RAMP <= m < THAW else 0
        at += speed
    if out[THAW] != (0, 0):
        sys.exit("art: a strip of snow does not come back to its place")
    return out


def timeline():
    """What to call, and when: [(picture, routine, bytes)]. copper-xmas.asm has the routines."""
    out = [(STAR_AWAY, "star_push", struct.pack("<h", STAR_PUSH)),
           ((STAR_AWAY + STAR_SPEED // STAR_PUSH) % LENGTH, "star_push", bytes(2)),
           (WINTER - STAR_SPEED // STAR_BRAKE, "star_push", struct.pack("<h", -STAR_BRAKE)),
           (WINTER, "star_push", bytes(2)),
           (WINTER, "wind_on", b""), (THAW, "wind_off", b"")]
    for strip, (start, push) in enumerate(zip(FALL_START, FALL_PUSH)):
        out += [(start, "flakes_%d" % strip, b""), (start, "fall_push_%d" % strip, bytes([push])),
                (start + FALL_RAMP, "fall_push_%d" % strip, bytes(1)),
                (THAW - FALL_RAMP, "fall_push_%d" % strip, bytes([256 - push])),
                (THAW, "fall_push_%d" % strip, bytes(1)), (THAW + 1 + strip, "stars_%d" % strip, b"")]
    out += [(m, "letters_snow", bytes([depth])) for m, depth in DEPTHS]
    out += [(m, "wind_way_to", bytes([way])) for m, way in WINDS]
    for (first, pace), floors in ((FREEZE, FLOORS), (MELT, FLOORS[::-1])):
        out += [(first + pace * n, "floor_step", bytes(step)) for n, step in enumerate(floor_steps(floors))]
    for first in (WINTER - 16, THAW + 4):       # the nearest flakes pass in front of the ball, the stars behind it
        out += [(first + row, "row_front", bytes([row])) for row in range(14)]
    return sorted(out, key=lambda event: event[0])


def timeline_source():
    """The pictures before the first event. Then for each one: the address of its routine, its bytes,
    and the pictures before the next one."""
    lines, last = ["; art.py wrote this file."], 0
    for when, routine, params in timeline() + [(LENGTH, "timeline_again", b"")]:
        while when - last > 255:
            lines += ["        .db     255", "        .dw     timeline_wait"]
            last += 255
        lines += ["        .db     %-23d ; %d" % (when - last, when), "        .dw     " + routine]
        if params:
            lines.append("        .db     " + ",".join("0x%02X" % b for b in params))
        last = when
    return "\n".join(lines) + "\n"


def sky_changes():
    """Seven bytes for each change: its first line, how many lines, the color, +1 or -1, the
    pictures from a line to the next one, then from the last line to the next change."""
    out = bytearray()
    for (time, band, color, way, pace), after in zip(SKIES, SKIES[1:] + ((LENGTH + SKIES[0][0], 0, 0, 0, 0),)):
        low, high = BANDS[band]
        rest = after[0] - time - (low - high) * pace
        if rest < 1:
            sys.exit("art: two changes of the sky at the same time")
        out += struct.pack("<BBBbBH", low if way == UP else high, low - high + 1, color, -1 if way == UP else 1, pace, rest)
    return bytes(out) + b"\xFF"


def star_limits():
    """For each color of the sky, the darkest gray that still shows on it: the farthest stars
    fade first."""
    out = []
    for color in range(64):
        level = .3 * (color & 3) + .59 * (color >> 2 & 3) + .11 * (color >> 4)
        out.append(0 if level < .1 else rgb(2, 2, 2) if level < .45 else rgb(3, 3, 3) if level < .8 else 64)
    return bytes(out)


# --- The moves ----------------------------------------------------------------

def hop(length, height):
    """The height of the ball at each picture, from the floor to the floor."""
    return bytes(round(height * 4 * n * (length - n) / length ** 2) for n in range(length))


def fall(length, height):
    return bytes(round(height * (1 - (n / length) ** 2)) for n in range(length))


HOPS = {"hop48": hop(48, 46), "hop24": hop(24, 21), "hop96": hop(96, 64), "hop12": hop(12, 7),
        "fall": fall(24, 64), "drop": fall(32, 170)}


def ball_moves():
    """Half of the move to the right and to the left, in 384 pictures."""
    return bytes(round(46 * math.sin(n * math.pi / 192)) for n in range(192))


BAR_STEP = 19                                   # from a bar to the next one, in 192nds of their circle
BAR_CODE = 26                                   # the bytes of the code of a bar


def bar_moves():
    """Where the push of a bar starts: two bytes for each line, from its end. The bars go from
    the line 17, under the message, to the line 111."""
    return bytes(2 * (round(64 + 40 * math.sin(n * math.pi / 96)) + 8) for n in range(192 + 6 * BAR_STEP))


def bar_orders():
    """The bars from the farthest one, for each picture: the place of a list, then these lists.
    A list has the places of the codes of the bars, then the one of the end."""
    lists, numbers = [], []
    for n in range(192):
        order = sorted(range(7), key=lambda i: (round(math.cos((n + BAR_STEP * i) * math.pi / 96), 9), i))
        if order not in lists:
            lists.append(order)
        numbers.append(8 * lists.index(order))
    return bytes(numbers), bytes(BAR_CODE * i for order in lists for i in order + [7])


WIND = 3.5                                      # how far it pushes a flake, in pixels


def wind_steps():
    """The wind is a wave of 128 lines. It rises in small steps: each one gives one pixel more to
    a line of the first quarter of the wave, and to the same line of the other quarters."""
    size = [math.sin((i + .5) * math.pi / 64) for i in range(32)]
    steps = sorted(((k + .5) / size[i], i) for i in range(32) for k in range(round(WIND * size[i])))
    return bytes(i for _, i in steps)


# --- The tiles of the background ----------------------------------------------

FONT = {
    "C": (14, 17, 16, 16, 16, 17, 14), "O": (14, 17, 17, 17, 17, 17, 14), "P": (30, 17, 17, 30, 16, 16, 16),
    "E": (31, 16, 16, 30, 16, 16, 31), "R": (30, 17, 17, 30, 20, 18, 17), "I": (14, 4, 4, 4, 4, 4, 14),
    "T": (31, 4, 4, 4, 4, 4, 4), "'": (4, 4, 8, 0, 0, 0, 0), "S": (15, 16, 16, 14, 1, 1, 30),
    "H": (17, 17, 17, 31, 17, 17, 17), "M": (17, 27, 21, 21, 17, 17, 17), "A": (14, 17, 17, 31, 17, 17, 17),
    "D": (30, 17, 17, 17, 17, 17, 30), "Y": (17, 17, 10, 4, 4, 4, 4)}

# The size of a dot of a letter, the tiles of its box, its place in it, the black around it, the
# lines of snow above it, how far the snow comes down on each pixel, and the letters to draw
LETTERS = (("BIG", 6, 5, 7, 5, 7, 3, 3, (1, 2, 3, 4, 4, 3, 2, 1), "COPER"),
           ("SMALL", 4, 3, 4, 2, 2, 2, 2, (1, 2, 2, 1, 1, 2, 2, 1), "IT'SCHRMADY"))
EDGE = 12                                       # the darkest red of the ball: it turns black while a voice speaks


def snow_on(ink, width, height, up, down):
    """The snow on something: on each column of pixels, the lines above the first one that ink
    gives, then the first ones of what is there. It is thinner at the ends."""
    tops = [next((y for y in range(height) if ink(x, y)), height) for x in range(width)]
    out = {}
    for x, top in enumerate(tops):
        if top < height:
            ends = any(abs((tops[n] if 0 <= n < width else height) - top) > 2 for n in (x - 1, x + 1))
            for y in range(max(0, top - up + ends), top + down[x % 8]):
                if y < top or ink(x, y):
                    out[x, y] = FROST if ink(x, y) else SNOW
    return out


def letter(name, dot, columns, rows, left, top, edge, up, down):
    def ink(x, y):
        i, j = (x - left) // dot, (y - top) // dot
        return 0 <= i < 5 and 0 <= j < 7 and FONT[name][j] >> 4 - i & 1
    pixels = {(x, y): EDGE for y in range(8 * rows) for x in range(8 * columns)
              if any(ink(x + i, y + j) for i in range(-edge, edge + 1) for j in range(-edge, edge + 1))}
    pixels.update({(x, y): INK for y in range(8 * rows) for x in range(8 * columns) if ink(x, y)})
    pixels.update(snow_on(ink, 8 * columns, 8 * rows, up, down))
    return lambda x, y: pixels.get((x, y), 0)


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
BEHIND = 496                                    # 8 tiles behind the map, where the screen does not reach
HOLES = (506, 507, 511)                         # three tiles that the table of the sprites does not use
IN_FRONT, SECOND = 0x1000, 0x0800               # bits of a cell: before the sprites, with their palette


def background(sprites):
    """The files of the background. After the tiles of the sprites: the start of the floor, the
    shadow from a multiple of 8 on, the floor, the big words, the strips of the sky, the message, the
    map. The floor ends behind the map, then in the holes. The two sets of words take turns."""
    first = len(sprites) // 32
    empty = next(n for n in range(first) if not any(sprites[32 * n:32 * n + 32]))
    shadow = first + 7 & ~7
    shadow_count = (SHADOW_COLUMNS[1] - SHADOW_COLUMNS[0]) * len(SHADOW_ROWS)
    lines, sets = [], []
    boxes = []
    for size, dot, columns, rows, left, top, edge, up, down, names in LETTERS:
        letters = Tiles()
        for name in names:
            pixel = letter(name, dot, columns, rows, left, top, edge, up, down)
            lines.append("%s_%s = %d" % (size, {"'": "QUOTE"}.get(name, name), 2 * len(boxes)))
            for r in range(rows):
                for c in range(columns):
                    tile = cut(pixel, r, c)
                    boxes.append(empty if not any(map(any, tile)) else (len(sets), letters.cell(tile)))
        sets.append(letters.tiles)
    count = max(map(len, sets))
    words = STRIP_TILES - count
    boxes = [n if isinstance(n, int) else n[1] + words for n in boxes]
    places = list(range(first, shadow)) + list(range(shadow + shadow_count, words)) + list(range(BEHIND, BEHIND + 8)) + list(HOLES)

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
    before, here = shadow - first, words - shadow - shadow_count + shadow - first
    columns = []
    for c in sky_columns():                     # the cell of the row 2; the next row shows the next tile
        columns.append(SECOND | empty if c is None else SECOND | STRIP_TILES + 8 * c[0] + c[1] | c[2] << 9)
    lines += ["SHADOW_TILES = %d" % shadow, "FLOOR_BYTES = %d" % (8 * (shadow_count + here)), "WORD_TILES = %d" % words,
              "WORDS_1 = %d" % len(sets[0]), "WORDS_2 = %d" % len(sets[1]), "STRIP_TILES = %d" % STRIP_TILES, "RING = %d" % RING]

    def plane(tiles):
        return b"".join(planes(line)[:1] for tile in tiles for line in tile)

    def three(tiles):                           # the ink, the snow, and the black around them
        return b"".join(planes([p if p < EDGE else 0 for p in line])[:2] + planes(line)[2:3] for tile in tiles for line in tile)
    return lines, {
        "floor": plane(floor.tiles[:before] + zone + floor.tiles[before:here]), "behind": plane(floor.tiles[here:]),
        "words1": three(sets[0]), "words2": three(sets[1]), "columns": struct.pack("<32H", *columns),
        "map": struct.pack("<256H", *cells), "cells": struct.pack("<%dH" % len(boxes), *(IN_FRONT | SECOND | n for n in boxes))}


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
GLYPH_SNOW = ((0, (1,) * 8), (1, (1, 1, 2, 3, 2, 1, 1, 2)), (2, (1, 1, 2, 3, 2, 1, 1, 2)))      # up and down, for each depth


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
    """One or two columns of 8 x 16 pixels: the 13 lines of the letter, from the line 2 on, then the
    lines of its snow for each depth, [(first line, bytes)]. There is black around it: the night."""
    dots = twice(GLYPHS[name].split())
    del dots[9]                                 # room for the snow above
    wide = 8 if len(dots[0]) <= 6 else 16
    left = (wide - len(dots[0])) // 2

    def ink(x, y):
        return 0 <= y - 2 < 13 and 0 <= x - left < len(dots[0]) and dots[y - 2][x - left]

    def lines(shown, x):
        return bytes(sum(bool(shown(x + i, y)) << 7 - i for i in range(8)) for y in range(16))
    out = []
    for x in range(0, wide, 8):
        depths = []
        for up, down in GLYPH_SNOW:
            snow = snow_on(ink, wide, 16, up, down)
            depths.append(runs(lines(lambda x, y: (x, y) in snow, x)))
        out.append((lines(ink, x)[2:15], depths))
    return out


def runs(lines):
    """The lines that are not empty: [(first line, bytes)]. A single empty line stays in its run."""
    out, y = [], 0
    while y < len(lines):
        if lines[y]:
            end = y + 1
            while any(lines[end:end + 2]):
                end += 1
            out.append((y, lines[y:end].rstrip(b"\0")))
            y = end
        y += 1
    return out


def snow_files(columns):
    """For each column and each depth, where its runs are. A run: how many lines, the first one, the
    bytes. 0: the end. The same runs are written once."""
    data, places, table = bytearray(), {}, []
    for _, depths in columns:
        for depth in depths:
            code = b"".join(bytes([len(b), y]) + b for y, b in depth) + b"\0"
            if code not in places:
                at = data.find(code)
                places[code] = len(data) if at < 0 else at
                if at < 0:
                    data += code
            table.append(places[code])
    return struct.pack("<%dH" % len(table), *table), bytes(data)


HOLD, SWAP, SWAP_END, INKS_ARE, END = 0xE0, 0xF0, 0xF1, 0xF2, 0xFF
INKS = (                                        # for each line: the copper, then the red eye
    (0x1F, 0x1F, 0x1F, 0x0F, 0x0F, 0x0B, 0x0B, 0x0B, 0x07, 0x07, 0x07, 0x06, 0x06, 0x02, 0x02, 0x02),
    (0x17, 0x17, 0x17, 0x17, 0x03, 0x03, 0x03, 0x03, 0x03, 0x03, 0x03, 0x02, 0x02, 0x01, 0x01, 0x01))


def message(path):
    """The columns of the letters, then the two texts, one for each voice. A letter is the number
    of its first column, with bit 7 when it has a second one. [THIS|THAT] stops in the middle of
    the screen, waits for the ball to land, then turns into something else."""
    columns, codes = [(bytes(13), [[], [], []])], {" ": 0}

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
            left = (33 - w) // 2
            out += [0] * left + code(before) + [0] * (32 - left - w) + [INKS_ARE, 16, HOLD + 3]
            start = min(left, (33 - v) // 2)
            out += [SWAP, start] + [0] * ((33 - v) // 2 - start) + code(after) + [0] * (left + w - (33 - v) // 2 - v)
            out += [INKS_ARE, 0, SWAP_END, HOLD + 3]
        texts.append(bytes(out + [END]))
    if len(columns) > 0x60:
        sys.exit("art: too many letters")
    table, snow = snow_files(columns)
    return ["TEXT_2 = %d" % len(texts[0])], {
        "font": b"".join(ink for ink, _ in columns), "snowat": table, "snow": snow, "text": b"".join(texts),
        "inks": bytes(c for ink in INKS for c in ink)}


def main(folder):
    ball, hat = ball_tiles(), hat_tiles()
    twin = hat[:24 * 32]                        # the second set of the hat: its reds are two places further
    lines, files = background(ball + hat[:24 * 32] + twin + hat[24 * 32:])
    more, texts = message(os.path.join(os.path.dirname(os.path.abspath(__file__)), "message.txt"))
    numbers, orders = bar_orders()
    files.update(HOPS, ball=ball, hat=hat, ballcolors=ball_colors(), rows=floor_lines(), **texts,
                 zones=floor_colors(FLOORS[0]) + bytes(8) + floor_colors(FLOORS[-1]), shadow=shadow_widths(),
                 sky=sky_changes(), limits=star_limits(), moves=ball_moves(), bars=bar_moves(),
                 barorder=numbers, barlists=orders, wind=wind_steps(), sprites=sprite_lists())
    where, speed = star_course()[START % LENGTH]
    lines += more + ["BALL_TILES = %d" % (len(ball) // 32), "SKY_START = %d" % SKIES[0][0], "BAR_STEP = %d" % BAR_STEP,
                     "WIND_STEPS = %d" % len(files["wind"]), "EVENT_FIRST = %d" % timeline()[0][0], "FROST = 0x%02X" % WHITE[1],
                     "STAR_WHERE = 0x%06X" % where, "STAR_SPEED = 0x%04X" % speed, "STAR_PUSH = %d" % STAR_PUSH]
    for number, strip in enumerate(STRIPS):
        lines += ["STRIP_%d_%s%d = %d" % (number, "XY"[k], n, dot[k]) for n, dot in enumerate(strip) for k in (0, 1)]
    os.makedirs(folder, exist_ok=True)
    for name, content in files.items():
        with open(os.path.join(folder, name + ".bin"), "wb") as f:
            f.write(content)
    with open(os.path.join(folder, "timeline.inc"), "w") as f:
        f.write(timeline_source())
    with open(os.path.join(folder, "art.inc"), "w") as f:
        f.write("\n".join(["; art.py wrote this file."] + lines) + "\n")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
