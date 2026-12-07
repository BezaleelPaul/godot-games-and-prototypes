#!/usr/bin/env python3
"""Render orthographic-ish turntable views of a GLB for silhouette review.

    blender -b --factory-startup --python tools/art/preview_model.py -- \
        --input abyssal_frontier/assets/models/nereid.glb --out /tmp/preview

Writes <out>/side.png, <out>/front34.png, <out>/rear34.png at 640x480.
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--input", required=True)
    p.add_argument("--out", default="/tmp/preview")
    p.add_argument("--size", type=int, default=640)
    return p.parse_args(argv)


def setup_world():
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = eng
            break
        except Exception:
            continue
    sc.render.resolution_x = 640
    sc.render.resolution_y = 480
    sc.render.film_transparent = False
    try:
        sc.eevee.taa_render_samples = 32
    except Exception:
        pass
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.08, 0.09, 0.10, 1.0)
    bg.inputs["Strength"].default_value = 1.0


def area(loc, energy, size, color=(1, 1, 1), target=(0, 0, 0)):
    d = bpy.data.lights.new("a", "AREA")
    d.energy = energy
    d.size = size
    d.color = color
    o = bpy.data.objects.new("a", d)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat(
        "-Z", "Y").to_euler()


def main():
    a = args()
    os.makedirs(a.out, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(a.input))
    setup_world()

    area((4.0, -5.0, 5.0), 900, 5)
    area((-5.0, -2.0, 2.0), 350, 4, (0.55, 0.80, 1.0))
    area((0.0, 6.0, 4.0), 500, 4, (0.85, 0.92, 1.0))

    cam_data = bpy.data.cameras.new("c")
    cam_data.lens = 55
    cam = bpy.data.objects.new("c", cam_data)
    bpy.context.collection.objects.link(cam)
    bpy.context.scene.camera = cam

    # Blender: +Y is the bow after import (glTF -Z forward becomes +Y here).
    views = {
        "side": (7.0, 0.0, 1.4),
        "front34": (5.4, 5.4, 2.6),
        "rear34": (5.4, -5.4, 2.6),
    }
    for name, loc in views.items():
        cam.location = loc
        cam.rotation_euler = (Vector((0, 0, 0.1)) - Vector(loc)).to_track_quat(
            "-Z", "Y").to_euler()
        bpy.context.scene.render.filepath = os.path.join(a.out, name + ".png")
        bpy.ops.render.render(write_still=True)
        print("rendered", name)


if __name__ == "__main__":
    main()
