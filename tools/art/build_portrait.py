#!/usr/bin/env python3
"""Render character portraits for Abyssal Frontier.

Two subjects, three states each:

    kestrel 0 neutral | 1 strained | 2 resolved   (dive helmet bust)
    vale    0 clear   | 1 drifting | 2 fading     (holographic bust)

A helmet and a hologram avoid the uncanny valley that procedural human faces
fall into, and both fit the fiction: deep-sea pressure suits, and an AI that
lives in a guidance core.

    blender -b --factory-startup --python tools/art/build_portrait.py -- \
        --who kestrel --state 0 --size 1024 --samples 96

Output: <out>/<who>_<state>_raw.png (RGBA, transparent film).
Post-processing lives in compose.py (recipe "portrait").
"""
import argparse
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--who", required=True, choices=("kestrel", "vale"))
    p.add_argument("--state", type=int, default=0, choices=(0, 1, 2))
    p.add_argument("--size", type=int, default=1024)
    p.add_argument("--samples", type=int, default=96)
    p.add_argument("--out", default="/tmp/opencode/portraits")
    return p.parse_args(argv)


# ---------------------------------------------------------------- helpers

def wire(obj, thickness=0.012):
    """Turn a mesh into a hologram lattice."""
    bpy.context.view_layer.objects.active = obj
    m = obj.modifiers.new("wf", "WIREFRAME")
    m.thickness = thickness
    m.use_replace = True
    m.use_even_offset = True
    bpy.ops.object.modifier_apply(modifier=m.name)
    return obj


def glass(name, color, emit, strength=0.35, rough=0.06):
    mat = K.mat_base(name, color, rough, metal=0.85)
    bsdf = K._bsdf(mat)
    key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
    bsdf.inputs[key].default_value = (*emit, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return mat


def rim_frame(cam, target, cold=(0.22, 0.62, 0.78), key=(0.80, 0.90, 1.0)):
    """Portrait lighting: soft key, hard cold rim, dark surround."""
    K.area("key", (-2.4, -3.2, 2.6), 1700, key, 2.6, target=target)
    K.area("rim_r", (2.8, 3.0, 2.0), 3200, cold, 2.0, target=target)
    K.area("rim_l", (-3.0, 2.2, 0.9), 1100, cold, 1.8, target=target)
    K.area("fill", (0.0, -2.0, -1.6), 160, (0.20, 0.35, 0.40), 4.0,
           target=target)


# ---------------------------------------------------------------- kestrel

def build_kestrel(state):
    sc = K.new_scene(1024, 1024, 96, seed=101)
    sc.render.film_transparent = True
    K.set_world(0.10, (0.003, 0.010, 0.014))

    suit = K.mat_base("suit", (0.020, 0.028, 0.032), 0.62, metal=0.15)
    shell = K.mat_base("shell", (0.028, 0.034, 0.038), 0.46, metal=0.8)
    rubber = K.mat_base("rubber", (0.012, 0.016, 0.018), 0.80)
    steel = K.mat_base("steel", (0.060, 0.068, 0.073), 0.36, metal=0.95)
    bolt = K.mat_base("bolt", (0.20, 0.21, 0.21), 0.38, metal=1.0)

    lamp_col = (1.0, 0.42, 0.12) if state != 1 else (1.0, 0.12, 0.08)
    lamp_on = 2.4 if state != 2 else 0.0
    visor_glow = (0.06, 0.30, 0.34) if state != 2 else (0.04, 0.10, 0.12)

    visor = glass("visor", (0.004, 0.014, 0.020), visor_glow, 0.30, 0.03)

    # Shoulders and collar.
    K.sphere("shoulders", (0, 0.10, -1.00), (1.10, 0.62, 0.62), suit,
             seg=64, rings=32)
    K.cyl("collar", (0, 0.02, -0.46), 0.47, 0.34, suit, verts=48)
    K.cyl("collar_ring", (0, 0.02, -0.27), 0.50, 0.075, steel, verts=48)
    K.torus("neck_seal", (0, 0.02, -0.21), 0.36, 0.055, rubber)

    # Helmet.
    K.sphere("helmet", (0, 0.0, 0.52), (0.58, 0.61, 0.63), shell,
             seg=72, rings=36)
    K.torus("helmet_band", (0, 0.0, 0.52), 0.605, 0.032, steel)
    K.sphere("visor", (0, -0.345, 0.47), (0.43, 0.28, 0.35), visor,
             seg=64, rings=32)
    rim = K.torus("visor_rim", (0, -0.40, 0.47), 0.445, 0.042, steel,
                  rot=(math.radians(90), 0, 0), segs=64, rings=12)
    rim.scale = (1.0, 1.0, 0.84)
    # Brow plate and chin guard.
    K.cube("brow", (0, -0.44, 0.80), (0.40, 0.075, 0.085), steel,
           rot=(0.22, 0, 0), bevel=0.03)
    K.cube("chin", (0, -0.40, 0.10), (0.30, 0.095, 0.11), steel,
           rot=(-0.16, 0, 0), bevel=0.03)
    # Temple lamps.
    for sx in (-1, 1):
        K.cyl(f"lamp_housing{sx}", (0.575 * sx, -0.20, 0.63), 0.085, 0.075,
              steel, rot=(math.radians(90), 0, 0), verts=24)
        if lamp_on > 0:
            K.cyl(f"lamp{sx}", (0.575 * sx, -0.235, 0.63), 0.055, 0.02,
                  K.mat_emit(f"lampmat{sx}", lamp_col, lamp_on),
                  rot=(math.radians(90), 0, 0), verts=20)
            K.point(f"lamp_glow{sx}", (0.575 * sx, -0.36, 0.63), 18,
                    lamp_col, 0.12)
    # Bolts around the collar.
    for i in range(10):
        a = i / 10.0 * math.tau
        K.sphere(f"bolt{i}", (math.cos(a) * 0.50, math.sin(a) * 0.50 + 0.02, -0.27),
                 (0.028, 0.028, 0.028), bolt, seg=12, rings=6)
    # Hoses from the collar to the back.
    K.tube = None  # not used; tubes are curves below
    for sx in (-1, 1):
        cu = bpy.data.curves.new(f"hose{sx}", "CURVE")
        cu.dimensions = "3D"
        sp = cu.splines.new("BEZIER")
        pts = [(0.30 * sx, 0.28, -0.34), (0.55 * sx, 0.55, -0.60),
               (0.62 * sx, 0.45, -0.95), (0.50 * sx, 0.25, -1.15)]
        sp.bezier_points.add(len(pts) - 1)
        for bp, p in zip(sp.bezier_points, pts):
            bp.co = p
            bp.handle_left_type = "AUTO"
            bp.handle_right_type = "AUTO"
        cu.bevel_depth = 0.045
        cu.bevel_resolution = 4
        o = bpy.data.objects.new(f"hose{sx}", cu)
        bpy.context.collection.objects.link(o)
        o.data.materials.append(rubber)
    # Chest plate and straps.
    K.cube("chest", (0, -0.34, -0.78), (0.36, 0.09, 0.20), shell,
           rot=(0.10, 0, 0), bevel=0.05)
    K.cube("chest_bar", (0, -0.42, -0.78), (0.30, 0.03, 0.04),
           K.mat_emit("bar", (0.30, 0.75, 0.80), 0.9))
    for sx in (-1, 1):
        K.cube(f"strap{sx}", (0.22 * sx, -0.30, -0.62), (0.06, 0.08, 0.30),
               rubber, rot=(0, 0.15 * sx, 0))
    # Helmet detail: brow bolts, chin vents, comms stub.
    for i in range(5):
        K.sphere(f"bbolt{i}", (-0.24 + i * 0.12, -0.505, 0.845),
                 (0.020, 0.020, 0.020), bolt, seg=10, rings=5)
    for i in range(3):
        K.cyl(f"vent{i}", (-0.10 + i * 0.10, -0.49, 0.060), 0.028, 0.06, rubber,
              rot=(math.radians(90), 0, 0), verts=10)
    K.cyl("comm", (0.60, 0.05, 0.72), 0.022, 0.34, steel,
          rot=(math.radians(12), 0, math.radians(-18)), verts=10)
    K.sphere("comm_tip", (0.665, 0.02, 0.90), (0.032, 0.032, 0.032),
             K.mat_emit("comm_mat", (0.9, 0.4, 0.12), 1.6), seg=12, rings=6)

    # Shoulder patch (unit marking).
    K.cube("patch", (-0.62, -0.30, -0.92), (0.16, 0.04, 0.09),
           K.mat_emit("patchmat", (0.85, 0.55, 0.18), 0.5),
           rot=(0, 0.2, 0.3), bevel=0.02)

    rim_frame(None, (0, 0, 0.35), cold=(0.20, 0.60, 0.78),
              key=(0.78, 0.90, 1.0))
    if state == 1:
        K.area("alert", (1.4, -2.2, 0.4), 700, (1.0, 0.16, 0.10), 2.0,
               target=(0, 0, 0.5))
        K.point("alert_glow", (0.0, -1.0, 0.58), 22, (1.0, 0.14, 0.08), 0.4)
    if state == 2:
        K.area("warm", (-1.2, -2.6, -0.6), 900, (1.0, 0.62, 0.30), 3.0,
               target=(0, 0, 0.0))
    K.marine_snow(120, (1.8, 1.2, 1.8), (0, -0.4, 0.4), 0.0035,
                  K.mat_emit("mote", (0.55, 0.78, 0.85), 0.7), seed=7)

    roll = -3.0 if state == 1 else 0.0
    K.camera((0.0, -4.2, 0.30), (0.0, 0.0, 0.28), lens=76, roll=roll,
             focus=4.6, fstop=3.2)
    return sc


# ---------------------------------------------------------------- vale

def build_vale(state):
    sc = K.new_scene(1024, 1024, 96, seed=202)
    sc.render.film_transparent = True
    K.set_world(0.18, (0.003, 0.010, 0.014))

    strength = 1.8 if state == 0 else (1.2 if state == 1 else 0.7)
    hue = (0.35, 0.92, 1.0) if state != 2 else (1.0, 0.62, 0.28)
    holo = K.mat_emit("holo", hue, strength)
    holo_dim = K.mat_emit("holo_dim", hue, strength * 0.35)

    # Head, jaw, neck and shoulders as a lattice.
    head = K.ico("head", (0, 0, 0.58), (0.42, 0.44, 0.54), holo, subdiv=3)
    wire(head, 0.010)
    jaw = K.ico("jaw", (0, -0.08, 0.28), (0.30, 0.30, 0.24), holo, subdiv=2)
    wire(jaw, 0.008)
    K.cyl("neck", (0, 0.0, -0.05), 0.145, 0.42, holo, verts=24)
    wire(bpy.data.objects["neck"], 0.008)
    sh = K.ico("shoulders", (0, 0.02, -0.72), (0.78, 0.40, 0.34), holo_dim,
               subdiv=2)
    wire(sh, 0.007)

    # Horizontal scan slices cutting through the bust.
    rnd = random.Random(9)
    for i in range(16):
        z = -0.95 + i * 0.13
        w = 0.62 if z < 0.1 else 0.5
        K.cube(f"slice{i}", (rnd.uniform(-0.03, 0.03), rnd.uniform(-0.02, 0.02), z),
               (w * 0.34, 0.13, 0.0028), holo_dim,
               rot=(0, 0, rnd.uniform(-0.04, 0.04)))
    # Core, projector ring and beam.
    K.sphere("core", (0, 0.0, 0.55), (0.07, 0.07, 0.09),
             K.mat_emit("coremat", hue, strength * 2.2), seg=24, rings=12)
    ring = K.torus("ring", (0, 0.0, -1.12), 0.52, 0.028, holo, segs=64)
    K.torus("ring2", (0, 0.0, -1.12), 0.44, 0.012, holo_dim, segs=64)
    for i in range(10):
        a = i / 10.0 * math.tau
        K.cube(f"spoke{i}", (math.cos(a) * 0.26, math.sin(a) * 0.26, -1.12),
               (0.26, 0.012, 0.006), holo_dim, rot=(0, 0, a))


    # Rising data motes.
    K.marine_snow(260, (0.9, 0.9, 1.6), (0, 0, -0.1), 0.006,
                  K.mat_emit("mote", hue, strength * 0.8), seed=11)

    K.area("back", (1.6, 2.4, 2.2), 1800, hue, 2.5, target=(0, 0, 0.4))
    K.area("fill", (0, -2.4, 0.2), 220, (0.30, 0.60, 0.70), 4.0,
           target=(0, 0, 0.4))
    K.point("under", (0, 0, -1.05), 60, hue, 0.4)
    K.camera((0.0, -4.4, 0.28), (0.0, 0.0, 0.20), lens=74, focus=4.4,
             fstop=3.5)
    return sc


# ---------------------------------------------------------------- main

def main():
    a = parse_args()
    os.makedirs(a.out, exist_ok=True)
    if a.who == "kestrel":
        sc = build_kestrel(a.state)
    else:
        sc = build_vale(a.state)
    sc.render.resolution_x = a.size
    sc.render.resolution_y = a.size
    sc.render.resolution_percentage = 100
    sc.eevee.taa_render_samples = a.samples
    sc.render.film_transparent = True
    sc.render.image_settings.color_mode = "RGBA"
    path = os.path.join(a.out, f"{a.who}_{a.state}_raw.png")
    K.render(path)


if __name__ == "__main__":
    main()
