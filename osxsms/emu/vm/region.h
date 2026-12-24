/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

#ifndef __REGION_H__
#define __REGION_H__

/* The region of the console, Region in docs/adr/0007-region.md. The American
 * and the European consoles differ in speed, so everything in the core and in
 * the emulator that depends on the region goes through this type. Only the
 * American console is emulated: the European one is in the backlog. */
typedef enum {
  REGION_US,
  REGION_EUROPE
} region_t;

/* What the region of a console sets */
typedef struct {
  const char *name;                 /* "us": "US" in a catalog of the shelf */
  int master_clock;                 /* in Hz: the clock of the Z80 and the sound */
  int cycles_per_line;              /* of the Z80 */
  int lines_per_frame;
  double frames_per_second;
  int country;                      /* TYPE_OVERSEAS: sold outside Japan */
  const unsigned char *vcounter;    /* what the V counter returns on each line */
} region_values_t;

/* The values of the region of the console, set by system_init() */
extern const region_values_t *region;

/* The values of a region, or NULL and the reason why it is not emulated */
extern const region_values_t *region_values( region_t which, const char **reason );

#endif
