#!/usr/bin/env python3
"""Build and export the trench angler.

    blender -b --factory-startup --python tools/art/build_angler3d.py -- \
        --out abyssal_frontier/assets/models/angler3d.glb

Blender axes: nose +Y, up +Z. The glTF exporter maps +Y to -Z, so the fish
arrives in Godot facing forward.

The body is lofted from elliptical sections (laterally compressed, heavy
jaw), with a hinged lower jaw, a lofted tail on its own empty, plate-built
fins, an illicium with a glowing esca, and teeth along both jaw lines.

Jaw / Tail / Lure are separate empties so GDScript animates them without a
skeleton. Overall length is about 2.4 m: clearly shorter than the 3.6 m boat.
"""
import argparse
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenekit as K  # noqa: E402

TAU = math.tau


def args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="abyssal_frontier/assets/models/angler3d.glb")
    return p.parse_args(argv)


def recalc(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    return obj


def mesh_object(name, verts, faces, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    if mat:
        me.materials.append(mat)
    recalc(ob)
    return ob


def loft(name, sections, segs, mat, cap_front=True, cap_back=True):
    """sections: [(y, half_width, half_height, z_centre), ...] nose to tail."""
    verts = []
    faces = []
    rings = []
    for (y, w, h, zc) in sections:
        ring = []
        for i in range(segs):
            a = TAU * i / segs
            ring.append(len(verts))
            verts.append((math.cos(a) * w, y, zc + math.sin(a) * h))
        rings.append(ring)

    for r in range(len(rings) - 1):
        for i in range(segs):
            j = (i + 1) % segs
            faces.append((rings[r][i], rings[r][j], rings[r + 1][j],
                          rings[r + 1][i]))

    if cap_front:
        c = len(verts)
        y, w, h, zc = sections[0]
        verts.append((0.0, y, zc))
        for i in range(segs):
            j = (i + 1) % segs
            faces.append((rings[0][j], rings[0][i], c))
    if cap_back:
        c = len(verts)
        y, w, h, zc = sections[-1]
        verts.append((0.0, y, zc))
        for i in range(segs):
            j = (i + 1) % segs
            faces.append((rings[-1][i], rings[-1][j], c))

    ob = mesh_object(name, verts, faces, mat)
    smooth(ob)
    return ob


def plate(name, pts, normal, thickness, mat):
    """A flat fin polygon extruded a couple of centimetres along its normal."""
    n = Vector(normal).normalized() * thickness * 0.5
    front = [tuple(Vector(p) + n) for p in pts]
    back = [tuple(Vector(p) - n) for p in pts]
    verts = front + back
    k = len(pts)
    faces = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))]
    for i in range(k):
        j = (i + 1) % k
        faces.append((i, j, k + j, k + i))
    ob = mesh_object(name, verts, faces, mat)
    smooth(ob)
    return ob


def empty(name, loc):
    o = bpy.data.objects.new(name, None)
    o.location = loc
    bpy.context.collection.objects.link(o)
    return o


def parent_to(child, parent):
    # matrix_world is only valid after an update; snapshot the child, reparent,
    # then restore so the mesh does not jump by the parent's offset.
    bpy.context.view_layer.update()
    world = child.matrix_world.copy()
    child.parent = parent
    child.matrix_parent_inverse = parent.matrix_world.inverted()
    child.matrix_world = world


def strut(name, a, b, r0, r1, mat, verts=8):
    va, vb = Vector(a), Vector(b)
    d = vb - va
    o = K.cone(name, tuple((va + vb) * 0.5), r1, r0, d.length, mat, verts=verts)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o


def build():
    K.new_scene(256, 256, 8, seed=2)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)

    hide = K.mat_base("angler_hide", (0.030, 0.048, 0.052), 0.52)
    belly = K.mat_base("angler_belly", (0.070, 0.090, 0.090), 0.58)
    fin = K.mat_base("angler_fin", (0.045, 0.075, 0.078), 0.62)
    mouth = K.mat_base("angler_mouth", (0.006, 0.010, 0.012), 0.80)
    bone = K.mat_base("angler_tooth", (0.620, 0.600, 0.520), 0.40)
    eye = K.mat_emit("angler_eye", (1.0, 0.42, 0.18), 3.2)
    esca = K.mat_emit("angler_esca", (0.45, 0.95, 1.0), 6.0)

    # ---- body ------------------------------------------------------------
    body_sections = [
        (1.10, 0.020, 0.020, 0.020),
        (1.00, 0.090, 0.070, 0.020),
        (0.85, 0.170, 0.150, 0.030),
        (0.62, 0.240, 0.220, 0.040),
        (0.35, 0.270, 0.270, 0.040),
        (0.05, 0.240, 0.260, 0.030),
        (-0.25, 0.180, 0.210, 0.020),
        (-0.55, 0.110, 0.140, 0.010),
        (-0.75, 0.060, 0.090, 0.000),
    ]
    loft("body", body_sections, 18, hide, cap_back=False)

    # Pale belly: a shallow loft tucked under the body.
    loft("belly", [
        (0.80, 0.020, 0.012, -0.120),
        (0.60, 0.120, 0.030, -0.170),
        (0.30, 0.140, 0.035, -0.190),
        (0.00, 0.110, 0.030, -0.185),
        (-0.35, 0.060, 0.020, -0.150),
        (-0.62, 0.025, 0.012, -0.100),
    ], 14, belly)

    # ---- tail on its own empty ------------------------------------------
    tail_pivot = empty("Tail", (0.0, -0.72, 0.0))
    tail = loft("tail", [
        (-0.72, 0.058, 0.088, 0.000),
        (-0.86, 0.036, 0.055, 0.000),
        (-0.98, 0.016, 0.022, 0.000),
    ], 14, hide, cap_front=False)
    parent_to(tail, tail_pivot)
    caudal = plate("caudal", [
        (0.0, -0.95, 0.02), (0.0, -1.28, 0.34), (0.0, -1.16, 0.03),
        (0.0, -1.28, -0.30), (0.0, -0.95, -0.03),
    ], (1.0, 0.0, 0.0), 0.030, fin)
    parent_to(caudal, tail_pivot)

    # ---- hinged lower jaw ------------------------------------------------
    jaw_pivot = empty("Jaw", (0.0, 0.34, -0.10))
    jaw = loft("jaw", [
        (0.98, 0.018, 0.018, -0.120),
        (0.86, 0.105, 0.035, -0.150),
        (0.62, 0.170, 0.045, -0.195),
        (0.40, 0.160, 0.045, -0.205),
    ], 14, hide, cap_front=True, cap_back=True)
    parent_to(jaw, jaw_pivot)
    jaw_pivot.rotation_euler = (math.radians(-14.0), 0.0, 0.0)

    # Throat: dark interior so the open mouth reads as a cavity.
    throat = loft("throat", [
        (0.92, 0.015, 0.012, -0.080),
        (0.75, 0.090, 0.035, -0.105),
        (0.55, 0.130, 0.045, -0.120),
        (0.40, 0.110, 0.040, -0.120),
    ], 12, mouth)
    parent_to(throat, jaw_pivot)

    # Teeth: upper row on the body, lower row on the jaw.
    for i in range(9):
        t = i / 8.0
        y = 0.96 - t * 0.44
        x = 0.020 + math.sin(t * math.pi) * 0.150
        h = 0.055 + math.sin(t * math.pi) * 0.085
        for sx in (-1, 1):
            K.cone(f"tooth_u{i}_{sx}", (x * sx, y, -0.175 - h * 0.5),
                   0.011, 0.002, h, bone,
                   rot=(math.radians(180), 0, 0), verts=6)
    for i in range(7):
        t = i / 6.0
        y = 0.94 - t * 0.46
        x = 0.018 + math.sin(t * math.pi) * 0.120
        h = 0.050 + math.sin(t * math.pi) * 0.070
        for sx in (-1, 1):
            tooth = K.cone(f"tooth_l{i}_{sx}", (x * sx, y, -0.20 + h * 0.5),
                           0.010, 0.002, h, bone, verts=6)
            parent_to(tooth, jaw_pivot)

    # ---- eyes ------------------------------------------------------------
    for sx in (-1, 1):
        K.sphere(f"eye{sx}", (0.145 * sx, 0.74, 0.115),
                 (0.048, 0.048, 0.048), eye, seg=16, rings=8)
        K.sphere(f"pupil{sx}", (0.160 * sx, 0.762, 0.115),
                 (0.022, 0.010, 0.022), mouth, seg=12, rings=6)

    # ---- fins ------------------------------------------------------------
    dorsal = plate("dorsal", [
        (0.0, 0.05, 0.290), (0.0, -0.18, 0.380), (0.0, -0.46, 0.300),
        (0.0, -0.62, 0.190), (0.0, -0.50, 0.170), (0.0, -0.10, 0.250),
    ], (1.0, 0.0, 0.0), 0.026, fin)

    plate("anal", [
        (0.0, -0.24, -0.230), (0.0, -0.46, -0.320), (0.0, -0.66, -0.190),
        (0.0, -0.60, -0.140), (0.0, -0.34, -0.180),
    ], (1.0, 0.0, 0.0), 0.024, fin)

    for sx in (-1, 1):
        plate(f"pectoral{sx}", [
            (0.150 * sx, 0.10, -0.040),
            (0.330 * sx, -0.02, -0.090),
            (0.420 * sx, -0.26, -0.020),
            (0.250 * sx, -0.20, 0.020),
        ], (0.0, 0.0, 1.0), 0.022, fin)
        plate(f"pelvic{sx}", [
            (0.075 * sx, 0.08, -0.185),
            (0.150 * sx, -0.10, -0.255),
            (0.070 * sx, -0.24, -0.215),
        ], (0.0, 0.0, 1.0), 0.018, fin)

    # ---- gill slits and lateral line ------------------------------------
    for sx in (-1, 1):
        for i in range(3):
            y = 0.30 - i * 0.055
            plate(f"gill{sx}_{i}", [
                (0.250 * sx, y, 0.080),
                (0.245 * sx, y - 0.020, 0.020),
                (0.238 * sx, y - 0.030, -0.060),
                (0.244 * sx, y - 0.006, -0.030),
            ], (1.0, 0.0, 0.0), 0.008, mouth)
        for i in range(5):
            y = 0.15 - i * 0.13
            K.sphere(f"line{sx}_{i}", (0.205 * sx, y, 0.020),
                     (0.012, 0.012, 0.012), belly, seg=8, rings=4)

    # ---- illicium (lure) -------------------------------------------------
    lure_pivot = empty("Lure", (0.0, 0.60, 0.29))
    stalk_pts = [(0.0, 0.60, 0.29), (0.0, 0.78, 0.44), (0.0, 1.02, 0.46),
                 (0.0, 1.22, 0.36)]
    for i in range(len(stalk_pts) - 1):
        s = strut(f"stalk{i}", stalk_pts[i], stalk_pts[i + 1],
                  0.020 - i * 0.004, 0.016 - i * 0.004, hide, 8)
        parent_to(s, lure_pivot)
    bulb = K.sphere("esca", (0.0, 1.26, 0.34), (0.060, 0.060, 0.060), esca,
                    seg=16, rings=8)
    parent_to(bulb, lure_pivot)
    for i in range(3):
        a = TAU * i / 3.0
        barb = K.cone(f"barb{i}", (math.cos(a) * 0.045, 1.26 + math.sin(a) * 0.02,
                                   0.34 + math.sin(a) * 0.045),
                      0.008, 0.001, 0.05, hide, verts=5)
        parent_to(barb, lure_pivot)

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
