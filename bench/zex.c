/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

/* Runs a CP/M program, ZEXDOC or ZEXALL, on the Z80 of the core alone: 64 KB of
 * RAM and the two calls of CP/M that these programs make. Nothing else of the
 * console is there.
 *
 * usage: zex <program.com>
 *
 * The lines that the program prints go to the standard output, as they come.
 * At the end, one line on the standard error counts the tests that passed and
 * those that failed.
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "z80.h"

static unsigned char ram[0x10000];
static int done, passed, failed, length;
static char line[256];

static void put( int c ) {
  if ( c == '\r' )
    return;
  if ( c == '\n' ) {
    line[length] = 0;
    if ( length ) {
      printf( "%s\n", line );
      fflush( stdout );
    }
    passed += strstr( line, "  OK" ) != NULL;
    failed += strstr( line, "ERROR" ) != NULL;
    length = 0;
    return;
  }
  if ( length < (int)sizeof( line ) - 1 )
    line[length++] = (char)c;
}

/* What the core asks of the console, the console being here 64 KB of RAM. */
void cpu_writemem16( int address, int data ) {
  ram[address & 0xFFFF] = (unsigned char)data;
}

int cpu_readport( int port ) {
  (void)port;
  return 0xFF;
}

/* Port 0 is a call to CP/M, port 1 the end of the program. */
void cpu_writeport( int port, int data ) {
  (void)data;
  if ( ( port & 0xFF ) == 1 ) {
    done = 1;
    return;
  }
  unsigned function = z80_get_reg( Z80_BC ) & 0xFF;
  unsigned address = z80_get_reg( Z80_DE ) & 0xFFFF;
  if ( function == 2 )
    put( address & 0xFF );
  else if ( function == 9 )
    for ( ; ram[address] != '$'; address = ( address + 1 ) & 0xFFFF )
      put( ram[address] );
}

int main( int argc, char **argv ) {
  if ( argc != 2 ) {
    fprintf( stderr, "usage: zex <program.com>\n" );
    return 2;
  }
  FILE *f = fopen( argv[1], "rb" );
  if ( !f ) {
    fprintf( stderr, "zex: cannot read %s\n", argv[1] );
    return 2;
  }
  size_t size = fread( ram + 0x100, 1, 0xE000, f );
  fclose( f );

  /* 0x0000: the end of the program. 0x0005: CP/M, which answers at 0xF000. */
  static const unsigned char boot[] = { 0xD3, 0x01, 0x18, 0xFC };  /* out (1),a; jr $-2 */
  static const unsigned char jump[] = { 0xC3, 0x00, 0xF0 };        /* jp 0xF000 */
  static const unsigned char bdos[] = { 0xD3, 0x00, 0xC9 };        /* out (0),a; ret */
  memcpy( ram, boot, sizeof( boot ) );
  memcpy( ram + 0x0005, jump, sizeof( jump ) );
  memcpy( ram + 0xF000, bdos, sizeof( bdos ) );
  for ( int i = 0; i < 8; i++ )
    cpu_readmap[i] = cpu_writemap[i] = ram + i * 0x2000;

  z80_reset( 0 );
  z80_set_pc( 0x100 );
  long long cycles = 0;
  while ( !done )
    cycles += z80_execute( 1000000 );
  put( '\n' );
  fprintf( stderr, "%s: %zu bytes, %d OK, %d ERROR, %.1f billion cycles\n",
           argv[1], size, passed, failed, cycles / 1e9 );
  return 0;
}
