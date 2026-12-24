/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 *
 * Command line around the loader of the emulator, load_rom() in saves.c, for
 * test_load.py. It loads the files in turn, as the emulator does when it
 * changes games, and prints a line for each:
 *
 *   loaded PAGES CRC        the game is loaded: its pages of 16k, and the
 *                           CRC-32 of these pages
 *   REASON, kept CRC        the file is refused, and the game before stays
 *
 *   load_driver FILE...
 */

#include <zlib.h>

#include "shared.h"
#include "saves.h"

/* What saves.c needs from the rest of the core */
cart_t cart;
t_sms sms;
void system_save_state( void *fd ) { (void)fd; }
void system_load_state( void *fd ) { (void)fd; }

static unsigned long checksum( void ) {
  return cart.rom ? crc32( 0, cart.rom, (uInt)cart.pages * 0x4000 ) : 0;
}

int main( int argc, char **argv ) {
  for ( int i = 1; i < argc; i++ ) {
    const char *reason = load_rom( argv[i] );
    if ( reason )
      printf( "%s, kept %08lx\n", reason, checksum() );
    else
      printf( "loaded %d %08lx\n", cart.pages, checksum() );
  }
  return 0;
}
