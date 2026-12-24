/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

/* Plays a game on the core of osxsms, set up the way the emulator sets it up,
 * with keys given by a script. No window and no sound card: the frames run as
 * fast as the processor allows.
 *
 * usage: play <game> <frames> <keys> [<pictures> <frame,frame,...>] [<sound>]
 *        play -text <frame,frame,...> <game> <frames> <keys>
 *
 * For every frame, one line goes to the standard output: the number of the
 * frame, from 1, then the CRC-32 of its picture and of its sound.
 * - The picture is what the emulator draws: 256 x 192 pixels, three bytes each,
 *   red, green and blue, through the palette of the core.
 * - The sound is what the emulator gives to OpenAL: the samples of the frame,
 *   16-bit, little-endian, left and right in turn.
 * With <pictures>, the pictures of the frames listed after it are written there,
 * in that order, in the same bytes. With <sound>, the whole sound is written
 * there, in the same bytes.
 *
 * -text is for a program that writes its results on the screen. Only the frames
 * listed after it are printed: the number of the frame and the CRC-32 of its
 * picture, then the text of the screen, without its empty lines.
 *
 * The keys are a list of presses separated by commas. "600:1" holds button 1
 * during 12 frames from frame 600; "700-760:r" holds right from frame 700 to
 * frame 760; "800-1000/50:2" presses button 2 every 50 frames from frame 800 to
 * frame 1000, 12 frames each time. "900:r1" holds right and button 1 together.
 * The keys are u, d, l, r, the buttons 1 and 2 of the pad, and p, the Pause
 * button of the console.
 */

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

#include "shared.h"
#include "saves.h"

#define WIDTH 256
#define HEIGHT 192
#define SOUND_RATE 22050
#define HELD 12

typedef struct {
  int first, last;      /* frames, both included */
  int every;            /* 0, or the period of a repeated press */
  int pad, system;      /* bits of input.pad[0] and of input.system */
} press_t;

static press_t presses[512];
static int nb_presses;

static int is_held( const press_t *p, int frame ) {
  if ( frame < p->first )
    return 0;
  if ( !p->every )
    return frame <= p->last;
  /* The last press that started at this frame or before. */
  int until = frame < p->last ? frame : p->last;
  int start = until - ( until - p->first ) % p->every;
  return frame - start < HELD;
}

/* Button 1 of the pad is the line TL of its port, button 2 the line TR. */
static int read_keys( const char *script ) {
  const char *s = script;
  while ( *s ) {
    press_t p = { 0, 0, 0, 0, 0 };
    char keys[16];
    int used = 0;
    if ( sscanf( s, "%d-%d/%d:%15[^,]%n", &p.first, &p.last, &p.every, keys, &used ) == 4 ) {
      if ( p.every < 1 )
        return 0;
    } else if ( used = 0, sscanf( s, "%d-%d:%15[^,]%n", &p.first, &p.last, keys, &used ) != 3 ) {
      used = 0;
      if ( sscanf( s, "%d:%15[^,]%n", &p.first, keys, &used ) != 2 )
        return 0;
      p.last = p.first + HELD - 1;
    }
    if ( p.first < 1 || p.last < p.first || nb_presses == 512 )
      return 0;
    for ( const char *k = keys; *k; k++ ) {
      switch ( *k ) {
        case 'u': p.pad |= INPUT_UP; break;
        case 'd': p.pad |= INPUT_DOWN; break;
        case 'l': p.pad |= INPUT_LEFT; break;
        case 'r': p.pad |= INPUT_RIGHT; break;
        case '1': p.pad |= INPUT_BUTTON1; break;
        case '2': p.pad |= INPUT_BUTTON2; break;
        case 'p': p.system |= INPUT_PAUSE; break;
        default: return 0;
      }
    }
    presses[nb_presses++] = p;
    s += used;
    if ( *s == ',' )
      s++;
    else if ( *s )
      return 0;
  }
  return 1;
}

/* The text of the screen, from the name table: two bytes per tile, the low byte
 * of its number first. In the font of the program, tile n is character n + 32;
 * a tile that is no character gives a '#'. */
static void print_text( void ) {
  const uint8_t *names = vdp.vram + ( ( vdp.reg[2] & 0x0E ) << 10 );
  for ( int row = 0; row < 24; row++, names += 64 ) {
    char line[33];
    int length = 0;
    for ( int column = 0; column < 32; column++ ) {
      int tile = names[2 * column] | ( names[2 * column + 1] & 1 ) << 8;
      line[column] = tile < 95 ? (char)( tile + 32 ) : '#';
      if ( tile )
        length = column + 1;
    }
    line[length] = 0;
    if ( length )
      printf( "%s\n", line );
  }
}

static int is_listed( const char *list, int frame ) {
  while ( list && *list ) {
    if ( atoi( list ) == frame )
      return 1;
    list = strchr( list, ',' );
    if ( list )
      list++;
  }
  return 0;
}

int main( int argc, char **argv ) {
  const char *pages = NULL;
  if ( argc == 6 && !strcmp( argv[1], "-text" ) ) {
    pages = argv[2];
    argc -= 2;
    argv += 2;
  }
  if ( argc != 4 && argc != 5 && argc != 6 && argc != 7 ) {
    fprintf( stderr, "usage: play <game> <frames> <keys> [<pictures> <frames>] [<sound>]\n"
                     "       play -text <frames> <game> <frames> <keys>\n" );
    return 2;
  }
  int frames = atoi( argv[2] );
  if ( frames < 1 || !read_keys( argv[3] ) ) {
    fprintf( stderr, "play: wrong frames or keys: %s %s\n", argv[2], argv[3] );
    return 2;
  }
  FILE *pictures = NULL, *sound = NULL;
  const char *wanted = NULL;
  if ( argc >= 6 ) {
    pictures = fopen( argv[4], "wb" );
    wanted = argv[5];
  }
  if ( argc == 5 || argc == 7 )
    sound = fopen( argv[argc - 1], "wb" );
  if ( ( argc >= 6 && !pictures ) || ( ( argc == 5 || argc == 7 ) && !sound ) ) {
    fprintf( stderr, "play: cannot write the output files\n" );
    return 2;
  }

  /* The same steps as -[SMSMainView playGame:], for a first game. */
  const char *reason = load_rom( argv[1] );
  if ( reason ) {
    fprintf( stderr, "play: cannot load %s: %s\n", argv[1], reason );
    return 1;
  }
  memset( &bitmap, 0, sizeof( bitmap_t ) );
  bitmap.width = WIDTH;
  bitmap.height = HEIGHT;
  bitmap.depth = 8;
  bitmap.pitch = WIDTH;
  bitmap.data = malloc( bitmap.pitch * HEIGHT );
  sms.use_fm = 0;
  sms.save = 0;
  if ( (reason = system_init( SOUND_RATE, REGION_US )) != NULL ) {
    fprintf( stderr, "play: %s\n", reason );
    return 1;
  }
  uint8_t palette[256][4];
  memcpy( palette, bitmap.pal.color, sizeof( palette ) );

  static uint8_t rgb[WIDTH * HEIGHT * 3];
  uint8_t *pcm = malloc( 4 * snd.bufsize );
  for ( int frame = 1; frame <= frames; frame++ ) {
    memset( &input, 0, sizeof( input ) );
    for ( int i = 0; i < nb_presses; i++ ) {
      if ( is_held( &presses[i], frame ) ) {
        input.pad[0] |= presses[i].pad;
        input.system |= presses[i].system;
      }
    }

    sms_frame();

    for ( int i = 0; i < WIDTH * HEIGHT; i++ ) {
      const uint8_t *c = palette[bitmap.data[( i / WIDTH ) * bitmap.pitch + i % WIDTH]];
      rgb[3 * i] = c[0];
      rgb[3 * i + 1] = c[1];
      rgb[3 * i + 2] = c[2];
    }
    for ( int i = 0; i < snd.bufsize; i++ ) {
      uint16_t left = (uint16_t)snd.buffer[0][i], right = (uint16_t)snd.buffer[1][i];
      pcm[4 * i] = left & 0xFF;
      pcm[4 * i + 1] = left >> 8;
      pcm[4 * i + 2] = right & 0xFF;
      pcm[4 * i + 3] = right >> 8;
    }
    unsigned long picture = crc32( 0, rgb, sizeof( rgb ) );
    if ( !pages ) {
      printf( "%d %08lx %08lx\n", frame, picture, crc32( 0, pcm, 4 * snd.bufsize ) );
    } else if ( is_listed( pages, frame ) ) {
      printf( "%d %08lx\n", frame, picture );
      print_text();
    }

    if ( pictures && is_listed( wanted, frame ) )
      fwrite( rgb, 1, sizeof( rgb ), pictures );
    if ( sound )
      fwrite( pcm, 1, 4 * snd.bufsize, sound );
  }

  if ( ( pictures && fclose( pictures ) ) || ( sound && fclose( sound ) ) ) {
    fprintf( stderr, "play: cannot write the output files\n" );
    return 1;
  }
  return 0;
}
