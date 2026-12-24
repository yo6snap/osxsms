//
//  tex_shader.vsh
//  
//
//  Created by Olivier PARRA on 02/07/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//
#version 150

in vec4 position;
in vec2 texcoords;
uniform mat4 matrix;
out vec2 varying_texcoords;

void main() {
  varying_texcoords = texcoords;
  gl_Position = matrix * position;
}
