//
//  oglh.c
//  ProtoIOS
//
//  Created by Olivier PARRA on 25/06/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//

#include "oglh.h"

#include "log.h"
#include "app.h"
#include "utils.h"

#include <assert.h>
#include <string.h>


static void load_shader(GLuint *shader, GLenum type, const char *filename);
static void link_program(GLuint prog);


/* ************************************************************************** */
oglh_program_t *oglh_load_program(const char *vertex_shader_filename,
                                  const char *fragment_shader_filename,
                                  int nb_attribs,
                                  const char **attrib_names,
                                  int nb_uniforms,
                                  const char **uniform_names) {
  GLuint vertex_shader, fragment_shader;
  int i;
  
  /* allocate memory for program */
  oglh_program_t *oglh_program = app_malloc(sizeof(oglh_program_t));
  oglh_program->attribs = app_malloc(nb_attribs * sizeof(GLuint));
  oglh_program->uniforms = app_malloc(nb_uniforms * sizeof(GLint));
  
  /* create OpenGL program */
  oglh_program->program = glCreateProgram();
  
  /* load shaders */
  load_shader(&vertex_shader, GL_VERTEX_SHADER, vertex_shader_filename);
  load_shader(&fragment_shader, GL_FRAGMENT_SHADER, fragment_shader_filename);
  
  /* attach shaders to program */
  glAttachShader(oglh_program->program, vertex_shader);
  glAttachShader(oglh_program->program, fragment_shader);
  
  /* link program */
  link_program(oglh_program->program);
  
  /* get vertex attributes location */
  for (i = 0; i < nb_attribs; i++) {
    oglh_program->attribs[i] =
    glGetAttribLocation(oglh_program->program, attrib_names[i]);
    
    assert(oglh_program->attribs[i] != -1);
  }
  
  /* get uniform locations */
  for (i = 0; i < nb_uniforms; i++) {
    oglh_program->uniforms[i] =
    glGetUniformLocation(oglh_program->program, uniform_names[i]);
    
    assert(oglh_program->uniforms[i] != -1);
  }
  
  /* release shaders */
  if (vertex_shader) {
    glDetachShader(oglh_program->program, vertex_shader);
    glDeleteShader(vertex_shader);
  }
  if (fragment_shader) {
    glDetachShader(oglh_program->program, fragment_shader);
    glDeleteShader(fragment_shader);
  }
  
  return oglh_program;
}

/* ************************************************************************** */
void oglh_unload_program(oglh_program_t *oglh_program) {
  if (oglh_program) {
    app_free(oglh_program->attribs);
    app_free(oglh_program->uniforms);
    
    glDeleteProgram(oglh_program->program);
    app_free(oglh_program);
  }
}

/* ************************************************************************** */
static void load_shader(GLuint *shader, GLenum type, const char *filename) {
  GLint status;
  const GLchar *source;
  GLint log_size;

  /* load source file into memory */
  log_info("Loading shader %s.", filename);
  source = (GLchar *)utils_load_file_as_string(filename);

  /* create shader */
  *shader = glCreateShader(type);
  glShaderSource(*shader, 1, &source, NULL);
  glCompileShader(*shader);

  /* get compile log */
  glGetShaderiv(*shader, GL_INFO_LOG_LENGTH, &log_size);
  if (log_size > 0) {
    GLchar *log = app_malloc(log_size);
    glGetShaderInfoLog(*shader, log_size, &log_size, log);
    log_info("Shader compile log:\n%s", log);
    app_free(log);
  }
  
  /* get shader status */
  glGetShaderiv(*shader, GL_COMPILE_STATUS, &status);
  if (status == 0) {
    log_error("An error occured when compiling shader.");
    app_exit(APP_EXIT_STATUS_ERROR);
  }
}

/* ************************************************************************** */
static void link_program(GLuint program) {
  GLint status;
  GLint log_size;
  
  /* link OpenGL program */
  glLinkProgram(program);
  
  /* get link log */
  glGetProgramiv(program, GL_INFO_LOG_LENGTH, &log_size);
  if (log_size > 0) {
    GLchar *log = app_malloc(log_size);
    glGetProgramInfoLog(program, log_size, &log_size, log);
    log_info("OpenGL program link log:\n%s", log);
    app_free(log);
  }
  
  /* get link status */
  glGetProgramiv(program, GL_LINK_STATUS, &status);
  if (status == 0) {
    log_error("An error occured when linking OpenGL program.");
    app_exit(APP_EXIT_STATUS_ERROR);
  }
}
