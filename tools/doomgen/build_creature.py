#!/usr/bin/env python3
"""Render a Doom-style directional sprite sheet from a procedural creature.

Doom's look comes from a pre-rendered 3D model lit by a fixed world light and
photographed from N yaw angles. This builds a deep-sea predator, orbits an
orthographic camera around it, renders F swim-cycle frames per angle, and packs
the result into a grid: rows = angles, columns = frames.

    blender -b --factory-startup --python tools/doomgen/build_creature.py -- \
        --angles 8 --frames 4 --size 128 --out tools/doomgen/build

Output: <out>/sheet.png and <out>/sheet.json
"""
import argparse
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

# Body spans this range along +X before the camera offset is applied.
BODY_MIN_X = -1.10
BODY_MAX_X = 1.10


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--angles", type=int, default=8)
    p.add_argument("--frames", type=int, default=4)
    p.add_argument("--size", type=int, default=128)
    p.add_argument("--samples", type=int, default=32)
    p.add_argument("--out", default="tools/doomgen/build")
    p.add_argument("--creature", default="angler")
    return p.parse_args(argv)


def reset_scene(samples):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    return scene


def material(name, color, rough=0.5, emit=None, emit_strength=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    if emit is not None:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return mat


def add_sphere(name, loc, scale, mat, segments=32, rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=rings, radius=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj


def add_cone(name, loc, rot, radius, depth, mat, verts=12):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=0.0, depth=depth, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj


def make_fin(name, outline, thickness, mat, y=0.0, axis="x"):
    """Extrude a 2D (x, z) outline into a thin fin. Silhouette is what sells it."""
    half = thickness / 2.0
    n = len(outline)
    verts = [(x, y - half, z) for (x, z) in outline]
    verts += [(x, y + half, z) for (x, z) in outline]

    faces = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        faces.append((i, j, n + j, n + i))

    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.validate()
    mesh.update()

    if axis == "yz":
        for v in mesh.vertices:
            v.co = Vector((v.co.y, v.co.x, v.co.z))

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def _profile(t):
    """Radial scale along the body. t=0 is the tail tip, t=1 the snout."""
    keys = [
        (0.00, 0.17),
        (0.08, 0.31),
        (0.18, 0.54),
        (0.30, 0.78),
        (0.44, 0.98),
        (0.56, 1.00),
        (0.68, 0.97),
        (0.80, 0.90),
        (0.90, 0.74),
        (1.00, 0.28),
    ]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            span = t1 - t0
            k = 0.0 if span == 0 else (t - t0) / span
            return v0 + (v1 - v0) * k
    return keys[-1][1]


def tapered_body(mat):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, radius=1.0, location=(0, 0, 0))
    obj = bpy.context.object
    obj.name = "body"
    obj.scale = (1.10, 0.52, 0.60)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    for v in obj.data.vertices:
        t = (v.co.x - BODY_MIN_X) / (BODY_MAX_X - BODY_MIN_X)
        t = min(1.0, max(0.0, t))
        f = _profile(t)
        v.co.y *= f
        v.co.z *= f
        # Belly sag and a slight dorsal hump give the side view a spine.
        v.co.z -= 0.05 * math.sin(math.pi * t) * (1.0 if v.co.z < 0 else 0.0)

    obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj



def detailed(name, base, rough=0.5, emit=None, emit_strength=0.0, bump=0.18,
             noise_scale=24.0, panel=False, panel_scale=9.0, mortar=0.004,
             metallic=0.0):
    """Material with procedural surface detail: panel seams and/or micro bump.

    No UVs and no image textures - the detail is generated from Blender's
    procedural nodes, which keeps the pipeline dependency-free and survives
    every re-render at any resolution.
    """
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*base, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metallic
    if emit is not None:
        key = "Emission Color" if "Emission Color" in bsdf.inputs else "Emission"
        bsdf.inputs[key].default_value = (*emit, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength

    if panel:
        brick = nt.nodes.new("ShaderNodeTexBrick")
        brick.inputs["Color1"].default_value = (*base, 1.0)
        lighter = tuple(min(1.0, c * 1.28 + 0.012) for c in base)
        brick.inputs["Color2"].default_value = (*lighter, 1.0)
        brick.inputs["Mortar"].default_value = (*(c * 0.30 for c in base), 1.0)
        brick.inputs["Scale"].default_value = panel_scale
        brick.inputs["Mortar Size"].default_value = mortar
        for key, val in (("Mortar Smooth", 0.25), ("Bias", 0.0),
                         ("Brick Width", 0.5), ("Row Height", 0.28)):
            if key in brick.inputs:
                brick.inputs[key].default_value = val
        nt.links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])
        if bump > 0.0:
            bmp = nt.nodes.new("ShaderNodeBump")
            bmp.inputs["Strength"].default_value = bump
            bmp.inputs["Distance"].default_value = 0.02
            nt.links.new(brick.outputs["Fac"], bmp.inputs["Height"])
            nt.links.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])
    elif bump > 0.0:
        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = noise_scale
        noise.inputs["Detail"].default_value = 8.0
        if "Roughness" in noise.inputs:
            noise.inputs["Roughness"].default_value = 0.65
        bmp = nt.nodes.new("ShaderNodeBump")
        bmp.inputs["Strength"].default_value = bump
        bmp.inputs["Distance"].default_value = 0.008
        nt.links.new(noise.outputs["Fac"], bmp.inputs["Height"])
        nt.links.new(bmp.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def add_box(name, loc, scale, mat, rot=(0.0, 0.0, 0.0)):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rot
    obj.data.materials.append(mat)
    return obj


def add_cyl(name, loc, radius, depth, mat, rot=(0.0, 0.0, 0.0), verts=16):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth,
                                        location=loc, rotation=rot)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj


def build_creature():
    body_mat = detailed("body", (0.012, 0.085, 0.105), 0.50, bump=0.55, noise_scale=16.0)
    belly_mat = detailed("belly", (0.05, 0.19, 0.20), 0.55, bump=0.35, noise_scale=20.0)
    fin_mat = detailed("fin", (0.020, 0.10, 0.13), 0.55, emit=(0.03, 0.22, 0.20), emit_strength=0.35, bump=0.45, noise_scale=26.0)
    spike_mat = material("spike", (0.004, 0.025, 0.04), 0.32)
    tooth_mat = material("tooth", (0.86, 0.87, 0.78), 0.28)
    maw_mat = material("maw", (0.02, 0.0, 0.0), 0.85)
    eye_mat = material("eye", (0.0, 0.0, 0.0), 0.18, emit=(1.0, 0.55, 0.18), emit_strength=12.0)
    lure_mat = material("lure", (0.0, 0.0, 0.0), 0.18, emit=(0.30, 1.0, 0.85), emit_strength=45.0)

    body = tapered_body(body_mat)

    # Pale underbelly, narrower than the body so it stays a highlight.
    add_sphere("belly", (0.10, 0.0, -0.20), (0.78, 0.38, 0.26), belly_mat)

    # Open mouth: dark cavity + lower jaw wedge + teeth on both jaws.
    add_sphere("maw", (1.00, 0.0, -0.24), (0.30, 0.30, 0.16), maw_mat, 20, 10)
    jaw = add_sphere("jaw", (0.98, 0.0, -0.40), (0.36, 0.32, 0.11), belly_mat, 20, 10)
    jaw.rotation_euler = (0.0, math.radians(-11), 0.0)

    for i in range(5):
        y = -0.20 + i * 0.10
        add_cone(f"tooth_u{i}", (1.02, y, -0.14), (math.radians(180), 0.0, 0.0), 0.030, 0.15, tooth_mat, verts=6)
        add_cone(f"tooth_l{i}", (1.00, y, -0.40), (0.0, 0.0, 0.0), 0.028, 0.13, tooth_mat, verts=6)

    # Brow ridge over each eye: reads as "predator" even at 64 px.
    for y in (0.30, -0.30):
        brow = add_sphere("brow", (0.74, y, 0.26), (0.20, 0.10, 0.07), body_mat, 16, 8)
        brow.rotation_euler = (0.0, math.radians(14), 0.0)
        add_sphere("eye", (0.80, y * 1.06, 0.15), (0.085, 0.085, 0.085), eye_mat, 16, 8)

    # Barnacles: small lumps that catch the lamp and break the smooth skin.
    barnacle_mat = material("barnacle", (0.55, 0.55, 0.48), 0.40)
    for i in range(7):
        a = (i / 7.0) * math.tau
        add_sphere(f"barnacle_{i}",
                   (0.30 - 0.18 * i, 0.30 * math.cos(a), 0.42 + 0.05 * math.sin(a)),
                   (0.045, 0.045, 0.045), barnacle_mat, 8, 6)

    # Caudal fin: forked, attached at the peduncle, swinging from a root empty.
    bpy.ops.object.empty_add(location=(BODY_MIN_X, 0.0, 0.0))
    tail_root = bpy.context.object
    tail_root.name = "tail_root"
    caudal = make_fin(
        "caudal",
        [
            (0.04, 0.30),
            (-0.26, 0.66),
            (-0.62, 0.68),
            (-0.40, 0.10),
            (-0.62, -0.60),
            (-0.26, -0.56),
            (0.04, -0.26),
        ],
        0.045,
        fin_mat,
    )
    caudal.parent = tail_root

    # Dorsal fin: the strongest silhouette element from the side.
    make_fin(
        "dorsal",
        [(0.55, 0.44), (0.18, 0.98), (-0.12, 1.02), (-0.55, 0.42), (-0.55, 0.30), (0.55, 0.30)],
        0.055,
        fin_mat,
    )

    # Dorsal spikes: fewer and larger than before, so they read as spikes.
    for i in range(4):
        x = 0.16 - i * 0.30
        z = 0.56 + 0.04 * math.sin(i * 1.4)
        add_cone(f"spike_{i}", (x, 0.0, z), (0.0, math.radians(-16), 0.0), 0.10, 0.40, spike_mat, verts=8)

    # Bioluminescent lure on a stalk, angled forward over the jaw.
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.016, depth=0.52, location=(0.52, 0.0, 0.86))
    stalk = bpy.context.object
    stalk.rotation_euler = (0.0, math.radians(34), 0.0)
    stalk.data.materials.append(spike_mat)
    lure = add_sphere("lure", (0.82, 0.0, 1.14), (0.11, 0.11, 0.11), lure_mat, 16, 8)

    # The lure is a real light source, so the head is lit from above like a
    # real anglerfish rather than by a generic studio key.
    lamp_data = bpy.data.lights.new("lure_glow", type="POINT")
    lamp_data.energy = 60.0
    lamp_data.color = (0.30, 1.0, 0.85)
    lamp_data.shadow_soft_size = 0.3
    lamp = bpy.data.objects.new("lure_glow", lamp_data)
    bpy.context.collection.objects.link(lamp)
    lamp.location = (0.82, 0.0, 1.14)

    return {"tail_root": tail_root, "lure": lure, "body": body, "jaw": jaw}


def add_lighting(scene):
    world = bpy.data.worlds.new("world")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.004, 0.012, 0.02, 1.0)
    bg.inputs["Strength"].default_value = 0.30

    def area(name, loc, energy, color, size):
        data = bpy.data.lights.new(name, type="AREA")
        data.energy = energy
        data.color = color
        data.size = size
        obj = bpy.data.objects.new(name, data)
        bpy.context.collection.objects.link(obj)
        obj.location = loc
        direction = Vector((0, 0, 0)) - obj.location
        obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return obj

    # Fixed world lights: shading changes as the camera orbits, like Doom.
    area("key", (-3.4, -4.2, 4.2), 1400.0, (0.45, 0.80, 1.0), 4.0)
    area("rim", (3.8, 3.2, 2.2), 900.0, (0.25, 0.95, 0.90), 2.5)
    area("fill", (0.4, 3.6, -1.6), 220.0, (0.20, 0.40, 0.55), 5.0)
    area("warm", (2.2, -3.2, -1.2), 340.0, (1.0, 0.72, 0.45), 4.5)


def setup_camera(scene, size, ortho=3.7):
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.collection.objects.link(cam)
    scene.camera = cam
    scene.render.resolution_x = size
    scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    return cam


# Look-at point chosen so the rendered bounding box is centred: the tail
# extends further than the snout, so the pivot stays on the visual centre.
def place_camera(cam, angle_rad, target, distance=9.0, height=1.5):
    cam.location = (
        target.x + distance * math.sin(angle_rad),
        target.y - distance * math.cos(angle_rad),
        target.z + height,
    )
    direction = target - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()



def build_jelly():
    """A pulse-driven bell with trailing tendrils. Reads as a dome plus a
    skirt from every yaw angle, which is what a radial creature needs."""
    bell_mat = detailed("bell", (0.075, 0.028, 0.115), 0.36, emit=(0.28, 0.05, 0.40), emit_strength=0.9, bump=0.30, noise_scale=12.0)
    rim_mat = material("bell_rim", (0.150, 0.055, 0.200), 0.32, emit=(0.55, 0.12, 0.72), emit_strength=1.4)
    core_mat = material("core", (0.0, 0.0, 0.0), 0.2, emit=(1.00, 0.45, 0.95), emit_strength=3.2)
    tendril_mat = detailed("tendril", (0.090, 0.038, 0.140), 0.42, emit=(0.32, 0.08, 0.45), emit_strength=0.7, bump=0.2, noise_scale=30.0)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=40, ring_count=24, radius=1.0, location=(0, 0, 0.42))
    bell = bpy.context.object
    bell.name = "bell"
    bell.scale = (0.82, 0.82, 0.60)
    bell.data.materials.append(bell_mat)
    bpy.ops.object.shade_smooth()

    bpy.ops.mesh.primitive_cone_add(vertices=40, radius1=0.90, radius2=0.74, depth=0.34,
                                    location=(0, 0, 0.10))
    skirt = bpy.context.object
    skirt.name = "skirt"
    skirt.data.materials.append(rim_mat)
    bpy.ops.object.shade_smooth()

    add_sphere("core", (0, 0, 0.34), (0.28, 0.28, 0.20), core_mat)

    tendrils = []
    for i in range(10):
        a = (i / 10.0) * math.tau
        r = 0.52
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=8, radius=0.048, depth=1.15,
            location=(math.cos(a) * r, math.sin(a) * r, -0.55))
        t = bpy.context.object
        t.name = f"tendril_{i}"
        t.rotation_euler = (math.radians(5.0 * math.cos(a)), math.radians(5.0 * math.sin(a)), 0)
        t.data.materials.append(tendril_mat)
        tendrils.append(t)

    return {"bell": bell, "skirt": skirt, "tendrils": tendrils}


def pose_jelly(rig, phase):
    s = math.sin(phase)
    rig["bell"].scale = (0.82 * (1.0 + 0.10 * s), 0.82 * (1.0 + 0.10 * s), 0.60 * (1.0 - 0.13 * s))
    rig["skirt"].scale = (1.0 + 0.07 * s, 1.0 + 0.07 * s, 1.0 - 0.06 * s)
    for i, t in enumerate(rig["tendrils"]):
        t.rotation_euler = (
            math.radians(9.0 * math.cos(phase + i * 0.7)),
            math.radians(9.0 * math.sin(phase + i * 0.7)),
            0.0,
        )



def build_eel():
    """Segmented serpent. Each body segment is its own object so the swim cycle
    is a travelling wave rather than a rigid wiggle."""
    body_mat = detailed("eel_body", (0.100, 0.105, 0.030), 0.40, emit=(0.12, 0.13, 0.02), emit_strength=0.25, bump=0.45, noise_scale=18.0)
    belly_mat = material("eel_belly", (0.22, 0.22, 0.09), 0.55)
    stripe_mat = material("eel_stripe", (0.0, 0.0, 0.0), 0.25, emit=(0.85, 0.95, 0.15), emit_strength=2.2)
    fin_mat = material("eel_fin", (0.080, 0.085, 0.030), 0.55, emit=(0.18, 0.20, 0.04), emit_strength=0.30)
    eye_mat = material("eel_eye", (0.0, 0.0, 0.0), 0.15, emit=(1.0, 0.55, 0.15), emit_strength=10.0)

    segments = []
    count = 13
    for i in range(count):
        t = i / float(count - 1)
        x = 0.82 - t * 2.20
        r = 0.24 * (1.0 - 0.58 * t) + 0.035
        seg = add_sphere(f"seg_{i}", (x, 0.0, 0.0), (r * 1.35, r, r), body_mat, 20, 12)
        segments.append(seg)

    head = add_sphere("eel_head", (1.06, 0.0, 0.03), (0.30, 0.19, 0.20), body_mat, 24, 14)
    jaw = add_sphere("eel_jaw", (1.16, 0.0, -0.10), (0.24, 0.15, 0.09), belly_mat, 18, 10)
    jaw.rotation_euler = (0.0, math.radians(8), 0.0)

    for y in (0.13, -0.13):
        add_sphere("eel_eye", (1.16, y, 0.10), (0.045, 0.045, 0.045), eye_mat, 12, 8)

    # One continuous lateral line instead of a ball per segment.
    for i in range(count - 1):
        t = i / float(count - 1)
        x = 0.78 - t * 2.10
        r = 0.24 * (1.0 - 0.58 * t) + 0.035
        add_sphere(f"stripe_{i}", (x, 0.0, r * 0.70), (0.16, r * 0.20, r * 0.09), stripe_mat, 12, 8)

    # Dorsal ribbon from the head to the tail.
    make_fin(
        "eel_fin",
        [(0.70, 0.12), (0.10, 0.26), (-0.70, 0.24), (-1.25, 0.12),
         (-1.30, 0.06), (-0.70, 0.14), (0.10, 0.14), (0.70, 0.06)],
        0.02,
        fin_mat,
    )

    return {"segments": segments, "head": head, "jaw": jaw}


def pose_eel(rig, phase):
    for i, seg in enumerate(rig["segments"]):
        wave = math.sin(phase - i * 0.55)
        offset = 0.15 * (i / max(1.0, float(len(rig["segments"]) - 1))) * wave
        seg.location.y = offset
        seg.rotation_euler = (0.0, 0.0, math.cos(phase - i * 0.55) * 0.18)
    rig["head"].location.y = 0.06 * math.sin(phase)
    rig["jaw"].rotation_euler = (0.0, math.radians(8 + 4 * math.sin(phase * 2.0)), 0.0)


def build_sub():
    """The player's hull, built like a machine rather than a blob: plated skin,
    flank piping, hatches, mast, guarded propeller and a lit bow lamp."""
    hull_mat = detailed("hull", (0.210, 0.135, 0.085), 0.42, panel=True,
                        panel_scale=8.0, mortar=0.0060, bump=0.40)
    plate_mat = detailed("hull_plate", (0.085, 0.066, 0.052), 0.50, panel=True,
                         panel_scale=16.0, mortar=0.003, bump=0.35)
    accent_mat = material("hull_accent", (0.92, 0.40, 0.05), 0.42,
                          emit=(0.55, 0.16, 0.02), emit_strength=0.45)
    dark_mat = detailed("hull_dark", (0.045, 0.042, 0.040), 0.55, bump=0.28)
    glass_mat = material("glass", (0.0, 0.0, 0.0), 0.12, emit=(0.40, 0.90, 1.0), emit_strength=2.4)
    lamp_mat = material("lamp", (0.0, 0.0, 0.0), 0.12, emit=(0.92, 0.98, 1.0), emit_strength=5.5)
    prop_mat = detailed("prop", (0.20, 0.18, 0.14), 0.38, bump=0.2)

    hull = add_sphere("sub_hull", (0.0, 0.0, 0.0), (1.20, 0.46, 0.42), hull_mat, 48, 24)

    # Bow cap and keel strip break the silhouette of the cigar.
    add_sphere("sub_bow", (1.02, 0.0, 0.0), (0.30, 0.40, 0.36), plate_mat, 28, 14)
    add_box("sub_keel", (0.10, 0.0, -0.40), (1.30, 0.10, 0.10), dark_mat)

    # Sail with a hatch, mast and antenna.
    add_box("sub_sail", (-0.08, 0.0, 0.46), (0.46, 0.24, 0.36), plate_mat,
            rot=(0.0, math.radians(-5), 0.0))
    add_box("sub_hatch", (-0.06, 0.0, 0.655), (0.26, 0.16, 0.045), dark_mat)
    add_cyl("sub_mast", (-0.34, 0.0, 0.78), 0.022, 0.34, dark_mat)
    add_sphere("sub_mast_tip", (-0.34, 0.0, 0.96), (0.035, 0.035, 0.035), accent_mat, 10, 6)
    add_cyl("sub_antenna", (-0.20, 0.0, 0.80), 0.012, 0.42, dark_mat, rot=(0.0, math.radians(16), 0.0))

    # Flank detail, mirrored: piping, hatches, intake grilles.
    for side in (1.0, -1.0):
        y = 0.44 * side
        add_cyl("sub_pipe", (0.18, y, -0.20), 0.032, 1.25, dark_mat,
                rot=(0.0, math.pi * 0.5, 0.0))
        add_cyl("sub_pipe2", (-0.10, y, 0.16), 0.024, 0.85, dark_mat,
                rot=(0.0, math.pi * 0.5, 0.0))
        for i in range(3):
            add_cyl(f"sub_hatch_{side}_{i}", (0.55 - i * 0.42, y * 0.98, 0.02),
                    0.085, 0.035, plate_mat, rot=(math.pi * 0.5, 0.0, 0.0), verts=20)
        for i in range(3):
            add_box(f"sub_grille_{side}_{i}", (0.02, y * 1.0, 0.24 - i * 0.075),
                    (0.30, 0.02, 0.022), dark_mat)
        add_box(f"sub_stripe_{side}", (-0.55, y * 1.0, 0.10), (0.42, 0.012, 0.075), accent_mat)

    # Bow lamp in a housing.
    add_cyl("sub_lamp_housing", (1.14, 0.0, -0.06), 0.115, 0.10, plate_mat,
            rot=(0.0, math.pi * 0.5, 0.0), verts=20)
    add_sphere("sub_lamp", (1.20, 0.0, -0.06), (0.075, 0.075, 0.075), lamp_mat, 14, 8)

    # Viewports.
    add_sphere("sub_view", (0.80, 0.0, 0.14), (0.22, 0.30, 0.15), glass_mat, 22, 12)
    for side in (1.0, -1.0):
        add_sphere("sub_eye", (0.70, 0.30 * side, 0.10), (0.075, 0.055, 0.055), glass_mat, 12, 8)

    # Four tail fins.
    for i, rot in enumerate((0.0, math.pi * 0.5, math.pi, math.pi * 1.5)):
        fin = make_fin(
            f"sub_fin_{i}",
            [(0.06, 0.0), (-0.26, 0.38), (-0.50, 0.34), (-0.28, 0.0),
             (-0.50, -0.34), (-0.26, -0.38)],
            0.045,
            plate_mat,
        )
        fin.location = (-0.94, 0.0, 0.0)
        fin.rotation_euler = (rot, 0.0, 0.0)

    # Guarded propeller: hub, three blades, and a ring shroud.
    bpy.ops.object.empty_add(location=(-1.30, 0.0, 0.0))
    prop_root = bpy.context.object
    prop_root.name = "prop_root"
    add_cyl("prop_hub", (-1.30, 0.0, 0.0), 0.065, 0.12, prop_mat, rot=(0.0, math.pi * 0.5, 0.0))
    for i in range(3):
        blade = make_fin(
            f"prop_blade_{i}",
            [(0.0, 0.04), (-0.06, 0.34), (-0.18, 0.30), (-0.11, 0.04)],
            0.022,
            prop_mat,
            axis="yz",
        )
        blade.parent = prop_root
        blade.rotation_euler = (math.radians(i * 120.0), 0.0, 0.0)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.36, minor_radius=0.022,
                                     location=(-1.30, 0.0, 0.0),
                                     rotation=(0.0, math.pi * 0.5, 0.0))
    guard = bpy.context.object
    guard.name = "prop_guard"
    guard.data.materials.append(plate_mat)

    return {"prop": prop_root, "hull": hull}


def pose_sub(rig, phase):
    rig["prop"].rotation_euler = (phase * 3.0, 0.0, 0.0)
    rig["hull"].location.z = 0.0


def pose_angler(rig, phase):
    rig["tail_root"].rotation_euler = (0.0, 0.0, math.sin(phase) * 0.45)
    rig["jaw"].rotation_euler = (0.0, math.radians(-11 - 4 * math.sin(phase * 2)), 0.0)
    rig["lure"].location.z = 1.14 + math.sin(phase + 1.0) * 0.04
    rig["body"].rotation_euler = (0.0, math.sin(phase) * 0.035, 0.0)



def build_kaiju():
    """A breacher-class leviathan: armoured back, oversized jaw, glowing vents."""
    body_mat = detailed("kaiju_body", (0.115, 0.045, 0.030), 0.48, panel=True,
                        panel_scale=7.0, mortar=0.006, bump=0.45)
    plate_mat = detailed("kaiju_plate", (0.165, 0.080, 0.055), 0.40, bump=0.55,
                         noise_scale=14.0, metallic=0.15)
    belly_mat = detailed("kaiju_belly", (0.22, 0.15, 0.10), 0.60, bump=0.30)
    spike_mat = material("kaiju_spike", (0.050, 0.022, 0.016), 0.35)
    tooth_mat = material("kaiju_tooth", (0.82, 0.80, 0.68), 0.30)
    maw_mat = material("kaiju_maw", (0.03, 0.0, 0.0), 0.85)
    eye_mat = material("kaiju_eye", (0.0, 0.0, 0.0), 0.15, emit=(1.0, 0.30, 0.10), emit_strength=16.0)
    vent_mat = material("kaiju_vent", (0.0, 0.0, 0.0), 0.2, emit=(1.0, 0.42, 0.08), emit_strength=9.0)

    # Tapered mass: rear, core, shoulders.
    add_sphere("k_rear", (-0.85, 0.0, 0.0), (0.72, 0.44, 0.46), body_mat, 32, 16)
    body = add_sphere("k_body", (0.0, 0.0, 0.02), (1.05, 0.62, 0.66), body_mat, 40, 20)
    add_sphere("k_shoulder", (0.78, 0.0, 0.06), (0.62, 0.58, 0.58), body_mat, 32, 16)
    add_sphere("k_belly", (0.05, 0.0, -0.36), (0.85, 0.48, 0.24), belly_mat, 28, 14)

    # Armour plates along the spine.
    for i in range(5):
        x = 0.55 - i * 0.34
        z = 0.52 + 0.03 * math.sin(i * 1.7)
        add_box(f"k_plate_{i}", (x, 0.0, z), (0.24, 0.42, 0.10),
                plate_mat, rot=(0.0, math.radians(-14 + i * 4), 0.0))
    for i in range(4):
        add_cone(f"k_spike_{i}", (0.62 - i * 0.36, 0.0, 0.72),
                 (0.0, math.radians(-18), 0.0), 0.10, 0.46, spike_mat, verts=8)

    # Head: heavy brow, open jaw, teeth.
    add_sphere("k_head", (1.12, 0.0, 0.12), (0.56, 0.58, 0.54), body_mat, 32, 16)
    add_sphere("k_maw", (1.46, 0.0, -0.06), (0.34, 0.40, 0.24), maw_mat, 20, 10)
    jaw = add_sphere("k_jaw", (1.44, 0.0, -0.34), (0.46, 0.42, 0.16), belly_mat, 24, 12)
    jaw.rotation_euler = (0.0, math.radians(-12), 0.0)
    for i in range(4):
        y = -0.20 + i * 0.132
        add_cone(f"k_tooth_u{i}", (1.54, y, -0.16), (math.radians(180), 0.0, 0.0),
                 0.046, 0.22, tooth_mat, verts=6)
        add_cone(f"k_tooth_l{i}", (1.50, y, -0.40), (0.0, 0.0, 0.0),
                 0.042, 0.19, tooth_mat, verts=6)
    for y in (0.30, -0.30):
        add_sphere("k_eye", (1.10, y * 1.15, 0.36), (0.085, 0.085, 0.085), eye_mat, 12, 8)

    # Glowing flank vents.
    for side in (1.0, -1.0):
        for i in range(3):
            add_cyl(f"k_vent_{side}_{i}", (-0.15 - i * 0.30, 0.60 * side, 0.02),
                    0.045, 0.06, vent_mat, rot=(math.pi * 0.5, 0.0, 0.0), verts=12)

    # Tail fin on a root so it can swing.
    bpy.ops.object.empty_add(location=(-1.30, 0.0, 0.0))
    tail_root = bpy.context.object
    tail_root.name = "k_tail_root"
    caudal = make_fin(
        "k_caudal",
        [(0.02, 0.24), (-0.32, 0.70), (-0.62, 0.74), (-0.40, 0.10),
         (-0.62, -0.66), (-0.32, -0.62), (0.02, -0.20)],
        0.05,
        body_mat,
    )
    caudal.parent = tail_root

    for side, y in (("L", 0.54), ("R", -0.54)):
        fin = make_fin(
            f"k_pect_{side}",
            [(0.34, 0.0), (0.10, -0.42), (-0.24, -0.30), (-0.06, 0.02)],
            0.04,
            plate_mat,
        )
        fin.location = (0.30, y, -0.14)
        fin.rotation_euler = (math.radians(40 if y > 0 else -40), 0.0, math.radians(-14))

    return {"tail_root": tail_root, "jaw": jaw, "body": body}


def pose_kaiju(rig, phase):
    rig["tail_root"].rotation_euler = (0.0, 0.0, math.sin(phase) * 0.28)
    rig["jaw"].rotation_euler = (0.0, math.radians(-12 - 7 * math.sin(phase * 2.0)), 0.0)
    rig["body"].rotation_euler = (0.0, math.sin(phase) * 0.02, 0.0)


def build_leviathan():
    """The trench's apex serpent: a long wave-driven body with a crested skull."""
    bone_mat = detailed("lev_body", (0.185, 0.175, 0.165), 0.50, panel=True,
                        panel_scale=5.0, mortar=0.007, bump=0.40)
    plate_mat = detailed("lev_plate", (0.115, 0.105, 0.105), 0.45, bump=0.45,
                         noise_scale=12.0)
    glow_mat = material("lev_glow", (0.0, 0.0, 0.0), 0.2, emit=(0.55, 0.30, 1.0), emit_strength=7.0)
    eye_mat = material("lev_eye", (0.0, 0.0, 0.0), 0.15, emit=(0.80, 0.55, 1.0), emit_strength=18.0)
    maw_mat = material("lev_maw", (0.04, 0.01, 0.05), 0.85)
    tooth_mat = material("lev_tooth", (0.85, 0.83, 0.78), 0.28)

    segments = []
    count = 12
    for i in range(count):
        t = i / float(count - 1)
        x = 0.90 - t * 3.40
        r = 0.40 * (1.0 - 0.62 * t) + 0.05
        seg = add_sphere(f"l_seg_{i}", (x, 0.0, 0.0), (r * 1.35, r, r), bone_mat, 24, 14)
        segments.append(seg)
        if i % 2 == 0 and i < 9:
            add_sphere(f"l_glow_{i}", (x, 0.0, r * 0.80), (0.10, r * 0.34, r * 0.10),
                       glow_mat, 12, 8)

    # Crested skull.
    head = add_sphere("l_head", (1.16, 0.0, 0.06), (0.70, 0.54, 0.50), bone_mat, 36, 18)
    add_sphere("l_snout", (1.72, 0.0, -0.02), (0.44, 0.34, 0.28), bone_mat, 24, 12)
    add_sphere("l_maw", (1.76, 0.0, -0.18), (0.36, 0.30, 0.14), maw_mat, 18, 10)
    jaw = add_sphere("l_jaw", (1.72, 0.0, -0.30), (0.44, 0.30, 0.12), plate_mat, 20, 10)
    jaw.rotation_euler = (0.0, math.radians(-10), 0.0)
    for i in range(5):
        y = -0.14 + i * 0.07
        add_cone(f"l_tooth_{i}", (1.86, y * 1.3, -0.24), (math.radians(180), 0.0, 0.0),
                 0.030, 0.15, tooth_mat, verts=6)
    for y in (0.22, -0.22):
        add_sphere("l_eye", (1.24, y * 1.3, 0.30), (0.075, 0.075, 0.075), eye_mat, 12, 8)

    # Frill crest behind the skull.
    for i in range(7):
        a = math.radians(-90 + i * 30)
        add_cone(f"l_crest_{i}", (0.86, math.sin(a) * 0.44, 0.30 + math.cos(a) * 0.26),
                 (math.radians(55) * math.cos(a), 0.0, -math.radians(55) * math.sin(a)),
                 0.075, 0.60, plate_mat, verts=8)

    # Dorsal ribbon.
    make_fin(
        "l_fin",
        [(0.72, 0.34), (0.10, 0.62), (-0.90, 0.56), (-2.10, 0.30),
         (-2.60, 0.12), (-2.10, 0.08), (-0.90, 0.20), (0.10, 0.24), (0.72, 0.16)],
        0.035,
        plate_mat,
    )
    return {"segments": segments, "head": head, "jaw": jaw}


def pose_leviathan(rig, phase):
    for i, seg in enumerate(rig["segments"]):
        wave = math.sin(phase - i * 0.62)
        seg.location.y = 0.34 * (i / 11.0) * wave
        seg.rotation_euler = (0.0, 0.0, math.cos(phase - i * 0.62) * 0.16)
    rig["jaw"].rotation_euler = (0.0, math.radians(-10 - 5 * math.sin(phase * 2.0)), 0.0)


CREATURES = {
    "angler": {"build": build_creature, "pose": pose_angler, "ortho": 3.7, "target": (-0.34, 0.16)},
    "jelly": {"build": build_jelly, "pose": pose_jelly, "ortho": 3.2, "target": (0.0, -0.04)},
    "eel": {"build": build_eel, "pose": pose_eel, "ortho": 3.7, "target": (0.0, 0.02)},
    "sub": {"build": build_sub, "pose": pose_sub, "ortho": 3.1, "target": (0.0, 0.0)},
    "kaiju": {"build": build_kaiju, "pose": pose_kaiju, "ortho": 4.0, "target": (0.05, 0.05)},
    "leviathan": {"build": build_leviathan, "pose": pose_leviathan, "ortho": 6.2, "target": (-0.4, 0.02)},
}


def main():
    args = parse_args()
    if args.creature not in CREATURES:
        raise SystemExit(f"unknown creature '{args.creature}'; pick one of {sorted(CREATURES)}")
    cfg = CREATURES[args.creature]
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)

    scene = reset_scene(args.samples)
    rig = cfg["build"]()
    add_lighting(scene)
    cam = setup_camera(scene, args.size, cfg["ortho"])
    target = Vector((cfg["target"][0], 0.0, cfg["target"][1]))

    for angle in range(args.angles):
        theta = (angle / args.angles) * math.tau
        place_camera(cam, theta, target)
        for frame in range(args.frames):
            phase = (frame / args.frames) * math.tau
            cfg["pose"](rig, phase)
            scene.render.filepath = os.path.join(out, f"a{angle:02d}_f{frame:02d}.png")
            bpy.ops.render.render(write_still=True)

    meta = {
        "creature": args.creature,
        "angles": args.angles,
        "frames": args.frames,
        "cell": args.size,
        "columns": args.frames,
        "rows": args.angles,
        "order": "angle-major (row = angle, column = frame)",
        "facing": "angle 0 faces +X (screen right); rows advance clockwise seen from above",
        "generator": "tools/doomgen/build_creature.py",
    }
    with open(os.path.join(out, "frames.json"), "w", encoding="utf-8") as fh:
        json.dump(meta, fh, indent=2)
    print("RENDER_DONE", args.creature, out)


if __name__ == "__main__":
    main()
