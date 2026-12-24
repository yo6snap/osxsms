//
//  utils.c
//  ProtoIOS
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#include "utils.h"
#include "log.h"
#include "app.h"

#include <stdio.h>


/* ************************************************************************** */
static FILE *utils_open_file(const char *filename, size_t *size) {
  FILE *f;
  long pos;
  
  // check filename
  if (filename == NULL) {
    log_error("can't open file with NULL pointer name");
    app_exit(APP_EXIT_STATUS_ERROR);
  }
  
  // open file
  if ((f = fopen(filename, "rb")) == NULL) {
    log_error("can't open file: %s.", filename);
    app_exit(APP_EXIT_STATUS_ERROR);
  }
  
  // get file size
  if (fseek(f, 0, SEEK_END) != 0) {
    log_error("can't seek to end of file: %s.", filename);
    app_exit(APP_EXIT_STATUS_ERROR);
  }
  if ((pos = ftell(f)) < 0) {
    log_error("can't get offset of file: %s.", filename);
    app_exit(APP_EXIT_STATUS_ERROR);
  }
  if (fseek(f, 0, SEEK_SET) != 0) {
    log_error("can't seek to begin of file: %s.", filename);
    app_exit(APP_EXIT_STATUS_ERROR);
  }
  
  *size = (size_t)pos;
  return f;
}

/* ************************************************************************** */
static void utils_close_file(FILE *f, const char *filename) {
  if (fclose(f) != 0) {
    log_error("can't close file: %s.", filename);
    app_exit(APP_EXIT_STATUS_ERROR);
  }
}

/* ************************************************************************** */
char *utils_load_file_as_string(const char *filename) {
  char *contents;
  size_t size;
  FILE *f;
  
  // open file
  f = utils_open_file(filename, &size);
  
  // allocate memory and read file contents
  contents = app_malloc(size + 1);
  if (fread(contents, 1, size, f) != size) {
    log_error("can't read contents of file: %s.", filename);
    app_exit(APP_EXIT_STATUS_ERROR);
  }
  contents[size] = '\0';
  
  // close file
  utils_close_file(f, filename);
  
  // return file contents as string
  return contents;
}
