/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2008-2015, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a.
 */

#include "shared.h"

t_sms sms;


/* The sound chips have played this frame up to this cycle */
static int played;

/* A sound chip obeys each write at once. So it plays up to the cycle of a write
 * before it gets it, and up to the last cycle at the end of the frame. */
static void play_sound(int cycle)
{
    int frame = region->lines_per_frame * region->cycles_per_line;
    int i;

    /* An instruction may go past the end of its line, or of the frame */
    if(cycle > frame) cycle = frame;
    if(cycle <= played) return;

    SN76496Update(0, snd.psg_buffer, played, cycle);

    if(sms.use_fm)
        for(i = played * snd.bufsize / frame; i < cycle * snd.bufsize / frame; i++)
            snd.fm_buffer[i] = OPLL_calc(opll);

    played = cycle;
}


/* The cycle of the frame where the Z80 is */
static int now(void)
{
    return (vdp.line + 1) * region->cycles_per_line - z80_ICount;
}


/* One frame: the Z80, the picture and the sound, line by line */
void sms_frame(void)
{
    if(input.system & INPUT_HARD_RESET)
    {
        system_reset();
    }

    /* The PAUSE button pulls the NMI pin of the Z80, once, when it goes down.
     * No program can refuse this interrupt: it calls 0x0066. */
    if(input.system & INPUT_PAUSE)
    {
        if(!sms.paused)
        {
            sms.paused = 1;

            z80_set_nmi_line(ASSERT_LINE);
            z80_set_nmi_line(CLEAR_LINE);
        }
    }
    else
    {
         sms.paused = 0;
    }

    if(snd.log) snd.callback(0x00);

    for(vdp.line = 0; vdp.line < region->lines_per_frame; vdp.line += 1)
    {
        /* The interrupts of the video chip */
        vdp_run();

        /* The chip draws while the Z80 runs. Here, the whole line is drawn
         * first: what the game changes in the middle of it shows on the next
         * one. */
        render_line(vdp.line);

        /* The Z80 ends the instruction that it has started, and the next line
         * does not take these cycles back. */
        z80_execute(region->cycles_per_line);
    }

    if(snd.enabled) 
    {
        int count;

        play_sound(region->lines_per_frame * region->cycles_per_line);
        played = 0;

        for(count = 0; count < snd.bufsize; count += 1)
        {
            signed short sample = snd.fm_buffer[count] + snd.psg_buffer[count];
            snd.buffer[0][count] = sample;
            snd.buffer[1][count] = sample;
        }
    }
}


void sms_init(void)
{
    cpu_reset();
    sms_reset();
}


void sms_reset(void)
{
    memset(sms.dummy, 0, 0x2000);
    memset(sms.ram, 0, 0x2000);
    memset(sms.sram, 0, 0x8000);
    sms.paused = sms.save = sms.port_3F = sms.port_F2 = sms.irq = 0x00;

    /* What the Z80 sees, by pieces of 8 KB: pages 0, 1 and 0 of the cartridge,
     * then the RAM, twice. The mapper of Sega starts with pages 0, 1 and 2. */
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

    sms.fcr[0] = 0x00;
    sms.fcr[1] = 0x00;
    sms.fcr[2] = 0x01;
    sms.fcr[3] = 0x00;
}


void cpu_reset(void)
{
    z80_reset(0);
    z80_set_irq_callback(sms_irq_callback);
}


/* Write a byte to memory. The registers of the mapper lie under the last four
 * bytes of the RAM, so these go to both. */
void cpu_writemem16(int address, int data)
{
    cpu_writemap[(address >> 13)][(address & 0x1FFF)] = data;
    if(address >= 0xFFFC) sms_mapper_w(address & 3, data);
}


/* Write to a port. The console only looks at A7, A6 and A0, so the PSG answers
 * from 0x40 to 0x7F, and the video chip from 0x80 to 0xBF. Here, only the ports
 * below do. */
void cpu_writeport(int port, int data)
{
    switch(port & 0xFF)
    {
        case 0x7E: /* the PSG, the sound chip */
        case 0x7F:
            if(snd.log) {
            snd.callback(0x03);
            snd.callback(data);
            }
            if(snd.enabled)
            {
                play_sound(now());
                SN76496Write(0, data);
            }
            break;

        case 0xBE: /* the video chip: data */
            vdp_data_w(data);
            break;

        case 0xBD: /* the video chip: commands */
        case 0xBF:
            vdp_ctrl_w(data);
            break;

        case 0xF0: /* the YM2413, the FM sound: which register... */
        case 0xF1: /* ... and its value */
            if(snd.log) {
            snd.callback((port & 1) ? 0x06 : 0x05);
            snd.callback(data);
            }
            if(snd.enabled && sms.use_fm)
            {
                play_sound(now());
                ym2413_write(0, port & 1, data);
            }
            break;

        case 0xF2: /* bit 0 can be read back: the sign that there is FM sound */
            if(sms.use_fm) sms.port_F2 = (data & 1);
            break;

        case 0x3F:
            /* Bits 7 and 5 are the levels of the TH pins of ports B and A.
             * Port 0xDD gives them back in its bits 7 and 6. A Japanese console
             * does not, and games use it to tell the two apart. Bits 3 and 1
             * say whether these pins are inputs: here, they do not count. */
             sms.port_3F = ((data & 0x80) | (data & 0x20) << 1) & 0xC0;
            if(sms.country == TYPE_DOMESTIC) sms.port_3F ^= 0xC0;
            break;
    }
}


/* Read from a port. On the console, the counters answer from 0x40 to 0x7F, the
 * video chip from 0x80 to 0xBF, and the controllers from 0xC0 to 0xFF. Under
 * 0x40, nobody does: the first Master System gives the last byte of the
 * instruction. Here, any port without a case gives 0xFF. */
int cpu_readport(int port)
{
    uint8 temp = 0xFF;

    switch(port & 0xFF)
    {
        case 0x7E:
            return (vdp_vcounter_r());
            break;
    
        case 0x7F:
            return (vdp_hcounter_r());
            break;
    
        case 0xC0: /* the controllers: a bit is 0 while its button is down */
        case 0xDC:
            temp = 0xFF;
            if(input.pad[0] & INPUT_UP)      temp &= ~0x01;
            if(input.pad[0] & INPUT_DOWN)    temp &= ~0x02;
            if(input.pad[0] & INPUT_LEFT)    temp &= ~0x04;
            if(input.pad[0] & INPUT_RIGHT)   temp &= ~0x08;
            if(input.pad[0] & INPUT_BUTTON1) temp &= ~0x10;
            if(input.pad[0] & INPUT_BUTTON2) temp &= ~0x20;
            if(input.pad[1] & INPUT_UP)      temp &= ~0x40;
            if(input.pad[1] & INPUT_DOWN)    temp &= ~0x80;
            return (temp);
    
        case 0xC1: /* the rest of the second controller */
        case 0xDD:
            temp = 0xFF;
            if(input.pad[1] & INPUT_LEFT)    temp &= ~0x01;
            if(input.pad[1] & INPUT_RIGHT)   temp &= ~0x02;
            if(input.pad[1] & INPUT_BUTTON1) temp &= ~0x04;
            if(input.pad[1] & INPUT_BUTTON2) temp &= ~0x08;
            if(input.system & INPUT_SOFT_RESET) temp &= ~0x10;

            /* The TH pins of ports B and A: 1 on the console, when nothing
             * drives them. Here, what the game last wrote to port 0x3F, and 0
             * before that. */
            return ((temp & 0x3F) | (sms.port_3F & 0xC0));

        case 0xBE:
            return (vdp_data_r());
    
        case 0xBD:
        case 0xBF:
            return (vdp_ctrl_r());

        case 0xF2:
            if(sms.use_fm) return (sms.port_F2);
            break;
    }
    return (0xFF);     
}


/* The mapper of the cartridge. Each register picks a page of 16 KB: 0xFFFD for
 * 0x0000, 0xFFFE for 0x4000, 0xFFFF for 0x8000. Bit 3 of 0xFFFC puts the RAM of
 * the cartridge at 0x8000 instead, and bit 2 says which half of it.
 *
 * On a cartridge, the first KB never leaves page 0, where the interrupts are.
 * Here, it goes with the rest. */
void sms_mapper_w(int address, int data)
{
    uint8 page = (data % cart.pages);

    sms.fcr[address] = data;

    switch(address)
    {
        case 0:
            if(data & 8)
            {
                sms.save = 1;
                /* RAM */
                cpu_readmap[4]  = &sms.sram[(data & 4) ? 0x4000 : 0x0000];
                cpu_readmap[5]  = &sms.sram[(data & 4) ? 0x6000 : 0x2000];
                cpu_writemap[4] = &sms.sram[(data & 4) ? 0x4000 : 0x0000];
                cpu_writemap[5] = &sms.sram[(data & 4) ? 0x6000 : 0x2000];
            }
            else
            {
                /* ROM again */
                cpu_readmap[4]  = &cart.rom[((sms.fcr[3] % cart.pages) << 14) + 0x0000];
                cpu_readmap[5]  = &cart.rom[((sms.fcr[3] % cart.pages) << 14) + 0x2000];
                cpu_writemap[4] = sms.dummy;
                cpu_writemap[5] = sms.dummy;
            }
            break;

        case 1:
            cpu_readmap[0] = &cart.rom[(page << 14) + 0x0000];
            cpu_readmap[1] = &cart.rom[(page << 14) + 0x2000];
            break;

        case 2:
            cpu_readmap[2] = &cart.rom[(page << 14) + 0x0000];
            cpu_readmap[3] = &cart.rom[(page << 14) + 0x2000];
            break;

        case 3:
            if(!(sms.fcr[0] & 0x08))
            {
                cpu_readmap[4] = &cart.rom[(page << 14) + 0x0000];
                cpu_readmap[5] = &cart.rom[(page << 14) + 0x2000];
            }
            break;
    }
}


/* The byte that the Z80 finds on the bus when it takes an interrupt. Mode 1,
 * the one of the games, does not use it. The first Master System leaves a
 * random one there, the next ones 0xFF. */
int sms_irq_callback(int param)
{
    return (0xFF);
}
