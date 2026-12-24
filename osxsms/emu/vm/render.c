/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2008, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a. The colors that can change on every line are the work
 * of Olivier Parra.
 */

#include "shared.h"

/* vdp.reg[7]   bits 3-0   the backdrop color, one of the 16 of the sprites */
#define BACKDROP_COLOR (pal_realloc[ 0x10 | (vdp.reg[ 7 ] & 0x0F) ])

typedef struct pat_look_up_s {
  uint32 lo, hi;
} pat_look_up_t;

typedef enum {
  LUT_SPR_TRANSPARENT,
  LUT_SPR_COLLISION,
  LUT_SPR_PIXEL,
  LUT_BG_PIXEL
} lut_t;

/* The line being drawn, one byte per pixel: see render_init */
static uint8 *linebuf;

/* The 32 colors as they are now. A pixel takes its color when its line is
 * drawn, so a game can change them on every line. */
static uint8 pal_realloc[ 0x20 ];

/* The 512 tiles, one byte per pixel, in four copies: as they are, and flipped
 * horizontally, vertically, and both ways */
static uint8 cache[ 0x20000 ];

/* What a byte of a tile becomes in the cache: see pattern_sync */
static pat_look_up_t pat_look_up[ 2 ][ 4 ][ 0x100 ];

/* Which of two pixels shows, background and sprite: see render_init */
static uint8 lut[ 0x10000 ];


/****************************************************************************/
void render_init( void ) {
  int bx, sx, bt, st, bp, sc;
  lut_t c;

  /* bits         7 6 5 4 3 2 1 0
   * background   P T B B G G R R
   * sprite       S T B B G G R R
   *
   * P   1 = the tile is in front of the sprites
   * S   1 = another sprite already has this pixel
   * T   1 = opaque: any color but the first one of its palette */
  for ( bx = 0; bx < 0x100; bx++ ) {
    for( sx = 0; sx < 0x100; sx++ ) {
      bp = (bx & 0x80) ? 1 : 0;
      bt = (bx & 0x40) ? 1 : 0;
      sc = (sx & 0x80) ? 1 : 0;
      st = (sx & 0x40) ? 1 : 0;
      
      if ( !st )
	c = LUT_SPR_TRANSPARENT;
      else if ( sc )
	c = LUT_SPR_COLLISION;
      else
	c = bp ? (bt ? LUT_BG_PIXEL : LUT_SPR_PIXEL) : LUT_SPR_PIXEL;
      
      lut[ (bx << 8) | sx ] = c;
    }
  }

  int pos, val;
  for ( pos = 0; pos < 4; pos++ )
    for ( val = 0; val < 0x100; val++ ) {
      /* As it is */
      pat_look_up[ 0 ][ pos ][ val ].lo = 
	(((val >> 7) & 0x1) << (pos + 0)) |
	(((val >> 6) & 0x1) << (pos + 8)) |
	(((val >> 5) & 0x1) << (pos + 16)) |
	(((val >> 4) & 0x1) << (pos + 24));
      pat_look_up[ 0 ][ pos ][ val ].hi =
	(((val >> 3) & 0x1) << (pos + 0)) |
	(((val >> 2) & 0x1) << (pos + 8)) |
	(((val >> 1) & 0x1) << (pos + 16)) |
	(((val >> 0) & 0x1) << (pos + 24));

      /* Flipped horizontally */
      pat_look_up[ 1 ][ pos ][ val ].lo = 
	(((val >> 0) & 0x1) << (pos + 0)) |
	(((val >> 1) & 0x1) << (pos + 8)) |
	(((val >> 2) & 0x1) << (pos + 16)) |
	(((val >> 3) & 0x1) << (pos + 24));
      pat_look_up[ 1 ][ pos ][ val ].hi =
	(((val >> 4) & 0x1) << (pos + 0)) |
	(((val >> 5) & 0x1) << (pos + 8)) |
	(((val >> 6) & 0x1) << (pos + 16)) |
	(((val >> 7) & 0x1) << (pos + 24));
    }

  render_reset();
}

/* ************************************************************************* */
void render_reset( void ) {
  memset( bitmap.data, 0, bitmap.pitch * bitmap.height );

  int i;
  for ( i = 0; i < 32; i++ )
    pal_realloc[ i ] = (i & 0x0F) ? 0x40 : 0x00;

  /* The 64 colors, for the display: 0, 64, 128 or 192 for each component. The
   * console goes up to full light. */
  for ( i = 0; i < 256; i++ ) {
    bitmap.pal.color[ i ][ 0 ] = (i & 0x03) << 6;
    bitmap.pal.color[ i ][ 1 ] = (i & 0x0C) << 4;
    bitmap.pal.color[ i ][ 2 ] = (i & 0x30) << 2;
    bitmap.pal.color[ i ][ 3 ] = 0;
  }

  memset( cache, 0, sizeof( cache ) );
}

/* ************************************************************************* */
/* One line of the picture.
 *
 * vdp.reg[0]   bit 5   1 = the left column shows the backdrop color
 * vdp.reg[1]   bit 6   1 = the display is on */
void render_line( int line ) {
  /* The sprites of the chip can also collide outside of the picture, in the
   * border. Here, they cannot. */
  if ( line >= BMP_HEIGHT )
    return;

  linebuf = &bitmap.data[ line * bitmap.pitch ];
    
  /* With the display off, the chip still counts the sprites of the line. When
   * bit 0 of register 2 is 0, the 315-5124 shows rows 0 to 11 of the background
   * in place of rows 16 to 27. Here, both give an empty line. */
  if( !(vdp.reg[ 1 ] & 0x40) || !(vdp.reg[ 2 ] & 1) )
    memset( linebuf, BACKDROP_COLOR, BMP_WIDTH );
  else {
    /* Always in mode 4. The chip also has the modes of the TMS9918 (register 0,
     * bit 2 = 0). */
    render_bg( line );
    render_sprites( line );

    if ( vdp.reg[ 0 ] & 0x20 )
      memset( linebuf, BACKDROP_COLOR, 8 );
  }
}

/* ************************************************************************* */
/* The background: 32 x 28 tiles of 8 x 8 pixels. 24 rows show at a time.
 *
 * vdp.reg[0]   bit 7      1 = columns 24 to 31 do not scroll vertically
 *              bit 6      1 = lines 0 to 15 do not scroll horizontally
 * vdp.reg[2]   bits 3-1   A13 to A11 of the table below
 * vdp.reg[8]              horizontal scroll: the picture goes right
 * vdp.reg[9]              vertical scroll: the picture goes up
 *
 * For each tile, 2 bytes, the low one first:
 *              bit 12     1 = in front of the sprites, except its color 0
 *              bit 11     1 = the 16 colors of the sprites
 *              bit 10     1 = flipped vertically
 *              bit 9      1 = flipped horizontally
 *              bits 8-0   the number of the tile, 32 bytes each in VRAM */
void render_bg( int line ) {
  int locked = 0;

  /* The chip reads the vertical scroll (register 9) once per frame. Here, it
   * is read on every line. */
  int v_line = (line + vdp.reg[9]) % 224;
  int v_row  = (v_line & 7) << 3;
  int hscroll = 
    ((vdp.reg[0] & 0x40) && (line < 0x10)) ? 0 : (0x100 - vdp.reg[8]);
  int column = 0;
  uint16 *nt = (uint16 *)&vdp.vram[vdp.ntab + ((v_line >> 3) << 6)];
  int nt_scroll = (hscroll >> 3);
  int shift = (hscroll & 7);
  uint8 *linebuf_ptr = &linebuf[ 0 - shift ];

  /* A scroll that is not a multiple of 8 uncovers a few pixels on the left. The
   * chip gives them one color: which one is not settled (see docs/VDP.md).
   * Here, the end of a tile shows. */
  if ( shift ) {
    uint16 attr = nt[(column + nt_scroll) & 0x1F];
#ifndef LSB_FIRST
    attr = (((attr & 0xFF) << 8) | ((attr & 0xFF00) >> 8));
#endif
    int spr_pal_bit = (attr & 0x0800) >> 7;
    int bg_priority_bit = (attr & 0x1000) >> 5;
    int cache_off = ((attr & 0x7FF) << 6) | v_row;
    int x;

    for( x = shift; x < 8; x++ )
      linebuf[ (0 - shift) + x ] = 
	pal_realloc[ cache[ cache_off | x ] | spr_pal_bit ] | 
	bg_priority_bit;
    column++;
  }

  linebuf_ptr += column << 3;
  for( ; column < 32; column++ ) {
    /* The last 8 columns, on the right, without the vertical scroll */
    if ( (vdp.reg[0] & 0x80) && (!locked) && (column >= 24) ) {
      locked = 1;
      v_row = (line & 7) << 3;
      nt = (uint16 *)&vdp.vram[ ((vdp.reg[2] << 10) & 0x3800) + 
				((line >> 3) << 6) ];
    }

    uint16 attr = nt[ (column + nt_scroll) & 0x1F ];
#ifndef LSB_FIRST
    attr = (((attr & 0xFF) << 8) | ((attr & 0xFF00) >> 8));
#endif
    int spr_pal_bit = (attr & 0x0800) >> 7;
    int bg_priority_bit = (attr & 0x1000) >> 5;
    int cache_off = ((attr & 0x7FF) << 6) | v_row;
    int x;

    for ( x = 0; x < 8; x++ ) {
      *linebuf_ptr++ = 
	pal_realloc[ cache[ cache_off++ ] | spr_pal_bit ] | 
	bg_priority_bit;
    }
  }

  /* The start of the last tile, on the right */
  if ( shift ) {
    char *p = (char *)&linebuf[ (0 - shift) + (column << 3) ];
    
    uint16 attr = nt[(column + nt_scroll) & 0x1F];
#ifndef LSB_FIRST
    attr = (((attr & 0xFF) << 8) | ((attr & 0xFF00) >> 8));
#endif
    int spr_pal_bit = (attr & 0x0800) >> 7;
    int bg_priority_bit = (attr & 0x1000) >> 5;
    int cache_off = ((attr & 0x7FF) << 6) | v_row;
    int x;

    for ( x = 0; x < shift; x++ )
      p[ x ] = 
	pal_realloc[ cache[ cache_off | x ] | spr_pal_bit ] | 
	bg_priority_bit;
  }
}

/* ************************************************************************* */
/* The sprites of a line. The table holds 64 of them, a line shows 8, and the
 * first ones of the table are in front.
 *
 * vdp.reg[0]   bit 3      1 = all of them 8 pixels to the left
 * vdp.reg[1]   bit 1      1 = 8 x 16 pixels: two tiles, one above the other
 *              bit 0      1 = twice as big
 * vdp.reg[5]   bits 6-1   A13 to A8 of the table below
 * vdp.reg[6]   bit 2      1 = tiles 256 to 511
 * vdp.status   bit 5      COL: two sprites have a pixel at the same place
 *
 * The table:   00 to 3F   the line above each sprite; 208 ends the list
 *              80 to FF   2 bytes for each: its column, and its tile */
void render_sprites( int line ) {
  int i;
  int count = 0;
  int width = 8;
  int height = (vdp.reg[1] & 0x02) ? 16 : 8;
  uint8 *st = (uint8 *)&vdp.vram[vdp.satb];

  /* The 315-5124 only doubles the width of the first four of a line. Here,
   * that of all eight. */
  if( vdp.reg[ 1 ] & 0x01 ) {
    width *= 2;
    height *= 2;
  }

  /* One bit per pixel that a sprite has taken. On the chip, sprites also
   * collide behind a tile that hides them. Here, they do not. */
  uint8 spr_col[ 256 / 8 ];
  memset( spr_col, 0, sizeof( spr_col ) );
  
  for ( i = 0; i < 64; i++ ) {
    int yp = st[i];

    if(yp == 208) return;
    yp += 1;

    /* A sprite can come in from the top */
    if(yp > 240) yp -= 256;

    if((line >= yp) && (line < (yp + height))) {
      uint8 *linebuf_ptr;

      /* The part of the sprite that is in the picture */
      int start = 0;
      int end = width;

      int xp = st[0x80 + (i << 1)];
      int n = st[0x81 + (i << 1)];

      count += 1;

      /* One too many: the chip then sets bit 6 of its status (OVR). Here,
       * nothing tells the game. */
      if((vdp.limit) && (count == 9)) return;

      if(vdp.reg[0] & 0x08) xp -= 8;
      if(vdp.reg[6] & 0x04) n |= 0x0100;
      if(vdp.reg[1] & 0x02) n &= 0x01FE;    /* the first tile of two is even */

      linebuf_ptr = (uint8 *)&linebuf[xp];

      if(xp < 0) 
	start = (0 - xp);
      if((xp + width) > 256)        
	end = (256 - xp);

      if ( vdp.reg[ 1 ] & 0x01 ) {
	int spr_col_off = (xp + (start >> 1)) >> 3;
	int spr_col_bit = (xp + (start >> 1)) & 0x7;
	int spr_col_msk = 1 << spr_col_bit;
	int cache_off = (n << 6) | (((line - yp) >> 1) << 3);
	int x;

	for( x = start; x < end; x++ ) {
	  uint8 sp = 
	    pal_realloc[ cache[ cache_off + (x >> 1) ] | 0x10 ] |
	    ((spr_col[ spr_col_off ] & spr_col_msk) << (0x7 ^ spr_col_bit));
	  uint8 bg = linebuf_ptr[ x ];
	  
	  switch ( lut[ (bg << 8) | sp ] ) {
	  case LUT_SPR_TRANSPARENT:
	    break;
	  case LUT_SPR_COLLISION:
	    vdp.status |= 0x20;
	    break;
	  case LUT_SPR_PIXEL:
	    linebuf_ptr[ x ] = (sp & 0x7F);
	    spr_col[ spr_col_off ] |= spr_col_msk;
	    break;
	  case LUT_BG_PIXEL:
	    break;
	  }

	  spr_col_off += spr_col_msk >> 7;
	  spr_col_bit = (spr_col_bit + 1) & 0x7;
	  spr_col_msk = 1 << spr_col_bit;
	}
      } else {
	int spr_col_off = (xp + start) >> 3;
	int spr_col_bit = (xp + start) & 0x7;
	int spr_col_msk = 1 << spr_col_bit;
	int cache_off = (n << 6) | ((line - yp) << 3);
	int x;

	for ( x = start; x < end; x++ ) {
	  uint8 sp = 
	    pal_realloc[ cache[ cache_off + x ] | 0x10 ] |
	    ((spr_col[ spr_col_off ] & spr_col_msk) << (0x7 ^ spr_col_bit));
	  uint8 bg = linebuf_ptr[ x ];
	  
	  switch ( lut[ (bg << 8) | sp ] ) {
	  case LUT_SPR_TRANSPARENT:
	    break;
	  case LUT_SPR_COLLISION:
	    vdp.status |= 0x20;
	    break;
	  case LUT_SPR_PIXEL:
	    linebuf_ptr[ x ] = (sp & 0x7F);
	    spr_col[ spr_col_off ] |= spr_col_msk;
	    break;
	  case LUT_BG_PIXEL:
	    break;
	  }

	  spr_col_off += spr_col_msk >> 7;
	  spr_col_bit = (spr_col_bit + 1) & 0x7;
	  spr_col_msk = 1 << spr_col_bit;
	}
      }
    }
  }
}

/****************************************************************************/
/* A byte of the VRAM changed. It may belong to a tile: the cache follows. */
void pattern_sync( int index ) {
  /* A tile is 8 rasters of 8 pixels. In VRAM, a raster is 4 bytes, and a pixel
   * has one bit in each.
   *
   * raster 0 in VRAM
   * +---------------------------------+
   * | p00*p10*p20*p30*p40*p50*p60*p70*| byte 0
   * +---------------------------------+
   * | p01 p11 p21 p31 p41 p51 p61 p71 | byte 1
   * +---------------------------------+
   * | p02 p12 p22 p32 p42 p52 p62 p72 | byte 2
   * +---------------------------------+
   * | p03 p13 p23 p33 p43 p53 p63 p73 | byte 3
   * +---------------------------------+
   * pij is a bit where :
   * - i is the bit number in current byte
   * - j the current byte
   *
   * raster 0 on screen
   * +-------------------------+
   * | 0 0 0 0 p73 p72 p71 p70*| pixel 0 (color index 0 in palette)
   * +-------------------------+
   * | 0 0 0 0 p63 p62 p61 p60*| pixel 1 (color index 1 in palette)
   * +-------------------------+
   * | 0 0 0 0 p53 p52 p51 p50*| pixel 2             ...
   * +-------------------------+
   * | 0 0 0 0 p43 p42 p41 p40*| pixel 3
   * +-------------------------+
   * | 0 0 0 0 p33 p32 p31 p30*| pixel 4
   * +-------------------------+
   * | 0 0 0 0 p23 p22 p21 p20*| pixel 5
   * +-------------------------+
   * | 0 0 0 0 p13 p12 p11 p10*| pixel 6             ...
   * +-------------------------+
   * | 0 0 0 0 p03 p02 p01 p00*| pixel 7 (color index 7 in palette)
   * +-------------------------+
   *
   * So a byte of the VRAM changes 8 pixels of the cache. */
  const uint32 mask_lookup[ 4 ] = {
    0xFEFEFEFE,
    0xFDFDFDFD,
    0xFBFBFBFB,
    0xF7F7F7F7
  };
  const int pos = index & 0x3;
  const int cache_off = index << 1;
  const uint32 mask = mask_lookup[ pos ];
  const pat_look_up_t *src = &pat_look_up[ 0 ][ pos ][ vdp.vram[ index ] ];
  const pat_look_up_t *src_f = src + 0x400;
  uint32 *dst = (uint32 *)(cache + (cache_off & ~0x7));
  uint32 *dst_f = (uint32 *)(cache + (cache_off & ~0x3F) + 
			     ((((index >> 2) & 0x7) ^ 0x7) << 3));
  
  /* Bank 0 */
  dst[ 0 ] = (dst[ 0 ] & mask) | src->lo;
  dst[ 1 ] = (dst[ 1 ] & mask) | src->hi;

  /* Bank 1 : Horizontal Flip */
  dst[ 0x2000 ] = (dst[ 0x2000 ] & mask) | src_f->lo;
  dst[ 0x2001 ] = (dst[ 0x2001 ] & mask) | src_f->hi;

  /* Bank 2 : Vertical Flip */
  dst_f[ 0x4000 ] = (dst_f[ 0x4000 ] & mask) | src->lo;
  dst_f[ 0x4001 ] = (dst_f[ 0x4001 ] & mask) | src->hi;
  
  /* Bank 3 : Horizontal + Vertical Flip */
  dst_f[ 0x6000 ] = (dst_f[ 0x6000 ] & mask) | src_f->lo;
  dst_f[ 0x6001 ] = (dst_f[ 0x6001 ] & mask) | src_f->hi;
}

/* ************************************************************************* */
/* A color of the CRAM changed: 0 to 15 for the tiles, 16 to 31 for the sprites,
 * and for the tiles that ask for them. */
void palette_sync( int index ) {
  pal_realloc[ index ] = 
    (vdp.cram[ index ] & 0x3F) |    /* --BBGGRR */
    ((index & 0x0F) ? 0x40 : 0x00); /* T: all but color 0 of each palette */
}
