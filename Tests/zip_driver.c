/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 *
 * Command line around zip.c for test_zip.py. It includes the source file to
 * reach the parser itself, and hands it buffers of the exact size, so that the
 * address sanitizer catches any read outside the archive.
 *
 *   zip_driver open FILE           checksum of the game, as the emulator reads it
 *   zip_driver truncate FILE       every shorter version of the archive
 *   zip_driver corrupt FILE COUNT  COUNT versions with random bytes changed
 */

#include "../osxsms/emu/host/zip.c"

static uint8_t *read_all( FILE *f, size_t *size ) {
  uint8_t *data;
  fseek( f, 0, SEEK_END );
  *size = (size_t)ftell( f );
  fseek( f, 0, SEEK_SET );
  data = malloc( *size ? *size : 1 );
  if ( data == NULL || fread( data, 1, *size, f ) != *size )
    exit( 2 );
  fclose( f );
  return data;
}

/* Checksum of the game found in a copy of the archive, or 0 */
static unsigned long try_open( const uint8_t *zip, size_t size ) {
  const char *error;
  uint8_t *copy = malloc( size ? size : 1 ), *rom;
  size_t rom_size;
  unsigned long crc = 0;
  FILE *f;
  memcpy( copy, zip, size );
  if ( (f = open_rom( copy, size, &error )) != NULL ) {
    rom = read_all( f, &rom_size );
    crc = crc32( 0, rom, (uInt)rom_size );
    free( rom );
  }
  free( copy );
  return crc;
}

int main( int argc, char **argv ) {
  size_t size, n, k;
  uint8_t *data, *bad;
  unsigned long good;
  long opened = 0, wrong = 0;
  FILE *f;

  if ( argc < 3 )
    return 2;
  if ( strcmp( argv[1], "open" ) == 0 ) {
    const char *reason;
    if ( (f = zip_open_rom( argv[2], &reason )) == NULL ) {
      fprintf( stderr, "%s: %s\n", argv[2], reason );
      return 1;
    }
    data = read_all( f, &size );
    printf( "%08lx %zu\n", crc32( 0, data, (uInt)size ), size );
    free( data );
    return 0;
  }

  if ( (f = fopen( argv[2], "rb" )) == NULL )
    return 2;
  data = read_all( f, &size );
  good = try_open( data, size );
  if ( strcmp( argv[1], "truncate" ) == 0 ) {
    for ( n = 0; n < size; n++ )
      opened += try_open( data, n ) != 0;
  } else {
    srandom( 1 );
    for ( n = 0; n < (size_t)atol( argv[3] ); n++ ) {
      unsigned long crc;
      bad = malloc( size );
      memcpy( bad, data, size );
      for ( k = 1 + random() % 4; k > 0; k-- )
        bad[random() % size] = (uint8_t)random();
      crc = try_open( bad, size );
      opened += crc != 0;
      wrong += crc != 0 && crc != good;
      free( bad );
    }
  }
  printf( "opened %ld, wrong %ld\n", opened, wrong );
  free( data );
  return good == 0;
}
