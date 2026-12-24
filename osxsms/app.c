//
//  app.c
//  ProtoIOS
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#include "app.h"
#include "log.h"

#include <string.h>


/* ************************************************************************** */
void *app_malloc(size_t size) {
  if (size > 0) {
    void *ptr = malloc(size);
    if (ptr == NULL) {
      log_error("Failed to allocate %zd bytes.", size);
      app_exit(APP_EXIT_STATUS_ERROR);
    }
    return ptr;
  } else {
    return NULL;
  }
}

/* ************************************************************************** */
void app_free(void *ptr) {
  if (ptr != NULL) {
    free(ptr);
  }
}

/* ************************************************************************** */
void app_exit(int status) {
  log_error("Exiting process with code %d.", status);
  exit(status);
}