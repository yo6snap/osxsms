/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2008-2015, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a.
 */

#ifndef __SMS_H__
#define __SMS_H__

/* Where the console was sold: outside Japan, or in Japan */
#define TYPE_OVERSEAS   (0)
#define TYPE_DOMESTIC   (1)

/* The console, without its Z80, its video chip and its sound */
typedef struct
{
    uint8 dummy[0x2000];    /* where the writes to the cartridge are lost */
    uint8 ram[0x2000];      /* 8 KB at 0xC000, and again at 0xE000 */
    uint8 sram[0x8000];     /* 32 KB of RAM in the cartridge */
    uint8 fcr[4];           /* its mapper: 0xFFFC to 0xFFFF, see sms_mapper_w */
    uint8 paused;           /* 1 = the PAUSE button is down */
    uint8 save;             /* 1 = the game has used the RAM of the cartridge */
    uint8 country;          /* TYPE_OVERSEAS or TYPE_DOMESTIC */
    uint8 port_3F;          /* bits 7-6: the TH pins of ports B and A */
    uint8 port_F2;          /* bit 0: what the game wrote there */
    uint8 use_fm;           /* 1 = with the FM sound of the Japanese console */
    uint8 irq;              /* 1 = the video chip holds the INT pin */
}t_sms;

extern t_sms sms;

void sms_frame(void);
void sms_init(void);
void sms_reset(void);
int  sms_irq_callback(int param);
void sms_mapper_w(int address, int data);
void cpu_reset(void);

#endif
