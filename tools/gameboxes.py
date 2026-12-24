# SPDX-FileCopyrightText: 2021 Olivier Parra
# SPDX-FileContributor: Claude (Anthropic)
# SPDX-License-Identifier: MIT
"""Makes the two boxes of the shelf, in Blender. Run it from the Scripting tab of
a saved file, with a cover for each box next to it: back, spine and front, laid
flat. Then export each box as OBJ, with Y up, to Shelf/Assets: fat.obj is the box
of a cartridge, slim.obj the one of a card.
"""

import bpy
import mathutils
from enum import Enum
import os


class GameBox(Enum):
    sega_master_system_cartridge = "SMS_cartridge"
    sega_master_system_card = "SMS_card"
    

def create_game_box(obj_name, game_box, image_path, chamfers_width=0.004, chamfers_lod=8, is_smooth=True):
    box_size = {
        # https://www.smspower.org/forums/11261-MasterSystemBoxCaseInlayDimensions
        GameBox.sega_master_system_cartridge: mathutils.Vector((0.026, 0.129, 0.178)),
        GameBox.sega_master_system_card:      mathutils.Vector((0.013, 0.129, 0.178)),
    }
    
    cube_vertices = [
        mathutils.Vector((-0.5,  0.5, -0.5)),  # 0      4________5
        mathutils.Vector(( 0.5,  0.5, -0.5)),  # 1     /|       /|
        mathutils.Vector(( 0.5, -0.5, -0.5)),  # 2    / |      / |
        mathutils.Vector((-0.5, -0.5, -0.5)),  # 3   7--------6  |
        mathutils.Vector((-0.5,  0.5,  0.5)),  # 4   |  0_____|__1
        mathutils.Vector(( 0.5,  0.5,  0.5)),  # 5   | /      | /
        mathutils.Vector(( 0.5, -0.5,  0.5)),  # 6   |/       |/
        mathutils.Vector((-0.5, -0.5,  0.5)),  # 7   3--------2
    ]

    faces = [
        [4, 0, 3, 7], # Inlay Back
        [7, 3, 2, 6], # Inlay Spine
        [6, 2, 1, 5], # Inlay Front
#        [0, 1, 2, 3], # Box Bottom (unused)
#        [0, 4, 5, 1], # Box Back Spine (unused)
#        [4, 7, 6, 5], # Box Top (unused)
    ]

    # Mesh
    vertices = [[v.x, v.y, v.z] for v in map(lambda v: v * box_size[game_box], cube_vertices)]
    mesh = bpy.data.meshes.new(obj_name + "-mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.validate()
    mesh.update()

    if is_smooth == True:
        for face in mesh.polygons:
            face.use_smooth = True

    obj = bpy.data.objects.new(obj_name, mesh)

    # Texture coordinates
    box_spine = box_size[game_box].x
    box_width = box_size[game_box].y
    inlay_witdh = (2.0 * box_width) + box_spine
    spine_u_half_size = (box_spine / inlay_witdh) / 2.0
    u_1 = 0.5 - spine_u_half_size 
    u_2 = 0.5 + spine_u_half_size
    uv_coords = [
        (0.0,  1.0),  (0.0, 0.0),  (u_1, 0.0), (u_1,  1.0),
        (u_1,  1.0),  (u_1, 0.0),  (u_2, 0.0), (u_2,  1.0),
        (u_2,  1.0),  (u_2, 0.0),  (1.0, 0.0), (1.0,  1.0),
        (0.0,  0.0),  (0.0, 0.0),  (0.0, 0.0), (0.0,  0.0),
        (0.0,  0.0),  (0.0, 0.0),  (0.0, 0.0), (0.0,  0.0),
        (0.0,  0.0),  (0.0, 0.0),  (0.0, 0.0), (0.0,  0.0),
    ]
    uv = obj.data.uv_layers.new(name=obj_name + '-uv')
    for loop in obj.data.loops:
        uv.data[loop.index].uv = uv_coords[loop.index]

    # Material
    mat = bpy.data.materials.new(obj_name + '-material')
    mat.use_nodes = True
    nodes = mat.node_tree.nodes 
    node = nodes.new('ShaderNodeTexImage')
    node.name = obj_name + ' Texture Image'
    node.image = bpy.data.images.load(image_path)
    node.location = -280, 260
    mat.node_tree.links.new(node.outputs['Color'], nodes['Principled BSDF'].inputs['Base Color'])
    obj.data.materials.append(mat)

    # Bevel Modifier
    mod = obj.modifiers.new(type="BEVEL", name=obj_name + "-bevel")
    mod.segments = chamfers_lod
    mod.width = chamfers_width

    bpy.context.collection.objects.link(obj)


def create_game_box_model(game_box, image_filename):
    create_game_box(game_box.value, game_box, os.path.join(bpy.path.abspath("//"), image_filename))
    

create_game_box_model(GameBox.sega_master_system_cartridge, "fat.png")
create_game_box_model(GameBox.sega_master_system_card, "slim.png")
