/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 *
 * Reads a game straight from a zip archive, with the system's zlib.
 *
 * A zip file ends with a directory that describes every file it contains. The
 * reader trusts nothing in it: each offset and size is checked against the
 * archive before use, and the unpacked game against its checksum.
 *
 * Format: https://pkware.cachefly.net/webdocs/casestudies/APPNOTE.TXT
 */

#include <fcntl.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>
#include <zlib.h>

#include "zip.h"

/* End of central directory record */
#define END_SIGNATURE   0x06054b50
#define END_SIZE        22
#define MAX_COMMENT     0xffff

/* Central directory entry, one per file */
#define ENTRY_SIGNATURE 0x02014b50
#define ENTRY_SIZE      46

/* Local header, just before the data of each file */
#define LOCAL_SIGNATURE 0x04034b50
#define LOCAL_SIZE      30

#define FLAG_ENCRYPTED  0x0001
#define METHOD_STORED   0
#define METHOD_DEFLATED 8

/* Largest cartridge of the Sega mapper (256 pages of 16k), plus the optional
 * 512-byte header of some dumps. Also keeps a zip bomb from filling memory. */
#define MAX_ROM_SIZE    (0x400000 + 512)

/* zip fields are little-endian and not aligned */
static uint32_t u16( const uint8_t *p ) { return p[0] | (uint32_t)p[1] << 8; }
static uint32_t u32( const uint8_t *p ) { return u16( p ) | u16( p + 2 ) << 16; }

/* ************************************************************************* */
static const uint8_t *find_directory_end( const uint8_t *zip, size_t size ) {
  size_t back;

  /* The end record is followed by an optional comment: search backwards */
  for ( back = END_SIZE; back <= size && back <= END_SIZE + MAX_COMMENT; back++ ) {
    const uint8_t *end = zip + size - back;
    if ( u32( end ) == END_SIGNATURE && END_SIZE + u16( end + 20 ) <= back )
      return end;
  }
  return NULL;
}

/* ************************************************************************* */
static int is_rom( const char *name, size_t length ) {
  size_t base = length;
  while ( base > 0 && name[base - 1] != '/' )
    base--;

  /* macOS adds a hidden twin to the files it zips: __MACOSX/._game.sms */
  if ( length - base >= 2 && strncmp( name + base, "._", 2 ) == 0 )
    return 0;

  return length - base >= 4 && strncasecmp( name + length - 4, ".sms", 4 ) == 0;
}

/* ************************************************************************* */
static int unpack( const uint8_t *packed, uint32_t packed_size, uint32_t method,
                   uint8_t *rom, uint32_t rom_size ) {
  z_stream z;
  int status;

  if ( method == METHOD_STORED ) {
    if ( packed_size != rom_size )
      return 0;
    memcpy( rom, packed, rom_size );
    return 1;
  }

  memset( &z, 0, sizeof( z ) );
  z.next_in = (Bytef *)packed;
  z.avail_in = packed_size;
  z.next_out = rom;
  z.avail_out = rom_size;

  /* Negative window size: raw deflate data, without a zlib header */
  if ( inflateInit2( &z, -MAX_WBITS ) != Z_OK )
    return 0;
  status = inflate( &z, Z_FINISH );
  inflateEnd( &z );
  return status == Z_STREAM_END && z.total_out == rom_size;
}

/* ************************************************************************* */
static FILE *open_rom( const uint8_t *zip, size_t size, const char **error ) {
  const uint8_t *end, *entry, *local, *packed;
  uint32_t count, step, flags, method, crc, packed_size, rom_size, name_size;
  uint8_t *rom;
  FILE *f;

  *error = "not a zip file, or a damaged one";
  if ( (end = find_directory_end( zip, size )) == NULL )
    return NULL;

  /* Find the first game in the directory */
  if ( u32( end + 16 ) > (size_t)(end - zip) )
    return NULL;
  entry = zip + u32( end + 16 );
  for ( count = u16( end + 10 ); ; count-- ) {
    if ( count == 0 ) {
      *error = "no .sms file inside";
      return NULL;
    }
    if ( end - entry < ENTRY_SIZE || u32( entry ) != ENTRY_SIGNATURE )
      return NULL;
    name_size = u16( entry + 28 );
    if ( end - entry - ENTRY_SIZE < name_size )
      return NULL;
    if ( is_rom( (const char *)entry + ENTRY_SIZE, name_size ) )
      break;
    step = ENTRY_SIZE + name_size + u16( entry + 30 ) + u16( entry + 32 );
    if ( (size_t)(end - entry) < step )
      return NULL;
    entry += step;
  }
  flags = u16( entry + 8 );
  method = u16( entry + 10 );
  crc = u32( entry + 16 );
  packed_size = u32( entry + 20 );
  rom_size = u32( entry + 24 );

  if ( flags & FLAG_ENCRYPTED ) {
    *error = "the game is protected by a password";
    return NULL;
  }
  if ( method != METHOD_STORED && method != METHOD_DEFLATED ) {
    *error = "unsupported compression method";
    return NULL;
  }
  if ( rom_size == 0 || rom_size > MAX_ROM_SIZE ) {
    *error = "the .sms file does not have the size of a game";
    return NULL;
  }

  /* Find its data, after a header that repeats its name */
  if ( u32( entry + 42 ) > (size_t)(end - zip) )
    return NULL;
  local = zip + u32( entry + 42 );
  if ( end - local < LOCAL_SIZE || u32( local ) != LOCAL_SIGNATURE )
    return NULL;
  packed = local + LOCAL_SIZE;
  step = name_size + u16( local + 28 );
  if ( u16( local + 26 ) != name_size ||
       (size_t)(end - packed) < (size_t)step + packed_size ||
       memcmp( packed, entry + ENTRY_SIZE, name_size ) != 0 )
    return NULL;
  packed += step;

  /* Unpack it into a stream that owns its memory */
  if ( (rom = malloc( rom_size )) == NULL ) {
    *error = "not enough memory";
    return NULL;
  }
  if ( !unpack( packed, packed_size, method, rom, rom_size ) ||
       crc32( 0, rom, rom_size ) != crc ) {
    *error = "the game is damaged";
    free( rom );
    return NULL;
  }
  *error = "not enough memory";
  f = fmemopen( NULL, rom_size, "w+b" );
  if ( f != NULL &&
       (fwrite( rom, rom_size, 1, f ) != 1 || fseek( f, 0, SEEK_SET ) != 0) ) {
    fclose( f );
    f = NULL;
  }
  free( rom );
  return f;
}

/* ************************************************************************* */
FILE *zip_open_rom( const char *filename, const char **reason ) {
  struct stat info;
  FILE *f = NULL;
  int fd;

  *reason = "cannot read the file";
  if ( (fd = open( filename, O_RDONLY )) >= 0 ) {
    if ( fstat( fd, &info ) == 0 && S_ISREG( info.st_mode ) && info.st_size > 0 ) {
      size_t size = (size_t)info.st_size;
      void *zip = mmap( NULL, size, PROT_READ, MAP_PRIVATE, fd, 0 );
      if ( zip != MAP_FAILED ) {
        f = open_rom( zip, size, reason );
        munmap( zip, size );
      }
    }
    close( fd );
  }
  return f;
}
