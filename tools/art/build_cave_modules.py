#!/usr/bin/env python3
"""Build the authored cave kit: rooms and props for the 3D trench.

    python3 tools/art/build_cave_modules.py

Rooms are bottle-shaped: a neck at y=0 with radius 8 (scaled per placement to
match the corridor radius), flaring to a wide chamber and closing at the far
end. The corridor tube overlaps the neck, so there is no visible seam.

Props are small authored clusters placed by CaveAssembler. Blender +Y maps to
Godot -Z, so rooms extend forward (-Z) from their origin.
"""
import argparse
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402

TAU = math.tau


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def add_color(me, value=(0.72, 0.76, 0.78, 1.0)):
    ca = me.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    for d in ca.data:
        d.color = value
    try:
        me.color_attributes.active_color = ca
        me.color_attributes.render_color_index = 0
    except Exception:
        pass


def room(name, profile, segs=56, seed=1, noise=0.11):
    rnd = random.Random(seed)
    verts = []
    faces = []
    rings = []
    for (y, r) in profile:
        ring = []
        for i in range(segs):
            a = TAU * i / segs
            n = (math.sin(a * 3.0 + y * 0.55) * 0.55
                 + math.sin(a * 7.0 - y * 0.33) * 0.30
                 + rnd.uniform(-0.15, 0.15))
            rr = r * (1.0 + noise * n)
            ring.append(len(verts))
            verts.append((math.cos(a) * rr, y, math.sin(a) * rr))
        rings.append(ring)
    for j in range(len(rings) - 1):
        for i in range(segs):
            i2 = (i + 1) % segs
            faces.append((rings[j][i], rings[j][i2], rings[j + 1][i2],
                          rings[j + 1][i]))
    cap_y = profile[-1][0] + profile[-1][1] * 0.25
    cidx = len(verts)
    verts.append((0.0, cap_y, 0.0))
    for i in range(segs):
        i2 = (i + 1) % segs
        faces.append((rings[-1][i], rings[-1][i2], cidx))
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    add_color(me)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    mat = K.mat_base(name + "_rock", (0.30, 0.36, 0.38), 0.95)
    me.materials.append(mat)

    # Dress the chamber at build time: rubble on the floor, boulders on the
    # walls and stalactites from the ceiling all sit on the real profile
    # surface, so nothing floats in the middle of the room.
    parts = [ob]
    for j in range(1, len(profile) - 2):
        y, r = profile[j]

        for k in range(3):
            a = -math.pi * 0.5 + rnd.uniform(-0.65, 0.65)
            sc = rnd.uniform(0.5, 1.5)
            parts.append(K.ico(
                "rubble_%d_%d" % (j, k),
                (math.cos(a) * r * 0.92, y + rnd.uniform(-0.6, 0.6),
                 math.sin(a) * r * 0.92),
                (sc * 1.3, sc * 0.85, sc), mat, subdiv=1,
                rot=(rnd.uniform(0, TAU), rnd.uniform(0, TAU), 0)))

        for k in range(2):
            a = rnd.uniform(0.3, TAU - 0.3)
            sc = rnd.uniform(0.55, 1.25)
            parts.append(K.ico(
                "wallrock_%d_%d" % (j, k),
                (math.cos(a) * r * 0.93, y, math.sin(a) * r * 0.93),
                (sc, sc * 0.7, sc * 1.15), mat, subdiv=1,
                rot=(rnd.uniform(0, TAU), rnd.uniform(0, TAU), 0)))

        ceil_a = math.pi * 0.5 + rnd.uniform(-0.45, 0.45)
        h = rnd.uniform(1.2, 3.4)
        base_r = rnd.uniform(0.16, 0.32)
        parts.append(K.cone(
            "drip_%d" % j,
            (math.cos(ceil_a) * r * 0.97, y,
             math.sin(ceil_a) * r * 0.97 - h * 0.5),
            base_r, 0.02, h, mat, rot=(math.pi, 0, 0), verts=6))
    return join(parts, name)


def join(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    return ob


def prop_stalactites():
    rnd = random.Random(5)
    mat = K.mat_base("stalactite", (0.24, 0.28, 0.29), 0.9)
    objs = []
    for i in range(6):
        x = rnd.uniform(-1.4, 1.4)
        y = rnd.uniform(-1.4, 1.4)
        h = rnd.uniform(1.0, 3.4)
        c = K.cone(f"s{i}", (x, y, -h * 0.5), rnd.uniform(0.16, 0.34), 0.02, h,
                   mat, verts=7)
        objs.append(c)
    return join(objs, "prop_stalactites")


def prop_boulders():
    rnd = random.Random(9)
    mat = K.mat_base("boulder", (0.26, 0.31, 0.32), 0.95)
    objs = []
    for i in range(5):
        x = rnd.uniform(-1.6, 1.6)
        y = rnd.uniform(-1.6, 1.6)
        s = rnd.uniform(0.35, 1.0)
        o = K.ico(f"b{i}", (x, y, s * 0.45), (s * 1.3, s * 0.9, s), mat,
                  subdiv=2)
        objs.append(o)
    return join(objs, "prop_boulders")


def prop_kelp():
    rnd = random.Random(13)
    mat = K.mat_base("kelp", (0.07, 0.24, 0.14), 0.7)
    mat.use_backface_culling = False
    objs = []
    for i in range(5):
        h = rnd.uniform(2.0, 4.5)
        ox = rnd.uniform(-0.6, 0.6)
        oy = rnd.uniform(-0.6, 0.6)
        verts = []
        faces = []
        segs = 8
        for s in range(segs + 1):
            t = s / float(segs)
            w = 0.16 * (1.0 - t) ** 0.65 + 0.015
            bend = math.sin(t * math.pi * 1.3) * 0.22
            verts.append((-w + ox, oy + bend, t * h))
            verts.append((w + ox, oy + bend, t * h))
        for s in range(segs):
            a = 2 * s
            faces.append((a, a + 1, a + 3, a + 2))
        me = bpy.data.meshes.new("kelp_%d" % i)
        me.from_pydata(verts, [], faces)
        me.update()
        ob = bpy.data.objects.new("kelp_%d" % i, me)
        bpy.context.collection.objects.link(ob)
        ob.data.materials.append(mat)
        objs.append(ob)
    return join(objs, "prop_kelp")


def prop_coral():
    rnd = random.Random(17)
    mat = K.mat_base("coral", (0.50, 0.24, 0.36), 0.65)
    objs = []
    for i in range(6):
        h = rnd.uniform(0.6, 1.8)
        x = rnd.uniform(-0.7, 0.7)
        y = rnd.uniform(-0.7, 0.7)
        c = K.cone(f"c{i}", (x, y, h * 0.5), 0.12, 0.03, h, mat, verts=6)
        c.rotation_euler = (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4),
                            rnd.uniform(0, TAU))
        objs.append(c)
    return join(objs, "prop_coral")


def export(path):
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(path),
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    print("wrote", path)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="abyssal_frontier/assets/models/cave")
    a = ap.parse_args(argv)
    os.makedirs(a.out, exist_ok=True)

    rooms = {
        # Chamber profiles: the neck is always 8 so the assembler can scale it
        # to the corridor; the body is ~1.4x that, not a hangar.
        "room_shard": [(0, 8), (2.0, 9.0), (4.0, 10.2), (11.0, 10.8),
                       (15.0, 9.6), (17.5, 6.5), (19.5, 3.0)],
        "room_gate": [(0, 8), (2.0, 8.8), (4.0, 9.8), (10.0, 10.0),
                      (13.0, 9.0), (15.0, 6.0), (16.5, 2.0)],
        "room_entry": [(0, 8), (2.0, 8.6), (4.0, 9.4), (9.0, 9.4),
                       (11.0, 8.2), (12.5, 5.0), (14.0, 1.5)],
    }
    for i, (name, profile) in enumerate(rooms.items()):
        reset()
        room(name, profile, seed=31 + i)
        export(os.path.join(a.out, name + ".glb"))

    props = {
        "prop_stalactites": prop_stalactites,
        "prop_boulders": prop_boulders,
        "prop_kelp": prop_kelp,
        "prop_coral": prop_coral,
    }
    for name, fn in props.items():
        reset()
        fn()
        export(os.path.join(a.out, name + ".glb"))

    print("kit complete")


if __name__ == "__main__":
    main()
