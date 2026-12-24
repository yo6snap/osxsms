/*
 * SPDX-FileCopyrightText: 2026 Olivier Parra
 * SPDX-FileContributor: Claude (Anthropic)
 * SPDX-License-Identifier: MIT
 */

#ifndef __ZIP_H__
#define __ZIP_H__

#include <stdio.h>

/* Opens the game stored in a zip archive: the first .sms file it contains.
 * Returns a stream over the unpacked game, to be closed with fclose(), or NULL
 * and the reason why it cannot. Nothing is written to disk. */
extern FILE *zip_open_rom( const char *filename, const char **reason );

#endif
