//
//  log.m
//  ProtoIOS
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#include "log.h"

#include <stdio.h>
#include <stdlib.h>

#import <Foundation/Foundation.h>


/* ************************************************************************** */
static const char *get_file_basename(const char *filename) {
  const char *basename = strrchr(filename, '/');
  if (basename) {
    return basename + 1;
  } else {
    return filename;
  }
}

/* ************************************************************************** */
void log_generic(log_level_t level, const char *file, int line,
                 const char *fmt, ...) {
  char *prefix, *msg;
  
  /* build user message string */
  va_list va;
  va_start(va, fmt);
  vasprintf(&msg, fmt, va);
  if (msg == NULL) {
    NSLog(@"Not enough memory\n");
    exit(1);
  }
  va_end(va);

  /* create a message prefix according to log level */
  switch (level) {
    case LOG_LEVEL_INFO:
      prefix = "[INFO]";
      break;
    case LOG_LEVEL_ERROR:
      prefix = "[ERROR]";
      break;
    default:
      NSLog(@"Internal error. Unknown log level (%d)\n", level);
      exit(1);
  }
  
  /* log message */
  NSLog(@"%s:%d:%s%s", get_file_basename(file), line, prefix, msg);
  
  /* release memory */
  free(msg);
}