/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

#include "fit.h"

fit_t fit_picture( int width, int height, int view_width, int view_height, int hidden_rows ) {
  int across = view_width / width;
  int down = ( view_height - hidden_rows ) / height;
  int times = across < down ? across : down;
  if ( times < 1 )  /* a view without a size yet */
    times = 1;

  fit_t fit;
  fit.width = width * times;
  fit.height = height * times;
  fit.x = ( view_width - fit.width ) / 2;
  int above = ( view_height - fit.height ) / 2;
  if ( above < hidden_rows )
    above = hidden_rows;
  fit.y = view_height - above - fit.height;
  return fit;
}
