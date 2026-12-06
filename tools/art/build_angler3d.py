#!/usr/bin/env python3
"""Build and export the 3D angler used in the trench slice.

    blender -b --factory-startup --python tools/art/build_angler3d.py -- \
        --out abyssal_frontier/assets/models/angler3d.glb

Bow at +Y in Blender, so the model faces Godot -Z. The jaw, tail and lure are
separate nodes (empties) so GDScript can animate them without a skeleton.
"""
import argparse
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402


def args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="abyssal_frontier/assets/models/angler3d.glb")
    return p.parse_args(argv)


def empty(name, loc):
    o = bpy.data.objects.new(name, None)
    o.location = loc
    bpy.context.collection.objects.link(o)
    return o


def parent_to(child, parent):
    child.parent = parent
    child.matrix_parent_inverse = parent.matrix_world.inverted()


def build():
    K.new_scene(256, 256, 8, seed=2)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)

    hide = K.mat_base("angler_hide", (0.030, 0.048, 0.050), 0.48, metal=0.05)
    fin = K.mat_emit("angler_fin", (0.05, 0.22, 0.24), 0.55)
    bone = K.mat_base("angler_bone", (0.62, 0.60, 0.54), 0.42)
    lure = K.mat_emit("angler_lure", (0.45, 0.95, 1.0), 6.0)
    eye = K.mat_emit("angler_eye", (1.0, 0.45, 0.22), 4.0)

    # Body and head.
    K.sphere("body", (0, -0.15, 0), (0.66, 1.45, 0.72), hide, seg=20, rings=12)
    K.sphere("head", (0, 1.15, 0.04), (0.86, 0.86, 0.80), hide, seg=22, rings=14)
    K.sphere("brow", (0, 1.45, 0.30), (0.70, 0.45, 0.42), hide, seg=18, rings=10)

    # Jaw on a hinge empty so it can open.
    jaw = empty("Jaw", (0, 1.25, -0.10))
    jaw_mesh = K.sphere("jaw_mesh", (0, 1.62, -0.42), (0.62, 0.58, 0.34), hide,
                        seg=18, rings=10)
    parent_to(jaw_mesh, jaw)
    for i in range(5):
        t = K.cone(f"tooth{i}", (-0.38 + i * 0.19, 1.92, -0.30),
                   0.05, 0.008, 0.20, bone, rot=(math.radians(90), 0, 0), verts=6)
        parent_to(t, jaw)

    # Eyes.
    for sx in (-1, 1):
        K.sphere(f"eye{sx}", (0.46 * sx, 1.62, 0.52), (0.11, 0.11, 0.11), eye,
                 seg=12, rings=6)

    # Lure stalk curving forward, tipped with an emissive bulb.
    pts = [(0.0, 1.85, 0.62), (0.05, 2.35, 0.72), (0.0, 2.62, 0.35)]
    for i in range(len(pts) - 1):
        a = pts[i]
        b = pts[i + 1]
        mid = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
        length = math.dist(a, b)
        c = K.cyl(f"stalk{i}", mid, 0.035, length, hide, verts=8)
        c.rotation_euler = (math.atan2(b[1] - a[1], b[2] - a[2]) - math.pi / 2,
                            0.0, 0.0)
    lure_node = empty("Lure", (0.0, 2.70, 0.30))
    bulb = K.sphere("lure_bulb", (0.0, 2.70, 0.30), (0.18, 0.18, 0.18), lure,
                    seg=16, rings=8)
    parent_to(bulb, lure_node)

    # Fins.
    for sx in (-1, 1):
        K.cube(f"fin_side{sx}", (0.62 * sx, -0.35, 0.0), (0.42, 0.62, 0.035),
               fin, rot=(0.0, 0.0, 0.32 * sx), bevel=0.01)
    K.cube("fin_dorsal", (0.0, -0.25, 0.62), (0.035, 0.62, 0.42), fin,
           rot=(0.0, 0.0, 0.0), bevel=0.01)
    # Tail on a sway empty.
    tail = empty("Tail", (0.0, -1.20, 0.0))
    tail_fin = K.cube("tail_fin", (0.0, -1.95, 0.0), (0.04, 0.62, 0.58), fin,
                      rot=(0.0, 0.0, 0.0), bevel=0.01)
    parent_to(tail_fin, tail)

    # Lateral line of faint photophores.
    for i in range(6):
        K.sphere(f"dot{i}", (0.55, -0.9 + i * 0.35, 0.18), (0.035, 0.035, 0.035),
                 fin, seg=8, rings=4)

    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("angler tris", tris)


def main():
    a = args()
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    build()
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(a.out),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    print("exported", a.out)


if __name__ == "__main__":
    main()
