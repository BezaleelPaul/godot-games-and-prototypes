#!/usr/bin/env python3
"""Clean and scale an AI-generated mesh for the game.

    blender -b --factory-startup --python tools/ai3d/import_model.py -- \
        --input /tmp/ai3d/model.glb --out abyssal_frontier/assets/models/new.glb \
        --size 3.0 --faces 6000 --origin bottom

Joins the imported meshes, scales the largest dimension to `--size` metres,
optionally decimates, drops the origin to the floor, and exports a GLB whose
forward axis matches the rest of the project (bow +Y in Blender = -Z in Godot).
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector


def args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--input", required=True)
    p.add_argument("--out", required=True)
    p.add_argument("--size", type=float, default=3.0,
                   help="largest dimension in metres")
    p.add_argument("--faces", type=int, default=0,
                   help="target triangle budget, 0 keeps the source")
    p.add_argument("--origin", choices=("bottom", "center"), default="bottom")
    p.add_argument("--rotate-z", type=float, default=0.0,
                   help="yaw in degrees if the source faces the wrong way")
    return p.parse_args(argv)


def bounds(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for corner in o.bound_box:
            p = o.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


def main():
    a = args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(a.input))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not meshes:
        raise SystemExit("no meshes in " + a.input)

    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    if abs(a.rotate_z) > 0.001:
        obj.rotation_euler.z += math.radians(a.rotate_z)
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    lo, hi = bounds([obj])
    size = hi - lo
    longest = max(size.x, size.y, size.z)
    if longest < 1e-6:
        raise SystemExit("degenerate mesh")
    scale = a.size / longest
    obj.scale = (scale, scale, scale)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    lo, hi = bounds([obj])
    center = (lo + hi) * 0.5
    if a.origin == "bottom":
        obj.location = Vector((-center.x, -center.y, -lo.z))
    else:
        obj.location = -center
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    if a.faces > 0:
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        if tris > a.faces:
            mod = obj.modifiers.new("decimate", "DECIMATE")
            mod.ratio = max(0.01, a.faces / float(tris))
            bpy.context.view_layer.objects.active = obj
            bpy.ops.object.modifier_apply(modifier=mod.name)

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(a.out),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    dims = obj.dimensions
    print("exported %s  tris=%d  size=%.2f x %.2f x %.2f m"
          % (a.out, tris, dims.x, dims.y, dims.z))


if __name__ == "__main__":
    main()
