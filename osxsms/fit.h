/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

#ifndef FIT_H
#define FIT_H

/* The place of a picture in a view, in pixels of the display, from the bottom
 * left corner, like OpenGL */
typedef struct {
  int x, y, width, height;
} fit_t;

/* The largest whole multiple of the picture that fits, so that all its pixels
 * have the same size. It is in the middle of the view, or lower when it would
 * go behind the camera of a MacBook, which hides the top rows of the screen. */
extern fit_t fit_picture( int width, int height, int view_width, int view_height, int hidden_rows );

#endif
