#!/usr/bin/env python3
"""Render the environment prop atlas (8 designs x 4 variants) at 96 px.

The cave floor and walls are rendered 3D now; the props were still 32 px pixel
art scaled up. This renders bone piles, lava cracks, egg clutches, glow motes,
boulders, coral, kelp and crystal clusters at the same cell size as the floor.

    blender -b --factory-startup --python tools/doomgen/build_props.py -- \
        --out /tmp/opencode/props --size 96 --samples 24

Output: <out>/p_{design}_{variant}.png with alpha.
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="/tmp/opencode/props")
    p.add_argument("--size", type=int, default=96)
    p.add_argument("--samples", type=int, default=24)
    return p.parse_args(argv)


def material(name, color, rough=0.6, emit=None, strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if emit is not None:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def sphere(name, loc, scale, mat, seg=20, rings=12):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def cyl(name, loc, radius, depth, mat, rot=(0, 0, 0), verts=12):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def cone(name, loc, r1, r2, depth, mat, rot=(0, 0, 0), verts=10):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    o = bpy.context.object
    o.name = name
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def box(name, loc, scale, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    o.data.materials.append(mat)
    return o


# ---------------------------------------------------------------- designs

def prop_bones(rng):
    bone = material("bone", (0.62, 0.60, 0.52), 0.55)
    cyl("spine", (0, 0, 5), 3.0, 62, bone, rot=(0, math.pi / 2, 0))
    for i in range(5):
        x = -24 + i * 12
        for side in (1, -1):
            cyl(f"rib", (x, side * 10, 6), 2.6, 22, bone,
                rot=(math.radians(70 * side), 0, math.radians(18 * side)))


def prop_lava(rng):
    hot = material("hot", (0.9, 0.25, 0.05), 0.4, emit=(1.0, 0.35, 0.06), strength=7.0)
    rock = material("char", (0.05, 0.03, 0.025), 0.8)
    for i in range(5):
        box(f"crack", (i * 9 - 18, math.sin(i) * 8, 2), (9, 24, 3), hot,
            rot=(0, 0, math.radians(i * 17)))
    for i in range(4):
        box(f"char", (i * 14 - 20, math.cos(i) * 12, 3), (12, 10, 4), rock,
            rot=(0, 0, math.radians(i * 31)))


def prop_eggs(rng):
    egg = material("egg", (0.42, 0.55, 0.42), 0.45, emit=(0.18, 0.35, 0.18), strength=0.9)
    for i in range(7):
        a = i * 1.9
        r = 6 + 11 * abs(math.sin(i * 1.3))
        sphere(f"egg", (math.cos(a) * r, math.sin(a) * r, 7 + 2 * math.sin(i)),
               (6.5, 6.5, 8.0), egg, 14, 10)


def prop_glow(rng):
    g = material("glow", (0, 0, 0), 0.2, emit=(0.55, 0.95, 0.85), strength=12.0)
    sphere("mote", (0, 0, 12), (7, 7, 7), g, 16, 10)


def prop_rock(rng):
    rock = material("rock", (0.16, 0.20, 0.21), 0.72)
    for i in range(3):
        sphere(f"boulder", (i * 12 - 12 + rng * 4, rng * 6 - 3, 8 + i * 2),
               (12 + i * 3, 10 + i * 2, 9 + i * 2), rock, 16, 10)


def prop_coral(rng):
    coral = material("coral", (0.55, 0.16, 0.30), 0.5, emit=(0.30, 0.06, 0.14), strength=0.6)
    cyl("trunk", (0, 0, 6), 3.5, 18, coral)
    for i in range(6):
        a = i * 1.05
        cyl(f"branch", (math.cos(a) * 8, math.sin(a) * 8, 20), 2.2, 24, coral,
            rot=(math.radians(28 * math.sin(a)), math.radians(28 * math.cos(a)), 0))


def prop_kelp(rng):
    kelp = material("kelp", (0.10, 0.30, 0.12), 0.6, emit=(0.03, 0.12, 0.04), strength=0.3)
    for i in range(4):
        h = 40 + i * 9
        for j in range(3):
            box(f"blade", (i * 8 - 12, j * 4 - 4, h * 0.5 + j * 8), (5, 2, h * 0.6), kelp,
                rot=(0, math.radians(6 * math.sin(j + i)), 0))


def prop_crystal(rng):
    crystal = material("crystal", (0.16, 0.42, 0.50), 0.25,
                       emit=(0.18, 0.55, 0.65), strength=1.1)
    for i in range(5):
        a = i * 1.3
        r = 4 + 6 * abs(math.sin(i))
        cone(f"shard", (math.cos(a) * r, math.sin(a) * r, 10 + i * 3),
             6.0, 0.5, 22 + i * 6, crystal,
             rot=(math.radians(10 * math.sin(a)), math.radians(10 * math.cos(a)), 0),
             verts=6)


DESIGNS = [prop_bones, prop_lava, prop_eggs, prop_glow,
           prop_rock, prop_coral, prop_kelp, prop_crystal]


def setup(size, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.02, 0.05, 0.06, 1.0)
    bg.inputs["Strength"].default_value = 1.0

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = size * 0.68
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0, -60, 60)
    cam.rotation_euler = (math.radians(45), 0, 0)
    scene.camera = cam

    key = bpy.data.lights.new("key", type="AREA")
    key.energy = 2200.0
    key.size = 80.0
    key.color = (0.72, 0.90, 1.0)
    ko = bpy.data.objects.new("key", key)
    bpy.context.collection.objects.link(ko)
    ko.location = (-50, -70, 80)
    ko.rotation_euler = (Vector((0, 0, 20)) - ko.location).to_track_quat("-Z", "Y").to_euler()

    warm = bpy.data.lights.new("warm", type="AREA")
    warm.energy = 600.0
    warm.size = 60.0
    warm.color = (1.0, 0.72, 0.45)
    wo = bpy.data.objects.new("warm", warm)
    bpy.context.collection.objects.link(wo)
    wo.location = (55, -30, 40)
    wo.rotation_euler = (Vector((0, 0, 20)) - wo.location).to_track_quat("-Z", "Y").to_euler()
    return scene


def main():
    args = parse_args()
    os.makedirs(args.out, exist_ok=True)
    scene = setup(args.size, args.samples)

    for variant in range(4):
        for i, design in enumerate(DESIGNS):
            for o in list(bpy.data.objects):
                if o.type in {"MESH", "CURVE"}:
                    bpy.data.objects.remove(o, do_unlink=True)
            design(variant)
            # Rotate the whole prop per variant so repeats do not look identical.
            for o in bpy.data.objects:
                if o.type == "MESH":
                    o.rotation_euler.z += math.radians(90 * variant + 12 * i)
            scene.render.filepath = os.path.join(args.out, f"p_{i}_{variant}.png")
            bpy.ops.render.render(write_still=True)
    print("PROPS_DONE", args.out)


if __name__ == "__main__":
    main()
