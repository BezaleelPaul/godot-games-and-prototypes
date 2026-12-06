#!/usr/bin/env python3
"""Render a 48 px cave tileset with real 3D relief.

The game's autotile scheme needs one tile per neighbour mask: 16 masks for
floors (bit = wall on that side) and 16 for walls (bit = floor on that side),
times a few variants. The old pack drew the lit "ledge" on each wall-facing
side by hand at 16 px; this renders it as actual raised geometry lit from
above, so the ledge survives at 48 px with real shading.

    blender -b --factory-startup --python tools/doomgen/build_tiles.py -- \
        --out /tmp/opencode/tiles --size 48 --variants 4 --samples 24

Output: <out>/f_m{00..15}_v{0..N}.png and w_m....png
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

SIDES = {1: (0, 1), 2: (1, 0), 4: (0, -1), 8: (-1, 0)}


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="/tmp/opencode/tiles")
    p.add_argument("--size", type=int, default=48)
    p.add_argument("--variants", type=int, default=4)
    p.add_argument("--samples", type=int, default=24)
    return p.parse_args(argv)


def rock_material(name, base, rough, bump, seed):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base, 1.0)
    bsdf.inputs["Roughness"].default_value = rough

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 9.0
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.62
    if "W" in noise.inputs:
        noise.inputs["W"].default_value = float(seed) * 3.7

    bmp = nt.nodes.new("ShaderNodeBump")
    bmp.inputs["Strength"].default_value = bump
    bmp.inputs["Distance"].default_value = 0.06
    nt.links.new(noise.outputs["Fac"], bmp.inputs["Height"])
    nt.links.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])

    # Fracture lines first: distance-to-edge on a Voronoi gives the dark
    # seams that read as cracked rock at 48 px.
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 6.0
    if "W" in vor.inputs:
        vor.inputs["W"].default_value = float(seed) * 2.3
    crack = nt.nodes.new("ShaderNodeValToRGB")
    crack.color_ramp.elements[0].position = 0.0
    crack.color_ramp.elements[0].color = (*(c * 0.18 for c in base), 1.0)
    crack.color_ramp.elements[1].position = 0.10
    crack.color_ramp.elements[1].color = (*base, 1.0)
    nt.links.new(vor.outputs["Distance"], crack.inputs["Fac"])

    # Then grain: a second ramp on the noise, multiplied in by the bump only.
    grain = nt.nodes.new("ShaderNodeValToRGB")
    dark = tuple(c * 0.72 for c in base)
    light = tuple(min(1.0, c * 1.9 + 0.04) for c in base)
    grain.color_ramp.elements[0].color = (*dark, 1.0)
    grain.color_ramp.elements[1].color = (*light, 1.0)
    nt.links.new(noise.outputs["Fac"], grain.inputs["Fac"])

    # Mix crack over grain without ShaderNodeMix: use a MixRGB-free Blend.
    mix = nt.nodes.new("ShaderNodeMixRGB") if hasattr(bpy.types, "ShaderNodeMixRGB") else None
    if mix is not None:
        mix.blend_type = "MULTIPLY"
        mix.inputs[0].default_value = 0.55
        nt.links.new(grain.outputs["Color"], mix.inputs[1])
        nt.links.new(crack.outputs["Color"], mix.inputs[2])
        nt.links.new(mix.outputs[0], bsdf.inputs["Base Color"])
    else:
        nt.links.new(crack.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def setup_scene(size, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.02, 0.05, 0.06, 1.0)
    bg.inputs["Strength"].default_value = 1.4

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = size
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0, 0, 200)
    cam.rotation_euler = (0, 0, 0)
    scene.camera = cam

    light_data = bpy.data.lights.new("key", type="AREA")
    light_data.energy = 2600.0
    light_data.size = 70.0
    light_data.color = (0.75, 0.92, 1.0)
    light = bpy.data.objects.new("key", light_data)
    bpy.context.collection.objects.link(light)
    light.location = (-20, -26, 60)
    light.rotation_euler = (Vector((0, 0, 0)) - light.location).to_track_quat("-Z", "Y").to_euler()

    rim_data = bpy.data.lights.new("rim", type="AREA")
    rim_data.energy = 700.0
    rim_data.size = 50.0
    rim_data.color = (0.35, 0.85, 0.95)
    rim = bpy.data.objects.new("rim", rim_data)
    bpy.context.collection.objects.link(rim)
    rim.location = (26, 22, 30)
    rim.rotation_euler = (Vector((0, 0, 0)) - rim.location).to_track_quat("-Z", "Y").to_euler()
    return scene


def clear_geo():
    for obj in list(bpy.data.objects):
        if obj.type in {"MESH", "CURVE"}:
            bpy.data.objects.remove(obj, do_unlink=True)


def add_box(name, loc, scale, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    return obj


def floor_tile(mask, variant, size, floor_mat, ledge_mat):
    """A floor slab with a raised, lit ledge on every side that touches rock."""
    add_box("floor", (0, 0, 0), (size * 1.8, size * 1.8, 2.0), floor_mat)
    for bit, (dx, dy) in SIDES.items():
        if not (mask & bit):
            continue
        # Raised lip hugging that edge: its lit top face is the ledge line.
        lx = dx * (size * 0.5 - 3.0)
        ly = dy * (size * 0.5 - 3.0)
        h = 2.2 + 0.3 * variant
        # Overlap the ends so perpendicular ledges meet without a corner gap.
        if dy != 0:
            dims = (size + 5.0, 5.0, h)
        else:
            dims = (5.0, size + 5.0, h)
        add_box(f"lip_{bit}", (lx, ly, 1.0 + h * 0.5), dims, ledge_mat)
    # Stones and grit so the floor is not a clean slab.
    for i in range(6):
        a = (i * 2.1 + variant * 0.9)
        r = 8.0 + 10.0 * math.sin(i * 1.7 + variant)
        s = 3.0 + 3.4 * abs(math.sin(i * 2.3 + mask))
        add_box(f"rub_{i}", (math.cos(a) * r, math.sin(a) * r, 1.0 + s * 0.35),
                (s, s * 0.85, s * 0.7), floor_mat)


def wall_tile(mask, variant, size, wall_mat):
    """Solid rock. The floor-facing sides get a darker rim for depth."""
    add_box("wall", (0, 0, 0), (size * 1.8, size * 1.8, 8.0), wall_mat)
    for bit in (1, 2, 4, 8):
        if not (mask & bit):
            continue
        dx, dy = SIDES[bit]
        add_box(f"rim_{bit}", (dx * (size * 0.5 - 1.5), dy * (size * 0.5 - 1.5), 4.0),
                (size, 3.0, 1.2), wall_mat)


def main():
    args = parse_args()
    os.makedirs(args.out, exist_ok=True)
    scene = setup_scene(args.size, args.samples)
    size = float(args.size)

    for mask in range(16):
        for variant in range(args.variants):
            floor_mat = rock_material(f"floor_{mask}_{variant}", (0.075, 0.175, 0.195), 0.72, 0.55, mask * 31 + variant)
            ledge_mat = rock_material(f"ledge_{mask}_{variant}", (0.180, 0.430, 0.460), 0.42, 0.30, mask * 17 + variant + 5)
            wall_mat = rock_material(f"wall_{mask}_{variant}", (0.030, 0.080, 0.095), 0.78, 0.60, mask * 23 + variant + 11)

            clear_geo()
            floor_tile(mask, variant, size, floor_mat, ledge_mat)
            scene.render.filepath = os.path.join(args.out, f"f_m{mask:02d}_v{variant}.png")
            bpy.ops.render.render(write_still=True)

            clear_geo()
            wall_tile(mask, variant, size, wall_mat)
            scene.render.filepath = os.path.join(args.out, f"w_m{mask:02d}_v{variant}.png")
            bpy.ops.render.render(write_still=True)

    print("TILES_DONE", args.out)


if __name__ == "__main__":
    main()
