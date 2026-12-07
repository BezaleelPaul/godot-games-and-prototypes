#!/usr/bin/env python3
"""Build, rig and export the trench angler.

    blender -b --factory-startup --python tools/art/build_angler3d.py -- \
        --out abyssal_frontier/assets/models/angler3d.glb

Blender axes: nose +Y, up +Z. The glTF exporter maps +Y to -Z, so the fish
arrives in Godot facing forward.

The body is lofted from elliptical sections. Instead of parenting rigid chunks
to empties, the fish is skinned to a six-bone spine with linear weights along
the body axis (a tail chunk on a pivot is what made the old one look like it
was folding through itself), plus a jaw bone and a lure bone.

Two actions are baked and exported:
    Swim  48 frames, one full travelling wave, loops seamlessly
    Bite  22 frames, jaw opens and closes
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

# Spine joints from the head end to the tail, in metres along +Y.
JOINTS = [0.95, 0.55, 0.20, -0.15, -0.45, -0.72, -0.98]
BONES = ["spine_%d" % i for i in range(len(JOINTS) - 1)]

SWIM_FRAMES = 48
BITE_FRAMES = 22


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


def strut(name, a, b, r0, r1, mat, verts=8):
    va, vb = Vector(a), Vector(b)
    d = vb - va
    o = K.cone(name, tuple((va + vb) * 0.5), r1, r0, d.length, mat, verts=verts)
    o.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    return o


# ---------------------------------------------------------------- rigging


def build_armature():
    arm_data = bpy.data.armatures.new("angler_rig")
    arm = bpy.data.objects.new("angler_rig", arm_data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")

    prev = None
    for i in range(len(JOINTS) - 1):
        b = arm_data.edit_bones.new(BONES[i])
        b.head = (0.0, JOINTS[i], 0.0)
        b.tail = (0.0, JOINTS[i + 1], 0.0)
        if prev is not None:
            b.parent = prev
            b.use_connect = True
        prev = b

    jaw = arm_data.edit_bones.new("jaw")
    jaw.head = (0.0, 0.34, -0.10)
    jaw.tail = (0.0, 0.95, -0.16)
    jaw.parent = arm_data.edit_bones[BONES[0]]

    lure = arm_data.edit_bones.new("lure")
    lure.head = (0.0, 0.60, 0.29)
    lure.tail = (0.0, 1.05, 0.44)
    lure.parent = arm_data.edit_bones[BONES[0]]

    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    return arm


def skin(obj, arm, forced_bone=None):
    """Linear weights along the body axis; a rigid part uses one bone."""
    if forced_bone is not None:
        vg = obj.vertex_groups.new(name=forced_bone)
        vg.add([v.index for v in obj.data.vertices], 1.0, "REPLACE")
    else:
        groups = [obj.vertex_groups.new(name=n) for n in BONES]
        mw = obj.matrix_world
        for v in obj.data.vertices:
            y = (mw @ v.co).y
            if y >= JOINTS[0]:
                i, t = 0, 0.0
            elif y <= JOINTS[-1]:
                i, t = len(BONES) - 1, 0.0
            else:
                i = 0
                for k in range(len(JOINTS) - 1):
                    if JOINTS[k] >= y >= JOINTS[k + 1]:
                        i = k
                        span = JOINTS[k] - JOINTS[k + 1]
                        t = (JOINTS[k] - y) / span if span > 1e-6 else 0.0
                        break
            groups[i].add([v.index], 1.0 - t, "REPLACE")
            if i + 1 < len(groups) and t > 0.0:
                groups[i + 1].add([v.index], t, "REPLACE")

    mod = obj.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    obj.parent = arm
    obj.matrix_parent_inverse = arm.matrix_world.inverted()


def bake_swim(arm):
    arm.animation_data_create()
    act = bpy.data.actions.new("Swim")
    arm.animation_data.action = act
    for f in range(1, SWIM_FRAMES + 1):
        phase = TAU * (f - 1) / SWIM_FRAMES
        for i, name in enumerate(BONES):
            pb = arm.pose.bones[name]
            # Amplitude grows toward the tail: a travelling wave, not a hinge.
            amp = 0.05 + 0.052 * i
            pb.rotation_euler = (0.0, 0.0, amp * math.sin(phase - i * 0.75))
            pb.keyframe_insert("rotation_euler", frame=f)
        lure = arm.pose.bones["lure"]
        lure.rotation_euler = (0.10 * math.sin(phase),
                               0.0, 0.14 * math.sin(phase + 0.6))
        lure.keyframe_insert("rotation_euler", frame=f)
    act.use_fake_user = True
    return act


def bake_bite(arm):
    act = bpy.data.actions.new("Bite")
    arm.animation_data.action = act
    jaw = arm.pose.bones["jaw"]
    for f, ang in ((1, 0.0), (4, -0.12), (9, -0.55), (14, -0.55),
                   (18, -0.12), (BITE_FRAMES, 0.0)):
        jaw.rotation_euler = (ang, 0.0, 0.0)
        jaw.keyframe_insert("rotation_euler", frame=f)
    act.use_fake_user = True
    return act


# ---------------------------------------------------------------- geometry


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

    body_parts = []
    jaw_parts = []
    lure_parts = []

    # ---- body ------------------------------------------------------------
    body_parts.append(loft("body", [
        (1.10, 0.020, 0.020, 0.020),
        (1.00, 0.090, 0.070, 0.020),
        (0.85, 0.170, 0.150, 0.030),
        (0.62, 0.240, 0.220, 0.040),
        (0.35, 0.270, 0.270, 0.040),
        (0.05, 0.240, 0.260, 0.030),
        (-0.25, 0.180, 0.210, 0.020),
        (-0.55, 0.110, 0.140, 0.010),
        (-0.75, 0.060, 0.090, 0.000),
        (-0.98, 0.016, 0.022, 0.000),
    ], 18, hide))

    body_parts.append(loft("belly", [
        (0.80, 0.020, 0.012, -0.120),
        (0.60, 0.120, 0.030, -0.170),
        (0.30, 0.140, 0.035, -0.190),
        (0.00, 0.110, 0.030, -0.185),
        (-0.35, 0.060, 0.020, -0.150),
        (-0.62, 0.025, 0.012, -0.100),
    ], 14, belly))

    body_parts.append(plate("caudal", [
        (0.0, -0.95, 0.02), (0.0, -1.28, 0.34), (0.0, -1.16, 0.03),
        (0.0, -1.28, -0.30), (0.0, -0.95, -0.03),
    ], (1.0, 0.0, 0.0), 0.030, fin))

    # ---- jaw -------------------------------------------------------------
    jaw_parts.append(loft("jaw", [
        (0.98, 0.018, 0.018, -0.120),
        (0.86, 0.105, 0.035, -0.150),
        (0.62, 0.170, 0.045, -0.195),
        (0.40, 0.160, 0.045, -0.205),
    ], 14, hide))

    body_parts.append(loft("throat", [
        (0.92, 0.015, 0.012, -0.080),
        (0.75, 0.090, 0.035, -0.105),
        (0.55, 0.130, 0.045, -0.120),
        (0.40, 0.110, 0.040, -0.120),
    ], 12, mouth))

    for i in range(9):
        t = i / 8.0
        y = 0.96 - t * 0.44
        x = 0.020 + math.sin(t * math.pi) * 0.150
        h = 0.055 + math.sin(t * math.pi) * 0.085
        for sx in (-1, 1):
            body_parts.append(K.cone(
                f"tooth_u{i}_{sx}", (x * sx, y, -0.175 - h * 0.5),
                0.011, 0.002, h, bone, rot=(math.radians(180), 0, 0), verts=6))

    for i in range(7):
        t = i / 6.0
        y = 0.94 - t * 0.46
        x = 0.018 + math.sin(t * math.pi) * 0.120
        h = 0.050 + math.sin(t * math.pi) * 0.070
        for sx in (-1, 1):
            jaw_parts.append(K.cone(
                f"tooth_l{i}_{sx}", (x * sx, y, -0.20 + h * 0.5),
                0.010, 0.002, h, bone, verts=6))

    # ---- eyes ------------------------------------------------------------
    for sx in (-1, 1):
        body_parts.append(K.sphere(f"eye{sx}", (0.145 * sx, 0.74, 0.115),
                                   (0.048, 0.048, 0.048), eye, seg=16, rings=8))
        body_parts.append(K.sphere(f"pupil{sx}", (0.160 * sx, 0.762, 0.115),
                                   (0.022, 0.010, 0.022), mouth, seg=12, rings=6))

    # ---- fins ------------------------------------------------------------
    body_parts.append(plate("dorsal", [
        (0.0, 0.05, 0.290), (0.0, -0.18, 0.380), (0.0, -0.46, 0.300),
        (0.0, -0.62, 0.190), (0.0, -0.50, 0.170), (0.0, -0.10, 0.250),
    ], (1.0, 0.0, 0.0), 0.026, fin))

    body_parts.append(plate("anal", [
        (0.0, -0.24, -0.230), (0.0, -0.46, -0.320), (0.0, -0.66, -0.190),
        (0.0, -0.60, -0.140), (0.0, -0.34, -0.180),
    ], (1.0, 0.0, 0.0), 0.024, fin))

    for sx in (-1, 1):
        body_parts.append(plate(f"pectoral{sx}", [
            (0.150 * sx, 0.10, -0.040),
            (0.330 * sx, -0.02, -0.090),
            (0.420 * sx, -0.26, -0.020),
            (0.250 * sx, -0.20, 0.020),
        ], (0.0, 0.0, 1.0), 0.022, fin))
        body_parts.append(plate(f"pelvic{sx}", [
            (0.075 * sx, 0.08, -0.185),
            (0.150 * sx, -0.10, -0.255),
            (0.070 * sx, -0.24, -0.215),
        ], (0.0, 0.0, 1.0), 0.018, fin))

    # ---- gills, lateral line --------------------------------------------
    for sx in (-1, 1):
        for i in range(3):
            y = 0.30 - i * 0.055
            body_parts.append(plate(f"gill{sx}_{i}", [
                (0.250 * sx, y, 0.080),
                (0.245 * sx, y - 0.020, 0.020),
                (0.238 * sx, y - 0.030, -0.060),
                (0.244 * sx, y - 0.006, -0.030),
            ], (1.0, 0.0, 0.0), 0.008, mouth))
        for i in range(5):
            y = 0.15 - i * 0.13
            body_parts.append(K.sphere(
                f"line{sx}_{i}", (0.205 * sx, y, 0.020),
                (0.012, 0.012, 0.012), belly, seg=8, rings=4))

    # ---- illicium --------------------------------------------------------
    stalk_pts = [(0.0, 0.60, 0.29), (0.0, 0.78, 0.44), (0.0, 1.02, 0.46),
                 (0.0, 1.22, 0.36)]
    for i in range(len(stalk_pts) - 1):
        lure_parts.append(strut(f"stalk{i}", stalk_pts[i], stalk_pts[i + 1],
                                0.020 - i * 0.004, 0.016 - i * 0.004, hide, 8))
    lure_parts.append(K.sphere("esca", (0.0, 1.26, 0.34),
                               (0.060, 0.060, 0.060), esca, seg=16, rings=8))
    for i in range(3):
        a = TAU * i / 3.0
        lure_parts.append(K.cone(
            f"barb{i}", (math.cos(a) * 0.045, 1.26 + math.sin(a) * 0.02,
                         0.34 + math.sin(a) * 0.045),
            0.008, 0.001, 0.05, hide, verts=5))

    # ---- rig -------------------------------------------------------------
    bpy.context.view_layer.update()
    arm = build_armature()
    for ob in body_parts:
        skin(ob, arm)
    for ob in jaw_parts:
        skin(ob, arm, forced_bone="jaw")
    for ob in lure_parts:
        skin(ob, arm, forced_bone="lure")

    bake_swim(arm)
    bake_bite(arm)
    arm.animation_data.action = bpy.data.actions["Swim"]
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = SWIM_FRAMES
    bpy.context.scene.render.fps = 24


def main():
    a = args()
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    build()
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(a.out),
        export_format="GLB",
        export_apply=False,
        export_yup=True,
        export_materials="EXPORT",
        export_animations=True,
        export_animation_mode="ACTIONS",
        export_bake_animation=False,
        export_cameras=False,
        export_lights=False,
    )
    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("exported", a.out, "tris", tris,
          "actions", [a.name for a in bpy.data.actions])


if __name__ == "__main__":
    main()
