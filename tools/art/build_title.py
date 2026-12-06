#!/usr/bin/env python3
"""Render the title / menu key art.

The NEREID descends away from the camera, its stern lights and propeller cage
toward us, a red signal far down the trench. The upper third is kept dark so
the menu logo can sit there.

    blender -b --factory-startup --python tools/art/build_title.py -- \
        --width 1920 --height 1080 --samples 64
"""
import argparse
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--width", type=int, default=1920)
    p.add_argument("--height", type=int, default=1080)
    p.add_argument("--samples", type=int, default=64)
    p.add_argument("--out", default="/tmp/opencode/title")
    return p.parse_args(argv)


def build(w, h, samples):
    sc = K.new_scene(w, h, samples, seed=301)
    K.set_world(0.55, (0.007, 0.026, 0.036))

    hull = K.mat_base("hull", (0.17, 0.19, 0.18), 0.52, metal=0.30)
    trim = K.mat_base("trim", (0.10, 0.12, 0.125), 0.45, metal=0.7)
    dark = K.mat_base("dark", (0.014, 0.020, 0.024), 0.75, metal=0.3)
    amber = K.mat_emit("amber", (1.0, 0.55, 0.18), 1.6)
    teal = K.mat_emit("teal", (0.10, 0.62, 0.68), 1.2)
    white = K.mat_emit("white", (0.85, 0.95, 1.0), 2.4)

    # ---- the boat (bow points away, down -Y) ----------------------------
    K.cyl("hull", (0, 0, 0), 1.05, 4.0, hull, rot=(math.radians(90), 0, 0),
          verts=40)
    K.sphere("bow", (0, -1.95, 0), (1.05, 0.95, 1.05), hull, seg=48, rings=24)
    K.sphere("stern", (0, 1.95, 0), (1.05, 0.95, 1.05), hull, seg=48, rings=24)
    K.cube("sail", (0, -0.35, 1.10), (0.46, 0.95, 0.52), hull, bevel=0.16)
    K.cube("sail_glass", (0, -1.05, 1.16), (0.34, 0.06, 0.26),
           K.mat_emit("sailglass", (0.20, 0.62, 0.68), 0.9), bevel=0.03)
    for i in range(3):
        K.cyl(f"mast{i}", (0.0, -0.9 + i * 0.75, 1.62), 0.025, 0.5, trim,
              verts=8)
    # Dive planes and rudder.
    for sx in (-1, 1):
        K.cube(f"plane{sx}", (0.98 * sx, -0.4, 0.0), (0.62, 0.42, 0.07), hull,
               rot=(0, 0.10 * sx, 0), bevel=0.03)
        K.cube(f"rudder{sx}", (0.55 * sx, 2.25, 0.0), (0.10, 0.55, 0.42), hull,
               rot=(0, 0, 0), bevel=0.03)
    K.cube("rudder_top", (0, 2.25, 0.55), (0.08, 0.55, 0.30), hull, bevel=0.03)
    # Propeller shroud, blades, hub.
    K.torus("shroud", (0, 2.55, 0), 0.92, 0.075, trim,
            rot=(math.radians(90), 0, 0), segs=48, rings=12)
    K.sphere("nozzle", (0, 2.72, 0), (0.84, 0.14, 0.84), dark, seg=40, rings=10)
    K.sphere("hub", (0, 2.86, 0), (0.13, 0.10, 0.13), trim, seg=20, rings=10)
    K.torus("nozzle_ring", (0, 2.78, 0), 0.55, 0.035,
            K.mat_emit("nozzle_glow", (1.0, 0.42, 0.16), 0.9),
            rot=(math.radians(90), 0, 0), segs=40, rings=8)

    # Manipulator arm slung under the hull.
    K.cyl("arm", (0.0, -1.9, -1.02), 0.075, 1.3, trim, rot=(0.55, 0, 0),
          verts=12)
    K.cube("claw", (0.0, -2.5, -1.28), (0.12, 0.22, 0.10), trim,
           rot=(0.4, 0, 0), bevel=0.02)
    # Running lights and strobe.
    for sx in (-1, 1):
        K.sphere(f"port{sx}", (0.97 * sx, -1.0, 0.30), (0.10, 0.10, 0.10),
                 amber, seg=16, rings=8)
        K.point(f"port_glow{sx}", (0.97 * sx, -1.1, 0.30), 14, (1.0, 0.55, 0.20), 0.25)
    K.sphere("strobe", (0, -1.55, 0.98), (0.075, 0.075, 0.075), white,
             seg=14, rings=7)
    K.point("strobe_glow", (0, -1.55, 1.05), 10, (0.85, 0.95, 1.0), 0.2)
    K.sphere("tail_light", (0, 2.75, 0), (0.06, 0.06, 0.06), teal, seg=12, rings=6)

    # ---- the trench ----------------------------------------------------
    rock = K.mat_rock("rock", (0.016, 0.030, 0.040), (0.100, 0.090, 0.080),
                      scale=2.4)
    rock2 = K.mat_rock("rock2", (0.020, 0.030, 0.032), (0.120, 0.100, 0.078),
                       scale=1.5)
    K.rock_wall("floor", (0, -12, -9.0), (20, 50, 2.4), (0, 0, 0), rock,
                seed=8, strength=0.5)
    for side, mat, sd in ((-1, rock, 21), (1, rock2, 22)):
        K.boulders(f"low{side}", 14, (side * 9.0, side * 16.0), (-50, 10),
                   (-5, 4), size=(4.4, 4.8, 4.4), mat=mat, seed=sd, subdiv=3,
                   bump=0.45)
        K.boulders(f"high{side}", 10, (side * 10.0, side * 17.0), (-46, 8),
                   (4, 14), size=(4.8, 4.4, 4.8), mat=mat, seed=sd + 5,
                   subdiv=3, bump=0.45)
    K.boulders("far", 10, (-6, 6), (-62, -44), (-6, 9), size=(3.4, 3.8, 5.4),
               mat=rock, seed=55, subdiv=3, bump=0.45)

    # Surface shafts.
    K.spot("shaft", (2.0, 4.0, 34.0), 9000.0, (0.62, 0.88, 1.0), 56, 0.9,
           target=(0.0, -24.0, -9.0))
    K.area("bounce", (-12.0, -14.0, 2.0), 1400, (0.18, 0.50, 0.60), 12,
           target=(0, -10, -2))

    # The signal, far down.
    K.cyl("mast", (0.0, -30.0, -5.4), 0.10, 6.6, dark, verts=12)
    K.cyl("mast_cage", (0.0, -30.0, -2.1), 0.30, 0.4, trim, verts=16)
    K.sphere("beacon_coron", (0.0, -30.0, -2.0), (0.62, 0.62, 0.62),
             K.mat_emit("corona", (1.0, 0.16, 0.10), 2.6), seg=24, rings=12)
    K.sphere("beacon_core", (0.0, -29.15, -2.0), (0.20, 0.20, 0.20),
             K.mat_emit("core", (1.0, 0.55, 0.45), 18.0), seg=20, rings=10)
    K.point("beacon_light", (0.0, -29.0, -2.0), 600, (1.0, 0.20, 0.14), 1.6)

    m = K.mat_water_volume("water", 0.026, (0.016, 0.075, 0.090))
    K.volume_box("fog", (0, 0, 0), (70, 110, 50), m)
    K.marine_snow(760, (12, 30, 14), (0, -6, 0), 0.010,
                  K.mat_emit("mote", (0.62, 0.82, 0.88), 1.2), seed=4)

    K.area("sub_key", (-5.0, 3.0, 9.0), 380, (0.55, 0.82, 0.95), 6,
           target=(0, 0, 0))
    K.area("sub_rim", (1.0, -13.0, 8.0), 5200, (0.22, 0.62, 0.78), 7,
           target=(0, 0, 0))
    K.area("sub_fill", (7.0, 8.0, 1.0), 120, (0.25, 0.55, 0.65), 5,
           target=(0, 0, 0))
    # Wash the trench walls so the canyon reads behind the boat.
    K.area("wall_wash", (0, 2.0, 16.0), 3600, (0.30, 0.60, 0.70), 14,
           target=(0, -18.0, -6.0))
    K.camera((5.5, 15.0, 3.6), (0.0, -9.0, -1.6), lens=40, roll=0.8)
    return sc


def main():
    a = parse_args()
    os.makedirs(a.out, exist_ok=True)
    build(a.width, a.height, a.samples)
    K.render(os.path.join(a.out, "title.png"))


if __name__ == "__main__":
    main()
