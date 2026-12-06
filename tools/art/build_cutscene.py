#!/usr/bin/env python3
"""Render the nine cinematic key frames for Abyssal Frontier.

    blender -b --factory-startup --python tools/art/build_cutscene.py -- \
        --motif trench --width 1920 --height 1080 --samples 48 --out /tmp/opencode/cut

Motifs: trench ship shard eye vote warden beacon dawn sever
Each scene is self-contained; post-processing (bloom, grade, grain, vignette,
scanlines) is applied afterwards by tools/art/compose.py.

Lighting contract
-----------------
* world ambient 0.5-0.8 so nothing crushes to black
* camera fill + cold rim on every motif (K.light_rig)
* emissive surfaces <= 1.6, lamps <= 3.5, motes <= 1.5
  (AgX desaturates anything much brighter to white; bloom lives in compose)
"""
import argparse
import math
import os
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--motif", required=True)
    p.add_argument("--width", type=int, default=1920)
    p.add_argument("--height", type=int, default=1080)
    p.add_argument("--samples", type=int, default=48)
    p.add_argument("--exposure", type=float, default=0.0)
    p.add_argument("--out", default="/tmp/opencode/cut")
    return p.parse_args(argv)


# ---------------------------------------------------------------- helpers

def tube(name, pts, radius, mat, taper=None, res=24):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    sp = cu.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for i, (bp, p) in enumerate(zip(sp.bezier_points, pts)):
        bp.co = p
        bp.handle_left_type = "AUTO"
        bp.handle_right_type = "AUTO"
        if taper:
            bp.radius = taper[i]
    cu.bevel_depth = radius
    cu.bevel_resolution = 6
    cu.resolution_u = res
    o = bpy.data.objects.new(name, cu)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    return o


def fog(density=0.020, color=(0.02, 0.13, 0.15), scale=(70, 90, 44)):
    m = K.mat_water_volume("water", density, color)
    return K.volume_box("fog", (0, 0, 0), scale, m)


def jagged_seam(name, x, y, z0, z1, width, mat, segs=9, jitter=0.16, seed=1):
    """A crack of light built from offset segments, so it is not a ruler line."""
    rnd = random.Random(seed)
    zs = [z0 + (z1 - z0) * (i / segs) for i in range(segs + 1)]
    for i in range(segs):
        za, zb = zs[i], zs[i + 1]
        cx = x + rnd.uniform(-jitter, jitter)
        cy = y + rnd.uniform(-0.05, 0.05)
        w = width * rnd.uniform(0.45, 1.30)
        K.cube(f"{name}{i}", (cx, cy, (za + zb) * 0.5),
               (w, 0.18, (zb - za) * 0.52), mat,
               rot=(0, rnd.uniform(-0.05, 0.05), rnd.uniform(-0.03, 0.03)))


def chair(name, loc, rot_y=0.0, mat=None):
    """A silhouetted chair: seat, back, four legs."""
    mat = mat or K.mat_base(name, (0.010, 0.014, 0.018), 0.85)
    seat = K.cube(f"{name}_seat", (loc[0], loc[1], loc[2]), (0.42, 0.40, 0.06), mat,
                  rot=(0, 0, rot_y), bevel=0.03)
    K.cube(f"{name}_back", (loc[0], loc[1] + 0.34, loc[2] + 0.48),
           (0.42, 0.05, 0.44), mat, rot=(0, 0, rot_y), bevel=0.03)
    for dx, dy in ((-0.34, -0.32), (0.34, -0.32), (-0.34, 0.32), (0.34, 0.32)):
        K.cube(f"{name}_leg{dx}{dy}", (loc[0] + dx * 0.9, loc[1] + dy * 0.9, loc[2] - 0.34),
               (0.035, 0.035, 0.34), mat)
    return seat


def crack_growth(name, x, z, y, ang, length, width, mat, rnd, depth=3, segs=3):
    """A branching fracture: jittered segments that split as they travel."""
    step = length / segs
    for k in range(segs):
        a = ang + rnd.uniform(-0.14, 0.14)
        nx = x + math.cos(a) * step
        nz = z + math.sin(a) * step
        L = math.hypot(nx - x, nz - z)
        w = width * rnd.uniform(0.55, 1.35)
        K.cube(f"{name}_{k}", ((x + nx) * 0.5, y, (z + nz) * 0.5),
               (L * 0.56, 0.025, w * 0.5), mat, rot=(0, -a, 0))
        x, z = nx, nz
        if depth > 1 and rnd.random() < 0.55:
            crack_growth(f"{name}b{k}", x, z, y,
                         a + rnd.choice((-1, 1)) * rnd.uniform(0.45, 0.95),
                         length * 0.42, width * 0.55, mat, rnd,
                         depth - 1, max(2, segs - 1))


def crack_burst(name, center, y, count, r0, r1, mat, seed=1, width=0.06,
                steps=4):
    """A radial burst of branching fractures laid against a rock face."""
    rnd = random.Random(seed)
    cx, cy, cz = center
    for i in range(count):
        a = i / count * math.tau + rnd.uniform(-0.35, 0.35)
        crack_growth(f"{name}{i}", cx + math.cos(a) * r0,
                     cz + math.sin(a) * r0, y, a,
                     (r1 - r0) * rnd.uniform(0.55, 1.0),
                     width * rnd.uniform(0.6, 1.25), mat, rnd, 3, 3)


def motes(count, area, center, size, color=(0.62, 0.82, 0.88), strength=1.2, seed=4):
    K.marine_snow(count, area, center, size,
                  K.mat_emit(f"mote{seed}", color, strength), seed=seed)


# ---------------------------------------------------------------- motifs

def m_trench(w, h, s):
    """A canyon receding to a red signal, god rays from the surface."""
    sc = K.new_scene(w, h, s, seed=11)
    K.set_world(0.42, (0.006, 0.024, 0.034))
    wall = K.mat_rock("wall", (0.018, 0.032, 0.042), (0.105, 0.092, 0.082), scale=2.4)
    wall2 = K.mat_rock("wall2", (0.024, 0.034, 0.036), (0.135, 0.110, 0.086), scale=1.4)

    # Floor, far below the camera.
    K.rock_wall("floor", (0, -12, -8.0), (18, 46, 2.2), (0, 0, 0), wall,
                seed=8, strength=0.55)

    # Canyon walls: stacked boulder piles, reading as organic rock.
    # Kept well clear of the camera plane (y = 17) so nothing occludes the lens.
    for side, mat, sd in ((-1, wall, 21), (1, wall2, 22)):
        K.boulders(f"low{abs(side)}", 15, (side * 10.0, side * 17.0), (-48, 6),
                   (-5, 3), size=(4.2, 4.6, 4.2), mat=mat, seed=sd, subdiv=3,
                   bump=0.45)
        K.boulders(f"high{abs(side)}", 11, (side * 10.5, side * 18.0), (-44, 4),
                   (3, 12), size=(4.6, 4.2, 4.6), mat=mat, seed=sd + 5,
                   subdiv=3, bump=0.45)
    # Low foreground frame, below the bottom edge of the lens.
    K.boulders("fg", 8, (-18, 18), (8, 12), (-6, -2), size=(3.4, 3.2, 3.4),
               mat=wall2, seed=44, subdiv=3, bump=0.4)
    # Distant narrowing.
    K.boulders("far", 12, (-5.0, 5.0), (-50, -32), (-5, 8), size=(3.2, 3.6, 5.0),
               mat=wall, seed=55, subdiv=3, bump=0.45)

    # One wide shaft from the surface, aimed past the floor.
    K.spot("shaft", (2.0, -4.0, 30.0), 9000.0, (0.62, 0.88, 1.0),
           58, 0.85, target=(0.0, -20.0, -8.0))
    K.area("bounce", (-4.0, -20.0, 0.5), 90, (0.20, 0.52, 0.60), 12,
           target=(0.0, -24.0, -5.0))

    fog(0.030, (0.014, 0.070, 0.086), (60, 100, 44))
    motes(620, (10, 24, 12), (0, -8, 0), 0.009, strength=1.1, seed=4)

    # The signal, far down the trench.
    K.sphere("beacon", (0.6, -48.0, -2.4), (0.22, 0.22, 0.22),
             K.mat_emit("beacon", K.RED, 3.0), seg=16, rings=8)
    K.point("beacon_light", (0.6, -47.4, -2.4), 110, K.RED, 0.8)

    K.camera((0.0, 16.0, 0.9), (0.0, -26.0, -2.2), lens=34, roll=-1.0)
    K.light_rig((0.0, 16.0, 0.9), (0.0, -10.0, -1.0), fill=2600, rim=15000,
                rim_offset=(-11.0, -10.0, 12.0))


def m_beacon(w, h, s):
    """The red signal unit on a ledge, close enough to read as machinery."""
    sc = K.new_scene(w, h, s, seed=21)
    K.set_world(0.50, (0.008, 0.028, 0.036))
    rock = K.mat_rock("rock", (0.016, 0.026, 0.032), (0.090, 0.085, 0.076), scale=3.0)
    metal = K.mat_base("metal", (0.115, 0.130, 0.138), 0.48, metal=0.9)
    dark = K.mat_base("dark", (0.016, 0.024, 0.030), 0.75, metal=0.3)
    rustmat = K.mat_rock("rust", (0.055, 0.035, 0.024), (0.135, 0.075, 0.042),
                         scale=8.0)

    # Ledge and back wall.
    K.boulders("ledge", 12, (-7.0, 7.0), (-1.0, 7.0), (-2.6, -1.6),
               size=(2.6, 2.2, 1.1), mat=rock, seed=3, subdiv=3, bump=0.35)
    K.boulders("back", 9, (-13.0, 13.0), (9.0, 16.0), (0.0, 7.0),
               size=(4.5, 3.0, 5.0), mat=rock, seed=6, subdiv=3, bump=0.4)

    # Tripod beacon, base at z = -1.2.
    bz = -1.2
    for i, (dx, dy) in enumerate(((-0.62, 0.30), (0.62, 0.30), (0.0, -0.70))):
        K.cyl(f"leg{i}", (dx * 0.75, dy * 0.75, bz + 0.75), 0.055, 1.7, metal,
              rot=(0.20 * (dy > 0), -0.22 * (dx > 0), 0), verts=12)
    K.cyl("collar", (0, 0, bz + 1.55), 0.18, 0.16, rustmat, verts=20)
    K.cyl("body", (0, 0, bz + 2.05), 0.50, 1.0, metal, verts=28)
    K.cyl("band", (0, 0, bz + 1.62), 0.54, 0.10, rustmat, verts=28)
    K.cyl("cap", (0, 0, bz + 2.62), 0.34, 0.24, dark, verts=24)
    K.cone("antenna", (0, 0, bz + 3.25), 0.045, 0.004, 1.2, metal, verts=10)
    # Lens faces the camera (camera is at -Y).
    K.cyl("lens_ring", (0, -0.46, bz + 2.06), 0.40, 0.16, rustmat,
          rot=(math.radians(90), 0, 0), verts=28)
    K.cyl("lens", (0, -0.55, bz + 2.06), 0.33, 0.05,
          K.mat_emit("lens", (0.95, 0.045, 0.030), 0.9),
          rot=(math.radians(90), 0, 0), verts=28)
    K.point("red", (0, -1.1, bz + 2.06), 14, K.RED, 0.6)
    K.point("red_bounce", (0, -2.4, bz + 1.2), 8, K.RED, 1.0)
    # Cable snaking off the ledge.
    tube("cable", [(-0.4, 0.1, bz + 0.2), (-1.4, -0.9, bz - 0.3),
                   (-2.6, -1.6, bz - 0.45)], 0.03, dark)

    fog(0.048, (0.016, 0.078, 0.090), (40, 50, 26))
    motes(300, (11, 11, 7), (0, 0, 1), 0.008, strength=1.0, seed=7)
    K.light_rig((2.4, -6.6, 1.6), (0, 0, 0.6), fill=4200, rim=11000,
                rim_offset=(-6.0, 6.0, 5.0))
    K.area("warm_rim", (5.0, -2.0, 3.0), 600, (1.0, 0.55, 0.28), 4,
           target=(0, 0, 1.0))
    K.camera((2.4, -6.6, 1.6), (0.0, 0.0, 0.55), lens=48)


def m_shard(w, h, s):
    """The shard buried in rock: amber fracture lines bleeding through stone."""
    sc = K.new_scene(w, h, s, seed=31)
    K.set_world(0.34, (0.007, 0.024, 0.030))
    rock = K.mat_rock("rock", (0.014, 0.024, 0.030), (0.080, 0.074, 0.066),
                      scale=4.0, bump=0.65)
    crystal = K.mat_base("crystal", (0.020, 0.070, 0.078), 0.09)
    bs = K._bsdf(crystal)
    if "Transmission Weight" in bs.inputs:
        bs.inputs["Transmission Weight"].default_value = 0.0
    bs.inputs["Metallic"].default_value = 0.35
    key_e = "Emission Color" if "Emission Color" in bs.inputs else "Emission"
    bs.inputs[key_e].default_value = (0.05, 0.24, 0.26, 1.0)
    bs.inputs["Emission Strength"].default_value = 0.15
    ember = K.mat_emit("ember", (1.0, 0.40, 0.09), 0.55)

    # The rock face.
    face = K.cube("face", (0, 3.4, 0.2), (7.5, 2.4, 5.6), rock,
                  rot=(0.04, 0.0, 0.03), bevel=0.4, seg=3)
    K.displace(face, 0.50, 1.6, seed=4, subdiv=3)
    K.boulders("frame_l", 4, (-7.5, -4.6), (0.0, 4.0), (-3.0, 2.5),
               size=(1.8, 1.6, 1.8), mat=rock, seed=8, subdiv=3, bump=0.3)
    K.boulders("frame_r", 4, (4.6, 7.5), (0.0, 4.0), (-3.0, 2.5),
               size=(1.8, 1.6, 1.8), mat=rock, seed=9, subdiv=3, bump=0.3)
    K.boulders("debris", 8, (-6.0, 6.0), (-3.0, -1.0), (-4.0, -2.6),
               size=(0.7, 0.6, 0.55), mat=rock, seed=11, subdiv=2, bump=0.2)

    # Fracture burst, just proud of the rock face.
    crack_burst("crack", (0.0, 0.0, 0.15), 0.40, 6, 0.08, 3.2, ember,
                seed=13, width=0.085)
    crack_burst("crack2", (0.0, 0.0, 0.15), 0.38, 3, 2.4, 4.4, ember,
                seed=14, width=0.045)
    K.sphere("ember_core", (0, 0.35, 0.15), (0.16, 0.10, 0.20), ember,
             seg=20, rings=10)

    # A few prisms breaking out around the fracture.
    for i, (px, pz, rz, ln, rd) in enumerate((
            (-0.75, 0.55, 22, 0.9, 0.10), (0.80, 0.62, -24, 0.8, 0.09),
            (0.15, -0.78, 6, 0.7, 0.08), (-0.35, -0.72, -8, 0.6, 0.07),
            (1.15, -0.20, -38, 0.55, 0.06))):
        o = K.cone(f"shard{i}", (px, 0.55, pz), rd, 0.010, ln, crystal,
                   rot=(math.radians(76), 0, math.radians(rz)), verts=6)
        K.flat(o)

    K.point("ember_light", (0, 0.6, 0.15), 220, (1.0, 0.54, 0.20), 0.7)
    K.point("ember_light2", (0, 0.2, 0.15), 60, (1.0, 0.52, 0.20), 0.5)
    fog(0.040, (0.018, 0.058, 0.060), (24, 28, 18))
    motes(400, (5.0, 6.0, 4.0), (0, 0.0, 0.4), 0.006, color=K.GOLD,
          strength=1.4, seed=9)
    K.light_rig((0.3, -9.0, 0.4), (0, 1.2, 0.2), fill=1800, rim=5200,
                rim_offset=(4.0, 5.0, 4.0))
    K.area("amber_fill", (-3.2, -3.8, 1.4), 160, (1.0, 0.62, 0.30), 3,
           target=(0, 0.0, 0.4))
    K.camera((0.3, -9.0, 0.4), (0.0, 1.2, 0.2), lens=30, focus=9.2, fstop=4.0)


def m_ship(w, h, s):
    """The wreck: two hull sections torn apart, portholes still lit."""
    sc = K.new_scene(w, h, s, seed=41)
    K.set_world(0.48, (0.008, 0.026, 0.034))
    hull = K.mat_base("hull", (0.16, 0.18, 0.18), 0.48, metal=0.5)
    rust = K.mat_rock("rust", (0.060, 0.050, 0.040), (0.21, 0.13, 0.075),
                      scale=5.0, bump=0.55)
    dark = K.mat_base("dark", (0.016, 0.022, 0.026), 0.8)
    trim = K.mat_base("trim", (0.10, 0.12, 0.12), 0.35, metal=0.8)
    warm = K.mat_emit("warm", (1.0, 0.52, 0.20), 1.6)

    a = K.cube("hull_a", (-7.2, 1.4, 1.2), (8.5, 3.1, 3.2), hull,
               rot=(0.06, 0.10, 0.16), bevel=0.8, seg=4)
    K.displace(a, 0.16, 3.0, seed=2, subdiv=2)
    b = K.cube("hull_b", (7.8, 3.0, -1.6), (7.5, 3.0, 3.0), rust,
               rot=(-0.14, -0.16, -0.30), bevel=0.6, seg=4)
    K.displace(b, 0.30, 2.2, seed=5, subdiv=2)

    # Deck strip + rail on the near hull so the silhouette has scale cues.
    K.cube("deck", (-7.0, -1.5, 3.9), (8.0, 1.0, 0.12), trim,
           rot=(0, 0.05, 0.16))
    for i in range(12):
        K.cyl(f"post{i}", (-13.5 + i * 1.1, -2.0, 4.35), 0.045, 0.9, dark, verts=8)

    # Torn ribs and the lit gash between the sections.
    for i in range(7):
        K.cube(f"rib{i}", (-0.9 + i * 0.45, 2.2 + 0.2 * (i % 2), 0.7 - i * 0.14),
               (0.09, 1.7, 1.5 + 0.2 * (i % 3)), dark,
               rot=(0.2, 0.4, 0.3), bevel=0.05)
    K.cube("gash", (-0.5, 1.8, 0.5), (0.45, 1.1, 1.5), warm, rot=(0.1, 0.2, 0.2))

    # Portholes.
    for i in range(7):
        px = -12.2 + i * 1.7
        K.cyl(f"port{i}", (px, -1.66, 1.5), 0.28, 0.10, warm,
              rot=(math.radians(90), 0, 0), verts=20)
        K.cyl(f"porttrim{i}", (px, -1.64, 1.5), 0.33, 0.06, trim,
              rot=(math.radians(90), 0, 0), verts=20)

    K.area("interior", (-1.2, 0.6, 0.6), 260, (1.0, 0.50, 0.20), 2.6,
           target=(-1.2, -3.0, 0.6))
    K.cyl("mast", (5.2, 3.0, 3.6), 0.16, 5.4, dark, rot=(0.4, 0.5, 0.2))
    K.cyl("mast2", (-9.8, 0.5, 3.4), 0.12, 3.6, dark, rot=(-0.2, 0.3, -0.5))
    K.sphere("beacon", (-11.2, -1.0, 4.1), (0.16, 0.16, 0.16),
             K.mat_emit("beacon", K.RED, 2.6), seg=16, rings=8)
    K.point("beacon_light", (-11.2, -1.6, 4.1), 45, K.RED, 0.5)

    K.boulders("debris", 12, (-11.0, 11.0), (-4.0, 2.0), (-4.4, -2.0),
               size=(0.9, 0.7, 0.7), mat=rust, seed=12, subdiv=2, bump=0.2)

    fog(0.028, (0.012, 0.070, 0.090), (60, 70, 44))
    motes(380, (18, 18, 10), (0, 0, 1), 0.012, strength=1.1, seed=6)
    K.light_rig((3.5, -19.0, 4.2), (0, 0, 0.6), fill=7000, rim=22000,
                rim_offset=(-10.0, 6.0, 13.0))
    K.area("warm_deck", (-6.0, -8.0, 6.0), 900, (1.0, 0.60, 0.30), 5,
           target=(-6.0, 0.0, 2.0))
    K.camera((3.5, -19.0, 4.2), (0.0, 0.0, 0.6), lens=40, roll=1.0)


def m_eye(w, h, s):
    """A single enormous eye, wet and backlit, filling the frame."""
    sc = K.new_scene(w, h, s, seed=51)
    K.set_world(0.34, (0.005, 0.020, 0.026))
    hide = K.mat_hide("hide", (0.014, 0.024, 0.027), (0.050, 0.075, 0.075))
    sclera = K.mat_base("sclera", (0.20, 0.22, 0.185), 0.32)
    iris_mat = K.mat_rock("iris", (0.012, 0.085, 0.095), (0.10, 0.46, 0.46),
                          scale=26.0, bump=0.25)
    pupil = K.mat_base("pupil", (0.001, 0.003, 0.005), 0.45)

    # Eyeball: sclera, a recessed dark iris ring, then a bright iris disc.
    K.sphere("sclera", (0, 0, 0), (6.0, 6.0, 6.0), sclera, seg=72, rings=36)
    K.sphere("iris_ring", (0, -5.50, 0.10), (2.95, 0.45, 2.95),
             K.mat_base("iring", (0.010, 0.045, 0.048), 0.30), seg=72, rings=36)
    K.sphere("iris", (0, -5.75, 0.10), (2.62, 0.55, 2.62), iris_mat,
             seg=72, rings=36)
    K.sphere("pupil", (0, -6.10, 0.10), (0.42, 0.28, 1.30), pupil,
             seg=36, rings=18)

    # Socket: hide ring around the globe plus upper and lower lids.
    K.sphere("lid_base", (0, 2.2, 0.40), (7.2, 6.4, 7.2), hide, seg=64, rings=32)
    for i in range(26):
        a = i / 26.0 * math.tau
        K.sphere(f"barn{i}", (math.cos(a) * 6.30, -1.5 + 0.35 * math.sin(a * 3),
                              math.sin(a) * 6.30 + 0.30),
                 (0.85, 0.72, 0.85), hide, seg=16, rings=8)
    K.sphere("lid_top", (0, -2.6, 4.5), (6.6, 2.6, 1.7), hide, seg=48, rings=16,
             rot=(math.radians(-14), 0, 0))
    K.sphere("lid_bottom", (0, -2.2, -4.4), (6.2, 2.4, 1.5), hide, seg=48,
             rings=16, rot=(math.radians(12), 0, 0))

    K.point("glow", (0, -11.0, 1.0), 260, (0.20, 0.70, 0.80), 1.2)
    K.point("red", (6.0, 2.0, -4.0), 180, K.RED, 1.4)
    fog(0.016, (0.008, 0.050, 0.065), (40, 44, 40))
    K.light_rig((0.0, -26.0, 0.5), (0, 0, 0.1), fill=5200, rim=8000,
                rim_offset=(-9.0, 8.0, 8.0), fill_color=(0.55, 0.80, 0.85))
    K.camera((0.0, -26.0, 0.5), (0.0, 0.0, 0.1), lens=88, roll=2.0,
             focus=26.0, fstop=5.6)


def m_vote(w, h, s):
    """The crew mess: long table, twelve tally panels, hard overhead light."""
    sc = K.new_scene(w, h, s, seed=61)
    K.set_world(0.46, (0.010, 0.030, 0.036))
    wall = K.mat_base("wall", (0.055, 0.068, 0.074), 0.68)
    floor = K.mat_rock("floor", (0.026, 0.032, 0.036), (0.075, 0.072, 0.065), scale=8)
    trim = K.mat_base("trim", (0.085, 0.100, 0.108), 0.44, metal=0.7)
    amber = K.mat_emit("amber", (1.0, 0.52, 0.18), 2.0)
    teal = K.mat_emit("teal", (0.10, 0.70, 0.76), 2.0)
    dim = K.mat_emit("dim", (0.34, 0.44, 0.48), 0.7)
    seat_mat = K.mat_base("seat", (0.020, 0.026, 0.030), 0.82)

    # Room shell.
    K.cube("back", (0, 11.0, 3.4), (9.4, 0.3, 4.4), wall)
    K.cube("left", (-9.4, 3.0, 3.4), (0.3, 8.4, 4.4), wall)
    K.cube("right", (9.4, 3.0, 3.4), (0.3, 8.4, 4.4), wall)
    K.cube("floor", (0, 3.0, -1.10), (9.5, 8.4, 0.22), floor)
    K.cube("ceil", (0, 3.0, 7.7), (9.5, 8.4, 0.22), wall)

    # Twelve tally panels: seven amber (surface), five teal (door).
    for i in range(12):
        col = amber if i < 7 else teal
        px = -5.5 + i * 1.0
        K.cube(f"tally{i}", (px, 10.58, 3.6), (0.26, 0.06, 0.40), col)
        K.cube(f"tallytrim{i}", (px, 10.62, 3.6), (0.38, 0.04, 0.54), trim)
    K.cube("plate", (0, 10.62, 2.3), (4.4, 0.05, 0.55), trim)
    K.cube("plate_line", (0, 10.56, 2.3), (4.1, 0.04, 0.05), dim)

    # Long table, four a side, one at the head.
    K.cube("table", (0, 4.2, 0.52), (6.2, 2.2, 0.10), trim, bevel=0.05)
    K.cube("table_leg", (0, 4.2, -0.30), (0.7, 1.4, 0.82), trim, bevel=0.04)
    for i in range(4):
        chair(f"chair_f{i}", (-4.2 + i * 2.8, 1.4, 0.05), 0.0, seat_mat)
        chair(f"chair_b{i}", (-3.0 + i * 2.0, 7.6, 0.05), math.pi, seat_mat)
    chair("chair_head", (0, 9.8, 0.05), math.pi, seat_mat)
    # Trays and cups left on the table.
    for i in range(5):
        K.cyl(f"cup{i}", (-3.0 + i * 1.5, 4.4 + 0.3 * (i % 2), 0.66), 0.09, 0.16,
              trim, verts=12)
    K.cube("tray", (1.4, 4.0, 0.64), (0.7, 0.45, 0.04), trim, bevel=0.02)

    # Console at the head, screens dark.
    K.cube("desk", (0, 9.2, 0.55), (2.0, 0.7, 0.7), trim, bevel=0.06)
    K.cube("desk_top", (0, 9.1, 1.24), (1.9, 0.6, 0.04),
           K.mat_emit("desk_glow", (0.20, 0.58, 0.64), 0.9))
    for i in range(3):
        K.cube(f"screen{i}", (-0.8 + i * 0.8, 9.3, 1.8), (0.32, 0.05, 0.26), dim,
               rot=(math.radians(-18), 0, 0))

    # Ceiling strip and pipes.
    K.cube("strip", (0, 3.2, 7.34), (0.45, 5.6, 0.06),
           K.mat_emit("stripmat", (0.50, 0.76, 0.82), 1.6))
    for i in range(3):
        K.cyl(f"pipe{i}", (0, -0.5 + i * 4, 6.9), 0.12, 16, trim,
              rot=(math.radians(90), 0, 0), verts=16)

    # Pendant over the table.
    K.cyl("pend", (0, 4.0, 6.9), 0.02, 1.4, trim, verts=8)
    K.cone("shade", (0, 4.0, 6.05), 0.55, 0.18, 0.4, trim, verts=20)
    K.sphere("bulb", (0, 4.0, 5.9), (0.14, 0.14, 0.14),
             K.mat_emit("bulb", (1.0, 0.72, 0.42), 3.0), seg=16, rings=8)
    K.point("pend_light", (0, 4.0, 5.6), 260, (1.0, 0.70, 0.42), 0.5)
    K.spot("overhead", (0, 3.6, 7.1), 1400, (0.82, 0.92, 1.0), 84, 0.75,
           target=(0, 4.0, 0.4))

    fog(0.026, (0.012, 0.046, 0.055), (30, 34, 18))
    motes(140, (7, 8, 4), (0, 3.0, 2.0), 0.016, color=(0.85, 0.88, 0.82),
          strength=0.7, seed=63)
    # Foreground chair, close to the lens and out of focus.
    chair("fg_chair", (3.6, -2.4, -0.7), math.radians(-24), seat_mat)
    K.light_rig((0, -8.5, 2.9), (0, 6.0, 2.0), fill=5000, rim=5000,
                rim_offset=(0, 4.0, 6.0), fill_color=(0.55, 0.75, 0.82))
    # Wall wash so the shell and table never fall to black.
    K.area("wash", (0, -4.0, 5.2), 900, (0.35, 0.55, 0.62), 9,
           target=(0, 8.0, 3.0))
    K.camera((0.0, -8.5, 2.9), (0.0, 6.0, 2.0), lens=30, focus=12.5, fstop=2.2)


def m_warden(w, h, s):
    """The Warden coiled before the seam, mostly silhouette with rim light."""
    sc = K.new_scene(w, h, s, seed=71)
    K.set_world(0.44, (0.006, 0.020, 0.028))
    hide = K.mat_hide("hide", (0.010, 0.018, 0.022), (0.036, 0.055, 0.058))
    rock = K.mat_rock("seamwall", (0.012, 0.020, 0.026), (0.070, 0.070, 0.065),
                      scale=2.4)

    K.rock_wall("wall", (0, 11.0, 3.0), (17, 2.6, 13), (0, 0, 0), rock,
                seed=3, strength=1.0)
    seam_mat = K.mat_emit("seam", (0.48, 0.96, 1.0), 3.4)
    jagged_seam("seam", 0.0, 9.2, -3.0, 9.5, 0.24, seam_mat, segs=15,
                jitter=0.24, seed=3)
    # Halo behind the seam so it lights the wall and the water, not just a line.
    K.cube("seam_halo", (0, 9.5, 3.0), (1.9, 0.12, 7.2),
           K.mat_emit("halo", (0.05, 0.26, 0.30), 0.8))
    K.area("seam_light", (0, 8.4, 3.0), 3200, (0.28, 0.90, 1.0), 3.0,
           target=(0, 0, 1.0))

    # Coiled body: a broad arc across the seam, head low right.
    pts = [(-10.5, 0.0, -6.0), (-7.2, 2.4, -2.5), (-3.6, 4.0, 1.2),
           (0.0, 3.6, 4.2), (3.6, 2.6, 5.2), (6.2, 1.9, 3.0),
           (7.8, 1.5, -1.0)]
    taper = [0.40, 0.80, 1.25, 1.55, 1.50, 1.20, 0.75]
    tube("body", pts, 1.00, hide, taper=taper)

    # Segment rings, each turned to the local tangent: reads as a coiled body.
    P = [Vector(p) for p in pts]
    for i in range(1, len(P) - 1):
        t = (P[i + 1] - P[i - 1]).normalized()
        r = 1.00 * taper[i] * 1.02
        K.torus(f"ring{i}", tuple(P[i]), r, 0.075, hide,
                rot=t.to_track_quat("Z", "Y").to_euler(), segs=32, rings=8)
    # Dorsal plates.
    for i, p in enumerate([(-7.2, 2.4, -2.5), (-3.6, 4.0, 1.2), (0.0, 3.6, 4.2),
                           (3.6, 2.6, 5.2), (6.2, 1.9, 3.0)]):
        K.cone(f"plate{i}", (p[0], p[1] + 0.85, p[2] + 1.05), 0.50, 0.04, 1.25,
               hide, rot=(math.radians(-15), 0, 0), verts=5)
    # Ventral tendrils hanging under the coil.
    for i, (x, z) in enumerate(((-4.6, 0.2), (-1.4, 2.6), (1.6, 3.6),
                                (4.4, 2.6))):
        tube(f"tendril{i}", [(x, 3.2, z), (x + 0.3, 2.6, z - 2.2),
                             (x - 0.2, 2.0, z - 4.6)], 0.06, hide,
             taper=[1.0, 0.7, 0.3])
    # Head, turned three-quarters toward the camera.
    K.sphere("head", (7.2, 1.2, -1.3), (1.70, 1.75, 1.45), hide, seg=48, rings=24)
    K.sphere("brow", (7.2, -0.1, 0.3), (1.45, 1.15, 0.70), hide, seg=32, rings=16,
             rot=(math.radians(-10), 0, 0))
    K.sphere("jaw", (8.0, 0.6, -2.3), (1.35, 1.30, 0.80), hide, seg=32, rings=16,
             rot=(math.radians(12), 0, 0))
    for sx in (-0.62, 0.62):
        K.sphere(f"eye{sx}", (7.2 + sx, -0.35, -1.0), (0.34, 0.26, 0.34),
                 K.mat_emit(f"eye{sx}", (1.0, 0.36, 0.20), 2.6), seg=24, rings=12)
        K.point(f"glow{sx}", (7.2 + sx, -0.9, -1.0), 26, (1.0, 0.34, 0.18), 0.3)
    for i in range(8):
        K.cone(f"tooth{i}", (7.2 + 0.24 * i, 0.2, -2.6), 0.06, 0.01, 0.34,
               K.mat_base(f"tooth{i}", (0.62, 0.60, 0.52), 0.4),
               rot=(math.radians(90), 0, math.radians(-20)), verts=6)

    fog(0.032, (0.010, 0.058, 0.078), (60, 70, 40))
    motes(340, (15, 12, 10), (0, 2, 1), 0.012, strength=1.0, seed=8)
    K.light_rig((0, -16.0, 2.2), (0.8, 2.2, 1.1), fill=5200, rim=11000,
                rim_offset=(-7.0, 1.0, 10.0))
    K.camera((0.0, -16.0, 2.2), (0.8, 2.2, 1.1), lens=37, focus=16.0, fstop=4.0)


def m_dawn(w, h, s):
    """Looking up through the trench mouth: a hole of daylight in dark rock."""
    sc = K.new_scene(w, h, s, seed=81)
    K.set_world(0.55, (0.015, 0.045, 0.058))
    rock = K.mat_rock("rock", (0.012, 0.022, 0.028), (0.075, 0.080, 0.076),
                      scale=2.2)

    # Dark rock ceiling with a ragged opening, seen from below.
    rnd = random.Random(5)
    for ring in range(3):
        for i in range(11):
            a = i / 11.0 * math.tau + ring * 0.31
            r = 10.5 + ring * 4.5 + rnd.uniform(-0.8, 0.8)
            K.ico(f"ceil{ring}_{i}", (math.cos(a) * r, math.sin(a) * r,
                                      32.0 + ring * 1.4 + rnd.uniform(-1, 1)),
                  (4.2 + rnd.uniform(0, 1.6), 4.2 + rnd.uniform(0, 1.6),
                   3.6 + rnd.uniform(0, 1.2)),
                  rock, subdiv=3, rot=(rnd.uniform(0, 3), rnd.uniform(0, 3), 0))
    # Daylight disc in the opening.
    K.cyl("hole", (0, 0, 33.0), 9.6, 0.3,
          K.mat_emit("daylight", (0.62, 0.84, 0.92), 1.2), verts=56)
    K.spot("sun", (0, 0, 32.4), 26000, (0.72, 0.90, 1.0), 70, 0.9,
           target=(0, 0, -18))
    K.area("dayfill", (0, 0, 30.0), 2600, (0.55, 0.80, 0.92), 14,
           target=(0, 0, 0))

    # Trench walls below, framing the shaft.
    K.boulders("wall", 14, (-16.0, -9.0), (-6.0, 8.0), (-16.0, -2.0),
               size=(4.2, 4.0, 5.5), mat=rock, seed=13, subdiv=3, bump=0.35)
    K.boulders("wall2", 14, (9.0, 16.0), (-6.0, 8.0), (-16.0, -2.0),
               size=(4.2, 4.0, 5.5), mat=rock, seed=17, subdiv=3, bump=0.35)
    K.boulders("shelf", 8, (-7.0, 7.0), (5.0, 10.0), (-18.0, -12.0),
               size=(3.0, 2.6, 2.6), mat=rock, seed=19, subdiv=3, bump=0.3)

    fog(0.013, (0.026, 0.092, 0.115), (60, 60, 80))
    motes(760, (18, 18, 28), (0, 0, 8), 0.017, color=(0.82, 0.93, 1.0),
          strength=1.4, seed=10)
    K.camera((0.0, -7.0, -17.0), (0.0, 0.0, 18.0), lens=30, roll=1.0)


def m_sever(w, h, s):
    """The seam dying: red, dust settling, cold light returning."""
    sc = K.new_scene(w, h, s, seed=91)
    K.set_world(0.46, (0.005, 0.016, 0.022))
    rock = K.mat_rock("rock", (0.014, 0.022, 0.028), (0.080, 0.082, 0.078), scale=2.0)

    K.rock_wall("wall", (0, 10.0, 2.0), (19, 2.4, 14), (0, 0, 0), rock,
                seed=4, strength=1.2)
    seam_mat = K.mat_emit("seam", (1.0, 0.16, 0.10), 2.0)
    jagged_seam("seam", 0.0, 8.2, -3.5, 9.0, 0.10, seam_mat, segs=18,
                jitter=0.16, seed=6)
    K.point("glow", (0, 6.4, 2.4), 120, K.RED, 1.0)
    # Rubble field.
    K.boulders("rub", 16, (-8.0, 8.0), (2.0, 7.0), (-4.6, -2.6),
               size=(0.9, 0.8, 0.75), mat=rock, seed=15, subdiv=2, bump=0.25)
    K.area("cold", (-8.0, -8.0, 10.0), 2200, (0.14, 0.32, 0.42), 8,
           target=(0, 3, 1))
    K.area("cold2", (7.0, -4.0, 8.0), 1400, (0.12, 0.28, 0.38), 6,
           target=(0, 3, 2))
    fog(0.034, (0.008, 0.026, 0.036), (50, 60, 34))
    motes(360, (15, 12, 10), (0, 2, 0), 0.010, color=(0.35, 0.45, 0.48),
          strength=0.8, seed=12)
    K.set_world(0.58, (0.006, 0.020, 0.028))
    K.light_rig((0, -20.0, 1.4), (0, 4.0, 1.2), fill=5000, rim=6000,
                rim_offset=(-7.0, -4.0, 9.0))
    K.camera((0.0, -20.0, 1.4), (0.0, 4.0, 1.2), lens=44)


MOTIFS = {
    "trench": m_trench,
    "beacon": m_beacon,
    "shard": m_shard,
    "ship": m_ship,
    "eye": m_eye,
    "vote": m_vote,
    "warden": m_warden,
    "dawn": m_dawn,
    "sever": m_sever,
}


def main():
    args = parse_args()
    if args.motif not in MOTIFS:
        raise SystemExit("unknown motif: " + args.motif)
    os.makedirs(args.out, exist_ok=True)
    MOTIFS[args.motif](args.width, args.height, args.samples)
    if args.exposure:
        bpy.context.scene.view_settings.exposure = args.exposure
    K.render(os.path.join(args.out, f"{args.motif}.png"))


if __name__ == "__main__":
    main()
