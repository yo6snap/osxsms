/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 *
 * Command line around fit.c for test_fit.py: the place of a picture of
 * 256 x 192 pixels in a view, whose width, height and hidden rows are the
 * arguments.
 */

#include <stdio.h>
#include <stdlib.h>

#include "fit.h"

int main( int argc, char **argv ) {
  if ( argc != 4 )
    return 2;
  fit_t fit = fit_picture( 256, 192, atoi( argv[1] ), atoi( argv[2] ), atoi( argv[3] ) );
  printf( "%d %d %d %d\n", fit.x, fit.y, fit.width, fit.height );
  return 0;
}
