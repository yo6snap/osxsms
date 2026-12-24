/*
 * SPDX-FileCopyrightText: 2002 Gregory Montoir
 * SPDX-FileCopyrightText: 2008, 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * From SMS+SDL 0.9.4a-r7.1, the SDL version of SMS Plus.
 */

#ifndef __SAVES_H__
#define __SAVES_H__

/* Loads a game: a .sms file, or the first .sms file of a .zip file. Returns
 * NULL, or the reason why it cannot, and then the game loaded before stays.
 * After a new game, the core must be set up again with system_init(). */
extern const char *load_rom( const char *filename );
extern int save_state( const char * );
extern int load_state( const char * );

#endif
