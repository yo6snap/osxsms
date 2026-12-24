/*
 * SPDX-FileCopyrightText: 1998-2003 Charles MacDonald
 * SPDX-FileCopyrightText: 2008, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS Plus 0.9.4a.
 */

#ifndef __RENDER_H__
#define __RENDER_H__


extern void render_init( void );
extern void render_reset( void );
extern void render_bg( int line );
extern void render_sprites( int line );
extern void render_line( int line );
extern void palette_sync( int index );
extern void pattern_sync( int index );

#endif
