#!/usr/bin/env python3
"""Build and export the game-ready NEREID submersible.

    blender -b --factory-startup --python tools/art/build_nereid.py -- \
        --out abyssal_frontier/assets/models/nereid.glb

Blender axes: bow at +Y, up +Z. The glTF exporter maps +Y to -Z, so the model
arrives in Godot facing forward (-Z) with +Y up.

Kept low-poly for the Intel/Compatibility target: roughly 4k triangles.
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
    p.add_argument("--out", default="abyssal_frontier/assets/models/nereid.glb")
    return p.parse_args(argv)


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def build():
    sc = K.new_scene(512, 512, 8, seed=1)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)

    hull = K.mat_base("nereid_hull", (0.62, 0.65, 0.62), 0.42, metal=0.20)
    trim = K.mat_base("nereid_trim", (0.10, 0.12, 0.125), 0.38, metal=0.75)
    dark = K.mat_base("nereid_dark", (0.020, 0.028, 0.032), 0.70, metal=0.35)
    glass = K.mat_emit("nereid_glass", (0.10, 0.52, 0.58), 1.6)
    amber = K.mat_emit("nereid_amber", (1.0, 0.52, 0.18), 2.2)
    lamp = K.mat_emit("nereid_lamp", (0.85, 0.95, 1.0), 3.0)

    # Hull, bow at +Y.
    K.cyl("hull", (0, 0, 0), 1.00, 3.60, hull, rot=(math.radians(90), 0, 0),
          verts=28)
    smooth(bpy.data.objects["hull"])
    K.sphere("bow", (0, 1.80, 0), (1.00, 0.95, 1.00), hull, seg=28, rings=16)
    # Stern tapers into the propulsor instead of ending in a ball, so the boat
    # still reads as a boat from a chase camera.
    K.cone("stern_taper", (0, -1.95, 0), 0.62, 1.00, 0.72, hull,
           rot=(math.radians(-90), 0, 0), verts=28)
    smooth(bpy.data.objects["stern_taper"])
    # Hull banding.
    for y in (-0.7, 0.55):
        K.torus(f"band{y}", (0, y, 0), 1.005, 0.022, trim,
                rot=(math.radians(90), 0, 0), segs=40, rings=8)

    # Conning tower and viewport.
    K.cube("sail", (0, 0.45, 0.92), (0.40, 0.82, 0.46), hull, bevel=0.14, seg=3)
    K.cube("sail_top", (0, 0.45, 1.36), (0.30, 0.66, 0.05), trim, bevel=0.02)
    K.sphere("viewport", (0, 1.08, 0.94), (0.28, 0.05, 0.20), glass,
             seg=24, rings=12)
    K.sphere("viewport2", (0, -0.10, 0.94), (0.24, 0.05, 0.18), glass,
             seg=20, rings=10)
    for i in range(3):
        K.cyl(f"antenna{i}", (-0.16 + i * 0.16, 0.45, 1.62), 0.018, 0.46, trim,
              verts=8)

    # Dive planes and tail fins.
    for sx in (-1, 1):
        K.cube(f"plane{sx}", (0.98 * sx, 0.55, 0.0), (0.52, 0.34, 0.055), hull,
               rot=(0, 0.08 * sx, 0), bevel=0.02)
        K.cube(f"fin_v{sx}", (0.40 * sx, -1.55, 0.62), (0.05, 0.42, 0.46), hull,
               rot=(0, 0, 0), bevel=0.02)
    K.cube("fin_top", (0, -1.55, 0.78), (0.05, 0.42, 0.30), hull, bevel=0.02)
    K.cube("fin_bottom", (0, -1.55, -0.78), (0.05, 0.42, 0.30), hull, bevel=0.02)

    # Stern propulsor: shroud, nozzle, hub, blades.
    K.torus("shroud", (0, -2.18, 0), 0.86, 0.075, trim,
            rot=(math.radians(90), 0, 0), segs=32, rings=10)
    K.cyl("nozzle", (0, -2.10, 0), 0.72, 0.30, dark, rot=(math.radians(90), 0, 0),
          verts=28)
    K.torus("nozzle_ring", (0, -2.26, 0), 0.50, 0.045, amber,
            rot=(math.radians(90), 0, 0), segs=32, rings=8)
    K.sphere("hub", (0, -2.26, 0), (0.12, 0.10, 0.12), trim, seg=16, rings=8)
    for i in range(3):
        a = i / 3.0 * math.tau
        K.cube(f"blade{i}", (math.cos(a) * 0.36, -2.24, math.sin(a) * 0.36),
               (0.07, 0.025, 0.30), trim, rot=(0.4, a, 0), bevel=0.01)

    # Bow work lamp and manipulator.
    K.cyl("lamp_housing", (0, 2.02, 0.10), 0.15, 0.26, trim,
          rot=(math.radians(90), 0, 0), verts=16)
    K.sphere("lamp_lens", (0, 2.17, 0.10), (0.12, 0.04, 0.12), lamp,
             seg=16, rings=8)
    K.cyl("arm", (0, 1.92, -0.86), 0.055, 1.0, trim,
          rot=(math.radians(28), 0, 0), verts=10)
    K.cube("claw", (0, 2.30, -1.20), (0.09, 0.16, 0.08), trim, bevel=0.01)

    # Running lights: amber dorsal, red port, green starboard.
    K.sphere("light_top", (0, 0.45, 1.44), (0.055, 0.055, 0.055),
             K.mat_emit("lt", (1.0, 0.55, 0.2), 2.4), seg=12, rings=6)
    K.sphere("light_port", (-1.01, 0.9, 0.18), (0.05, 0.05, 0.05),
             K.mat_emit("lp", (1.0, 0.18, 0.14), 2.0), seg=12, rings=6)
    K.sphere("light_star", (1.01, 0.9, 0.18), (0.05, 0.05, 0.05),
             K.mat_emit("ls", (0.25, 1.0, 0.45), 2.0), seg=12, rings=6)

    # Mission stripe along each flank.
    for sx in (-1, 1):
        K.cube(f"stripe{sx}", (0.985 * sx, 0.65, -0.05), (0.012, 0.55, 0.055),
               K.mat_emit(f"st{sx}", (0.85, 0.55, 0.18), 0.8))

    # Towing eye and panel detail.
    K.torus("eye", (0, 2.30, 0.0), 0.10, 0.025, trim,
            rot=(math.radians(90), 0, 0), segs=16, rings=6)
    for i in range(4):
        K.cube(f"panel{i}", (0, -0.6 + i * 0.5, -1.005), (0.35, 0.16, 0.012),
               trim, bevel=0.005)

    bpy.context.view_layer.update()
    return sc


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
    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("exported", a.out, "tris", tris)


if __name__ == "__main__":
    main()
