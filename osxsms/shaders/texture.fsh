//
//  tex_shader.fsh
//  
//
//  Created by Olivier PARRA on 02/07/13.
//  SPDX-FileCopyrightText: 2013 Olivier Parra
//  SPDX-License-Identifier: MIT
//
#version 150

uniform sampler2D sampler;
in vec2 varying_texcoords;
out vec4 fragColor;

void main() {
  fragColor = texture(sampler, varying_texcoords);
}
