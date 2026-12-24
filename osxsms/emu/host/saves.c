/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2002-2003 Gregory Montoir
 * SPDX-FileCopyrightText: 2008-2013, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS+SDL 0.9.4a-r7.1, the SDL version of SMS Plus. Its notice:
 */

/*
    Copyright (c) 2002, 2003 Gregory Montoir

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

#include <fcntl.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>

#include "shared.h"
#include "zip.h"


/* ************************************************************************* */
static int has_extension( const char *filename, const char *extension ) {
  const char *dot = strrchr( filename, '.' );
  return dot != NULL && strcasecmp( dot, extension ) == 0;
}

/* ************************************************************************* */
/* Opens a file that is not a folder, nor anything else than a file. */
static FILE *open_file( const char *filename, const char **reason ) {
  struct stat info;
  FILE *f;
  int fd;

  *reason = "cannot read the file";
  if ( (fd = open( filename, O_RDONLY )) < 0 )
    return NULL;
  if ( fstat( fd, &info ) != 0 || !S_ISREG( info.st_mode ) ||
       (f = fdopen( fd, "rb" )) == NULL ) {
    close( fd );
    return NULL;
  }
  return f;
}

/* ************************************************************************* */
static const char *read_rom( FILE *f ) {
  unsigned char *rom;
  long size, header = 0;

  /* Seek to end of file, and get size */
  if ( fseek( f, 0, SEEK_END ) != 0 || (size = ftell( f )) < 0 )
    return "cannot read the file";

  /* Take care of image header, if present */
  if ( (size / 512) & 1 ) {
    size -= 512;
    header = 512;
  }

  /* Don't load games smaller than 32k, nor bigger than 256 pages of 16k */
  if ( size < 0x8000 || size > 0x400000 )
    return "the file does not have the size of a game";

  /* Load ROM, without touching the game loaded before */
  if ( (rom = (unsigned char *)malloc( size )) == NULL )
    return "not enough memory";
  if ( fseek( f, header, SEEK_SET ) != 0 || fread( rom, size, 1, f ) != 1 ) {
    free( rom );
    return "cannot read the file";
  }

  /* It takes the place of the game loaded before */
  free( cart.rom );
  cart.rom = rom;
  cart.pages = (int)(size / 0x4000);
  return NULL;
}

/* ************************************************************************* */
const char *load_rom( const char *filename ) {
  const char *reason;
  FILE * f;

  if ( has_extension( filename, ".gg" ) )
    return "it is a game for the Game Gear, another console";
  if ( has_extension( filename, ".zip" ) )
    f = zip_open_rom( filename, &reason );
  else
    f = open_file( filename, &reason );
  if ( f == NULL )
    return reason;

  reason = read_rom( f );
  fclose( f );
  return reason;
}

/* ************************************************************************* */
int load_state( const char *filename ) {
  FILE *f;
  if ( (f = fopen( filename, "rb" )) == NULL )
    return 0;
  system_load_state( f );
  fclose( f );
  return 1;
}

/* ************************************************************************* */
int save_state( const char *filename ) {
  FILE *f;
  if ( (f = fopen( filename, "wb" )) == NULL )
    return 0;
  system_save_state( f );
  fclose( f );
  return 1;
}
