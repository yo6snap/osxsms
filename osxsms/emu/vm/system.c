/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2003 Gregory Montoir
 * SPDX-FileCopyrightText: 2008-2015, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a, through SMS+SDL 0.9.4a-r7.1. The notice of SMS Plus:
 */

/*
    Copyright (C) 1998, 1999, 2000  Charles Mac Donald

    This program is free software; you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation; either version 2 of the License, or
    (at your option) any later version.

    This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with this program; if not, write to the Free Software
    Foundation, Inc., 59 Temple Place, Suite 330, Boston, MA  02111-1307  USA
*/

#include "shared.h"


bitmap_t bitmap;
cart_t cart;                
snd_t snd;
input_t input;
OPLL *opll;

/* The registers of the FM sound, for a save state. Nothing fills them, so a
 * state loses this sound: see docs/BACKLOG.md. */
struct {
  char reg[ 64 ];
} ym2413;


void audio_init( int rate, double fps );


/* Turns the console on. The caller has already given the picture its memory and
 * put the cartridge in. A rate of 0 means no sound. */
const char *system_init( int rate, region_t which )
{
    const char *reason;
    const region_values_t *values = region_values( which, &reason );
    if ( values == NULL )
        return reason;
    region = values;
    sms.country = region->country;

    vdp_init();
    sms_init();
    render_init();
    audio_init( rate, region->frames_per_second );
    sms.save = 0;
    memset(&input, 0, sizeof(input_t));

    return NULL;
}

void audio_init( int rate, double fps )
{
    memset(&snd, 0, sizeof(snd_t));
    snd.log = 0;
    snd.callback = NULL;

    if(!rate) return;

    /* The samples of a frame, to the nearest: 368 at 22,050 Hz */
    snd.bufsize = (int)((rate / fps) + 0.5);

    snd.buffer[0] = (signed short int *)malloc(snd.bufsize * 2);
    snd.buffer[1] = (signed short int *)malloc(snd.bufsize * 2);
    if(!snd.buffer[0] || !snd.buffer[1]) return;
    memset(snd.buffer[0], 0, snd.bufsize * 2);
    memset(snd.buffer[1], 0, snd.bufsize * 2);

    snd.fm_buffer = (signed short int *)malloc(snd.bufsize * 2);
    if(!snd.fm_buffer) return;
    memset(snd.fm_buffer, 0, snd.bufsize * 2);

    snd.psg_buffer = (signed short int *)malloc(snd.bufsize * 2);
    if(!snd.psg_buffer) return;
    memset(snd.psg_buffer, 0, snd.bufsize * 2);

    /* The PSG has the clock of the Z80: the cycles of a frame make its samples */
    SN76496_init(0, region->lines_per_frame * region->cycles_per_line, 255, snd.bufsize);

    OPLL_init(region->master_clock, rate) ;
    opll = OPLL_new() ;
    OPLL_reset(opll) ;
    OPLL_reset_patch(opll,0) ;            /* if use default voice data. */ 

    /* Only now: without the memory above, the game plays without sound */
    snd.enabled = 1;
}


void system_shutdown(void)
{
    if(snd.enabled)
    {
        OPLL_delete(opll);
        OPLL_close();
    }

    /* Free the sound buffers, which the next audio_init allocates again */
    free(snd.buffer[0]);
    free(snd.buffer[1]);
    free(snd.fm_buffer);
    free(snd.psg_buffer);
    memset(&snd, 0, sizeof(snd_t));
}


void system_reset(void)
{
    cpu_reset();
    vdp_reset();
    sms_reset();
    render_reset();
    if(snd.enabled)
    {
        OPLL_reset(opll) ;
        OPLL_reset_patch(opll,0) ;            /* if use default voice data. */ 
    }
}


/* A state is a raw copy of the memory of the program: another version may fail
 * to read it. The save states are unplugged: see docs/BACKLOG.md. */
void system_save_state(void *fd)
{
    fwrite(&vdp, sizeof(t_vdp), 1, fd);
    fwrite(&sms, sizeof(t_sms), 1, fd);
    fwrite(Z80_Context, sizeof(Z80_Regs), 1, fd);
    fwrite(&after_EI, sizeof(int), 1, fd);
    fwrite(&ym2413.reg[0], 0x40, 1, fd);
    fwrite(&sn[0], sizeof(t_SN76496), 1, fd);
}


void system_load_state(void *fd)
{
    int i;
    uint8 reg[0x40];

    cpu_reset();
    system_reset();

    fread(&vdp, sizeof(t_vdp), 1, fd);
    fread(&sms, sizeof(t_sms), 1, fd);
    fread(Z80_Context, sizeof(Z80_Regs), 1, fd);
    fread(&after_EI, sizeof(int), 1, fd);
    fread(reg, 0x40, 1, fd);
    fread(&sn[0], sizeof(t_SN76496), 1, fd);

    /* The registers of the Z80 came with an address of the program that saved
     * them: this function. */
    z80_set_irq_callback(sms_irq_callback);

    /* The memory as after a reset, then the pages that the game had chosen */
    cpu_readmap[0] = cart.rom + 0x0000;
    cpu_readmap[1] = cart.rom + 0x2000;
    cpu_readmap[2] = cart.rom + 0x4000;
    cpu_readmap[3] = cart.rom + 0x6000;
    cpu_readmap[4] = cart.rom + 0x0000;
    cpu_readmap[5] = cart.rom + 0x2000;
    cpu_readmap[6] = sms.ram;
    cpu_readmap[7] = sms.ram;

    cpu_writemap[0] = sms.dummy;
    cpu_writemap[1] = sms.dummy;
    cpu_writemap[2] = sms.dummy;         
    cpu_writemap[3] = sms.dummy;
    cpu_writemap[4] = sms.dummy;         
    cpu_writemap[5] = sms.dummy;
    cpu_writemap[6] = sms.ram;           
    cpu_writemap[7] = sms.ram;

    sms_mapper_w(3, sms.fcr[3]);
    sms_mapper_w(2, sms.fcr[2]);
    sms_mapper_w(1, sms.fcr[1]);
    sms_mapper_w(0, sms.fcr[0]);

    /* render.c keeps its own copy of the colors and of the tiles */
    for ( i = 0; i < PALETTE_SIZE; i++ )
      palette_sync( i );
    for ( i = 0; i < 0x4000; i++ )
      pattern_sync( i );

    /* The FM sound, register by register */
    if(snd.enabled)
    {
        OPLL_reset(opll) ;
        OPLL_reset_patch(opll,0) ;            /* if use default voice data. */ 

        /* The rhythm first */
        ym2413_write(0, 0, 0x0E);
        ym2413_write(0, 1, reg[0x0E]);

        /* The instrument that the game made itself */
        for(i = 0x00; i <= 0x07; i += 1)
        {
            ym2413_write(0, 0, i);
            ym2413_write(0, 1, reg[i]);
        }

        /* The notes: low bits */
        for(i = 0x10; i <= 0x18; i += 1)
        {
            ym2413_write(0, 0, i);
            ym2413_write(0, 1, reg[i]);
        }

        /* The notes: high bit, octave, key and sustain */
        for(i = 0x20; i <= 0x28; i += 1)
        {
            ym2413_write(0, 0, i);
            ym2413_write(0, 1, reg[i]);
        }

        /* Instruments and volumes */
        for(i = 0x30; i <= 0x38; i += 1)
        {
            ym2413_write(0, 0, i);
            ym2413_write(0, 1, reg[i]);
        }
    }
}

/* Offset 0 says which register, offset 1 gives its value */
void ym2413_write(int chip, int offset, int data)
{
    static uint8 latch = 0;
    if(offset & 1)
        OPLL_writeReg(opll, latch, data);
    else
        latch = data;
}







