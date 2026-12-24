//
//  log.h
//  ProtoIOS
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#ifndef __LOG_H__
#define __LOG_H__

#define log_info(...) do { \
  log_generic(LOG_LEVEL_INFO, __FILE__, __LINE__, __VA_ARGS__); \
} while (0)

#define log_error(...) do { \
  log_generic(LOG_LEVEL_ERROR, __FILE__, __LINE__, __VA_ARGS__); \
} while (0)


typedef enum {
  LOG_LEVEL_INFO,
  LOG_LEVEL_ERROR
} log_level_t;


extern void log_generic(log_level_t level, const char *file, int line,
                        const char *fmt, ...);
#endif
