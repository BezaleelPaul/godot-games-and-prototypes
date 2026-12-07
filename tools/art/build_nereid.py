#!/usr/bin/env python3
"""Build and export the game-ready NEREID submersible.

    blender -b --factory-startup --python tools/art/build_nereid.py -- \
        --out abyssal_frontier/assets/models/nereid.glb

Blender axes: bow +Y, up +Z. The glTF exporter maps +Y to -Z, so the model
arrives in Godot facing forward (-Z) with +Y up.

Silhouette: a crew sphere forward, a rounded equipment body behind it, a
conning tower with hatch and periscope, twin ducted thrusters on short pylons,
tucked ballast tanks, a landing frame, one manipulator arm and floodlights.
Every attachment is built between two points (`strut`), so nothing floats.
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="abyssal_frontier/assets/models/nereid.glb")
    return p.parse_args(argv)


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def strut(name, a, b, radius, mat, verts=10):
    """A cylinder spanning two points, so joints actually meet."""
    va, vb = Vector(a), Vector(b)
    d = vb - va
    o = K.cyl(name, tuple((va + vb) * 0.5), radius, d.length, mat, verts=verts)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o


def build():
    K.new_scene(512, 512, 8, seed=1)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)

    hull = K.mat_base("nereid_hull", (0.52, 0.55, 0.52), 0.46, metal=0.05)
    trim = K.mat_base("nereid_trim", (0.085, 0.100, 0.105), 0.36, metal=0.85)
    rubber = K.mat_base("nereid_rubber", (0.022, 0.028, 0.030), 0.78)
    bolt = K.mat_base("nereid_bolt", (0.24, 0.25, 0.25), 0.34, metal=1.0)
    glass = K.mat_emit("nereid_glass", (0.03, 0.22, 0.26), 0.35)
    lamp = K.mat_emit("nereid_lamp", (0.85, 0.95, 1.0), 4.0)
    amber = K.mat_emit("nereid_amber", (1.0, 0.55, 0.18), 1.5)
    red = K.mat_emit("nereid_red", (1.0, 0.20, 0.16), 2.0)

    # ---- pressure hull ---------------------------------------------------
    # Crew sphere forward, equipment body aft; the sphere overlaps the body so
    # the join reads as one pressure vessel rather than a ball on a box.
    K.sphere("crew_sphere", (0, 0.92, 0.02), (0.60, 0.60, 0.56), hull,
             seg=44, rings=24)
    K.cube("body", (0, -0.42, 0.02), (0.58, 1.22, 0.46), hull, bevel=0.28,
           seg=5)
    smooth(bpy.data.objects["body"])
    K.cone("tail", (0, -1.72, 0.02), 0.40, 0.56, 0.42, hull,
           rot=(math.radians(-90), 0, 0), verts=28)
    smooth(bpy.data.objects["tail"])
    # Collar where the sphere meets the body.
    K.torus("collar", (0, 0.42, 0.02), 0.585, 0.030, trim,
            rot=(math.radians(90), 0, 0), segs=40, rings=8)

    # ---- viewport --------------------------------------------------------
    K.sphere("vp_glass", (0, 1.42, 0.02), (0.34, 0.17, 0.30), glass,
             seg=32, rings=16)
    K.torus("vp_ring", (0, 1.26, 0.02), 0.345, 0.040, trim,
            rot=(math.radians(90), 0, 0), segs=36, rings=8)
    for i in range(8):
        a = i / 8.0 * math.tau
        K.sphere(f"vp_bolt{i}", (math.cos(a) * 0.345, 1.24,
                                 math.sin(a) * 0.345 + 0.02),
                 (0.016, 0.016, 0.016), bolt, seg=10, rings=5)

    # ---- conning tower ---------------------------------------------------
    K.cube("sail", (0, -0.58, 0.50), (0.30, 0.44, 0.20), hull, bevel=0.07,
           seg=3)
    K.cube("sail_roof", (0, -0.58, 0.71), (0.26, 0.39, 0.020), trim,
           bevel=0.01)
    K.cyl("hatch", (0, -0.62, 0.75), 0.14, 0.05, trim, verts=24)
    K.torus("hatch_wheel", (0, -0.62, 0.79), 0.11, 0.016, bolt, segs=22,
            rings=6)
    for sx in (-1, 1):
        K.cyl(f"rail{sx}", (0.26 * sx, -0.58, 0.62), 0.012, 0.72, trim,
              rot=(math.radians(90), 0, 0), verts=8)
        strut(f"rail_post{sx}_a", (0.26 * sx, -0.90, 0.50),
              (0.26 * sx, -0.90, 0.62), 0.010, trim, 8)
        strut(f"rail_post{sx}_b", (0.26 * sx, -0.26, 0.50),
              (0.26 * sx, -0.26, 0.62), 0.010, trim, 8)
    K.cyl("periscope", (0, -0.90, 0.88), 0.017, 0.34, trim, verts=8)
    K.cube("periscope_head", (0, -0.90, 1.06), (0.030, 0.050, 0.026), trim,
           bevel=0.005)
    for i in range(3):
        K.cube(f"vent{i}", (0.305, -0.72 + i * 0.08, 0.50),
               (0.005, 0.024, 0.060), rubber)

    # ---- ballast tanks, tucked against the hull -------------------------
    for sx in (-1, 1):
        K.cyl(f"tank{sx}", (0.70 * sx, -0.55, -0.16), 0.135, 1.10, hull,
              rot=(math.radians(90), 0, 0), verts=20)
        K.sphere(f"tank_end{sx}_a", (0.70 * sx, 0.00, -0.16),
                 (0.135, 0.10, 0.135), hull, seg=18, rings=10)
        K.sphere(f"tank_end{sx}_b", (0.70 * sx, -1.10, -0.16),
                 (0.135, 0.10, 0.135), hull, seg=18, rings=10)
        for i, y in enumerate((-0.85, -0.30)):
            K.cube(f"strap{sx}_{i}", (0.62 * sx, y, -0.16),
                   (0.085, 0.028, 0.028), trim, bevel=0.006)

    # ---- twin ducted thrusters ------------------------------------------
    for sx in (-1, 1):
        strut(f"pylon{sx}", (0.46 * sx, -1.50, 0.00),
              (0.74 * sx, -1.66, -0.14), 0.045, trim, 10)
        K.cyl(f"nacelle{sx}", (0.76 * sx, -1.78, -0.15), 0.175, 0.42, hull,
              rot=(math.radians(90), 0, 0), verts=22)
        K.torus(f"duct{sx}", (0.76 * sx, -1.99, -0.15), 0.178, 0.022, trim,
                rot=(math.radians(90), 0, 0), segs=26, rings=8)
        K.sphere(f"hub{sx}", (0.76 * sx, -1.99, -0.15), (0.048, 0.034, 0.048),
                 bolt, seg=14, rings=7)
        for i in range(3):
            a = i / 3.0 * math.tau
            K.cube(f"blade{sx}_{i}",
                   (0.76 * sx + math.cos(a) * 0.090, -1.98,
                    -0.15 + math.sin(a) * 0.090),
                   (0.040, 0.012, 0.070), trim, rot=(0.28, -a, 0.0),
                   bevel=0.006)
        K.torus(f"glow{sx}", (0.76 * sx, -1.97, -0.15), 0.120, 0.008, amber,
                rot=(math.radians(90), 0, 0), segs=22, rings=6)

    # ---- landing frame ---------------------------------------------------
    for sx in (-1, 1):
        K.cube(f"rail_skid{sx}", (0.34 * sx, -0.45, -0.62),
               (0.032, 0.72, 0.028), trim, bevel=0.010)
        for i, y in enumerate((-1.00, 0.10)):
            strut(f"skid_leg{sx}_{i}", (0.34 * sx, y, -0.62),
                  (0.34 * sx, y, -0.44), 0.026, trim, 8)
    for i, y in enumerate((-1.05, 0.12)):
        K.cube(f"crossbar{i}", (0, y, -0.62), (0.34, 0.028, 0.022), trim,
               bevel=0.006)

    # ---- manipulator arm -------------------------------------------------
    shoulder = (0.16, 0.96, -0.40)
    elbow = (0.22, 1.18, -0.60)
    wrist = (0.24, 1.34, -0.72)
    K.sphere("shoulder", shoulder, (0.055, 0.055, 0.055), trim, seg=14, rings=7)
    strut("arm_upper", shoulder, elbow, 0.045, trim, 12)
    K.sphere("elbow", elbow, (0.045, 0.045, 0.045), bolt, seg=12, rings=6)
    strut("arm_fore", elbow, wrist, 0.038, trim, 12)
    K.sphere("wrist", wrist, (0.040, 0.040, 0.040), bolt, seg=12, rings=6)
    for sx in (-1, 1):
        strut(f"jaw{sx}", wrist, (0.24 + 0.050 * sx, 1.46, -0.80), 0.013, trim, 8)

    # ---- floodlights -----------------------------------------------------
    for sx in (-1, 1):
        K.cyl(f"lamp_housing{sx}", (0.22 * sx, 1.14, 0.30), 0.070, 0.13, trim,
              rot=(math.radians(90), 0, 0), verts=16)
        K.sphere(f"lamp_lens{sx}", (0.22 * sx, 1.21, 0.30),
                 (0.052, 0.020, 0.052), lamp, seg=14, rings=7)

    # ---- sensors and markings -------------------------------------------
    K.sphere("sonar_dome", (0, 0.70, -0.46), (0.14, 0.14, 0.075), trim,
             seg=18, rings=10)
    K.torus("tow_hook", (0, 1.46, -0.26), 0.048, 0.012, trim,
            rot=(math.radians(90), 0, 0), segs=14, rings=6)
    strut("antenna", (0, -0.96, 0.72), (0, -1.08, 0.98), 0.011, trim, 8)
    K.sphere("strobe", (0, -1.08, 0.99), (0.026, 0.026, 0.026), red,
             seg=10, rings=5)
    for sx in (-1, 1):
        K.cube(f"marking{sx}", (0.305 * sx, -0.58, 0.60),
               (0.004, 0.24, 0.018), amber)
    K.cube("serial", (0, 0.60, 0.46), (0.160, 0.006, 0.045), trim)

    # ---- stern machinery -------------------------------------------------
    K.cyl("stern_panel", (0, -1.94, 0.02), 0.30, 0.05, hull,
          rot=(math.radians(90), 0, 0), verts=24)
    K.torus("stern_rim", (0, -1.97, 0.02), 0.30, 0.018, trim,
            rot=(math.radians(90), 0, 0), segs=26, rings=6)
    for i, z in enumerate((-0.14, 0.0, 0.14)):
        K.cube(f"stern_vent{i}", (0, -1.98, z + 0.02), (0.16, 0.012, 0.018),
               rubber)
    K.torus("stern_hook", (0, -2.02, -0.26), 0.050, 0.012, trim,
            rot=(math.radians(90), 0, 0), segs=14, rings=6)
    K.sphere("stern_lamp", (0, -1.97, 0.30), (0.024, 0.024, 0.024), amber,
             seg=10, rings=5)

    bpy.context.view_layer.update()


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
    print("exported", a.out, "objects", len(bpy.data.objects), "tris", tris)


if __name__ == "__main__":
    main()
