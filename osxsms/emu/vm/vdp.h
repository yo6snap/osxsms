/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2008-2015, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a.
 */

#ifndef __VDP_H__
#define __VDP_H__

#include "shared.h"

#define PALETTE_SIZE        (0x20)


/* The video chip, the 315-5124 of the first Master System. What each bit of its
 * registers does is told where the code uses it. The rest is in docs/VDP.md. */
typedef struct {
  uint8 vram[0x4000];         /* 16 KB: tiles, background, sprites */
  uint8 cram[PALETTE_SIZE];   /* 2 palettes of 16 colors: --BBGGRR */
  uint8 reg[0x10];            /* 0 to 10; the others do nothing */
  uint8 status;               /* INT, OVR and COL: see vdp_ctrl_r */
  uint8 latch;                /* the first byte of a command */
  uint8 pending;              /* 1 = the second byte comes next */
  uint8 buffer;               /* the byte that the next read gives */
  uint8 code;                 /* where a write goes: 3 = CRAM, else VRAM */
  uint16 addr;                /* 14 bits, the same for VRAM and CRAM */
  int ntab;                   /* address of the background, register 2 */
  int satb;                   /* address of the sprites, register 5 */
  int line;                   /* 0 to 261; the picture is 0 to 191 */
  int left;                   /* lines before the next line interrupt */
  uint8 limit;                /* 1 = 8 sprites per line, like the chip */
} t_vdp;

extern t_vdp vdp;

void vdp_init(void);
void vdp_reset(void);
void vdp_ctrl_w(int data);
int vdp_ctrl_r(void);
uint8 vdp_vcounter_r(void);
uint8 vdp_hcounter_r(void);
void vdp_data_w(int data);
int vdp_data_r(void);
void vdp_run(void);

#endif
