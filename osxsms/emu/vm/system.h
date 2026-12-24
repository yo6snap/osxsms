/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2008, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a.
 */

#ifndef _SYSTEM_H_
#define _SYSTEM_H_

void ym2413_write(int chip, int offset, int data);
extern OPLL *opll;

#define BMP_WIDTH           (256)
#define BMP_HEIGHT          (192)

/* The buttons of a controller, in input.pad[0] and input.pad[1] */
#define INPUT_UP          (0x00000001)
#define INPUT_DOWN        (0x00000002)
#define INPUT_LEFT        (0x00000004)
#define INPUT_RIGHT       (0x00000008)
#define INPUT_BUTTON2     (0x00000010)
#define INPUT_BUTTON1     (0x00000020)

/* The buttons of the console, in input.system. INPUT_SOFT_RESET is the RESET
 * button: the game sees it, and does what it wants. INPUT_HARD_RESET starts the
 * game again. */
#define INPUT_PAUSE       (0x00000002)
#define INPUT_SOFT_RESET  (0x00000004)
#define INPUT_HARD_RESET  (0x00000008)

typedef struct {
  int pad[2];
  int system;
} input_t;

typedef struct {
  int enabled;
  int bufsize;                /* samples in a frame */
  signed short *buffer[2];    /* the sound of the last frame, left and right */
  signed short *fm_buffer;    /* internal use only */
  signed short *psg_buffer;   /* internal use only */
  int log;                    /* 1 = callback gets the writes to the sound */
  void (*callback)(int data); /* nothing uses it yet */
} snd_t;

typedef struct {
  uint8 *rom;
  int pages;              /* of 16k: up to 256, so 4 MB */
} cart_t;

/* The picture. Whoever starts the core gives its size and its memory. */
typedef struct {
  unsigned char *data;    /* one byte per pixel: an index in pal.color */
  int width;
  int height;
  int pitch;
  int depth;
  struct {
    uint8 color[ 256 ][ 4 ];  /* red, green, blue, and 0 */
  } pal;
} bitmap_t;

extern bitmap_t bitmap;
extern snd_t snd;
extern cart_t cart;
extern input_t input;

extern const char *system_init( int rate, region_t which ); /* NULL, or the reason */
extern void system_shutdown( void );
extern void system_reset( void );
extern void system_save_state( void *fd );
extern void system_load_state( void *fd );

#endif /* _SYSTEM_H_ */
