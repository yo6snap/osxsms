//
//  app.h
//  ProtoIOS
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#ifndef __APP_H__
#define __APP_H__

#include <stdlib.h>

#define APP_EXIT_STATUS_ERROR 1


extern void *app_malloc(size_t size);
extern void app_free(void *ptr);
extern void app_exit(int status);

#endif
