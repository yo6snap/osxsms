/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 *
 * Command line around region.c for test_region.py: the values of each region
 * of the console, or the reason why it is not emulated, a line for each.
 */

#include <stdio.h>

#include "shared.h"

/* The V counter of vdp.c, which this test does not read */
uint8 vcnt[0x200];

int main( void ) {
  const region_t regions[] = { REGION_US, REGION_EUROPE };
  for ( int i = 0; i < 2; i++ ) {
    const char *reason;
    const region_values_t *v = region_values( regions[i], &reason );
    if ( v == NULL ) {
      printf( "%s\n", reason );
      continue;
    }
    printf( "%s: %d Hz, %d cycles a line, %d lines, %.4f frames a second, %s, %s\n",
            v->name, v->master_clock, v->cycles_per_line, v->lines_per_frame,
            v->frames_per_second, v->country == TYPE_OVERSEAS ? "overseas" : "domestic",
            v->vcounter == vcnt ? "the V counter of vdp.c" : "another V counter" );
  }
  return region != NULL;  /* nothing chooses a region before system_init() */
}
