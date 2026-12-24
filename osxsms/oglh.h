//
//  oglh.h
//  
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#ifndef __OGLH_H__
#define __OGLH_H__

#define GL_DO_NOT_WARN_IF_MULTI_GL_VERSION_HEADERS_INCLUDED

#include <OpenGL/gl3.h>
#include <OpenGL/gl3ext.h>
#include "stdlib.h"


typedef struct oglh_program_s {
  GLuint program;
  GLuint *attribs;
  GLint *uniforms;
} oglh_program_t;


extern oglh_program_t *oglh_load_program(const char *vertex_shader_filename,
                                         const char *fragment_shader_filename,
                                         int nb_attribs,
                                         const char **attrib_names,
                                         int nb_uniforms,
                                         const char **uniform_names);

extern void oglh_unload_program(oglh_program_t *oglh_program);

#endif
