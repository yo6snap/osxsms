/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

#include "shared.h"

/* The V counter of the American console, in vdp.c */
extern uint8 vcnt[0x200];

/* The American console (NTSC): 3,579,545 Hz, 228 cycles of the Z80 per line
 * and 262 lines, so 59.92 frames per second. */
static const region_values_t us = {
  "us", 3579545, 228, 262, 3579545.0 / (228 * 262), TYPE_OVERSEAS, vcnt
};

const region_values_t *region = NULL;

/* ************************************************************************* */
const region_values_t *region_values( region_t which, const char **reason ) {
  switch ( which ) {
    case REGION_US:
      return &us;
    case REGION_EUROPE:
      break;
  }
  *reason = "the European console is not emulated yet";
  return NULL;
}
