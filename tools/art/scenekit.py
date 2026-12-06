#!/usr/bin/env python3
"""Shared Blender scene kit for Abyssal Frontier key art.

Everything here is headless-safe: EEVEE, no GPU context needed, deterministic
with a seed. Scenes are built from stylized geometry (displaced rock, hull
plates, crystal, hide) and lit with a small number of area/spot lights plus a
volumetric water cube. Post-processing lives in compose.py.

Conventions
-----------
* +Z up, camera looks down -Y unless placed explicitly.
* Colours are linear-ish; AgX handles the transform.
* All builders add objects to the active collection and return them.
"""
import math
import random

import bpy
from mathutils import Vector, Euler

WATER = (0.012, 0.055, 0.070)
DEEP = (0.004, 0.016, 0.026)
TEAL = (0.10, 0.85, 0.88)
CYAN = (0.35, 0.95, 1.0)
AMBER = (1.0, 0.55, 0.16)
GOLD = (1.0, 0.78, 0.36)
RED = (1.0, 0.16, 0.12)
VIOLET = (0.62, 0.48, 1.0)
BONE = (0.72, 0.70, 0.62)


# ---------------------------------------------------------------- scene

def new_scene(width=1920, height=1080, samples=48, seed=7):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            sc.render.engine = eng
            break
        except Exception:
            continue
    sc.render.resolution_x = width
    sc.render.resolution_y = height
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGB"
    sc.render.film_transparent = False
    try:
        sc.eevee.taa_render_samples = samples
    except Exception:
        pass
    for attr, val in (("volumetric_tile_size", "8"), ("volumetric_samples", 48),
                      ("volumetric_start", 1.0), ("volumetric_end", 90.0),
                      ("use_volumetric_shadows", True)):
        try:
            setattr(sc.eevee, attr, val)
        except Exception:
            pass
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.view_settings.exposure = 0.0

    world = bpy.data.worlds.new("world")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*DEEP, 1.0)
    bg.inputs["Strength"].default_value = 0.35

    random.seed(seed)
    return sc


def add_glare(sc, threshold=0.9, size=8):
    """No-op placeholder.

    Blender 5 moved the compositor to a separate node group, and bloom is
    easier to control in compose.py anyway (where it can be tuned per motif).
    Kept as a call site so the scene scripts read consistently.
    """
    return


# ---------------------------------------------------------------- materials

def _bsdf(mat):
    return mat.node_tree.nodes.get("Principled BSDF")


def mat_base(name, color, rough=0.7, metal=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = _bsdf(mat)
    b.inputs["Base Color"].default_value = (*color, 1.0)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    return mat


def mat_emit(name, color, strength=8.0, rough=0.3):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    b = _bsdf(mat)
    b.inputs["Base Color"].default_value = (0.02, 0.02, 0.02, 1.0)
    b.inputs["Roughness"].default_value = rough
    key = "Emission Color" if "Emission Color" in b.inputs else "Emission"
    b.inputs[key].default_value = (*color, 1.0)
    b.inputs["Emission Strength"].default_value = strength
    return mat


def mat_rock(name, dark=(0.030, 0.045, 0.055), light=(0.16, 0.14, 0.12),
             scale=3.2, bump=0.35):
    """Layered, noisy rock: strata colour plus a voronoi bump."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = _bsdf(mat)
    b.inputs["Roughness"].default_value = 0.88

    tex = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.62
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*dark, 1.0)
    ramp.color_ramp.elements[1].color = (*light, 1.0)
    ramp.color_ramp.elements[0].position = 0.30
    ramp.color_ramp.elements[1].position = 0.78
    nt.links.new(tex.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = scale * 2.2
    nt.links.new(tex.outputs["Object"], vor.inputs["Vector"])
    bmp = nt.nodes.new("ShaderNodeBump")
    bmp.inputs["Strength"].default_value = bump
    bmp.inputs["Distance"].default_value = 0.12
    nt.links.new(vor.outputs["Distance"], bmp.inputs["Height"])
    nt.links.new(bmp.outputs["Normal"], b.inputs["Normal"])
    return mat


def mat_hide(name, base=(0.045, 0.070, 0.075), ridge=(0.12, 0.17, 0.17)):
    """Wet, ridged creature hide."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    b = _bsdf(mat)
    b.inputs["Roughness"].default_value = 0.38
    if "Coat Weight" in b.inputs:
        b.inputs["Coat Weight"].default_value = 0.35
        b.inputs["Coat Roughness"].default_value = 0.25

    tex = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "Z"
    wave.inputs["Scale"].default_value = 9.0
    wave.inputs["Distortion"].default_value = 6.0
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 5.0
    mix = nt.nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs["Fac"].default_value = 0.7
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (*base, 1.0)
    ramp.color_ramp.elements[1].color = (*ridge, 1.0)
    nt.links.new(tex.outputs["Object"], wave.inputs["Vector"])
    nt.links.new(tex.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(wave.outputs["Fac"], mix.inputs[1])
    nt.links.new(noise.outputs["Fac"], mix.inputs[2])
    nt.links.new(mix.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], b.inputs["Base Color"])

    bmp = nt.nodes.new("ShaderNodeBump")
    bmp.inputs["Strength"].default_value = 0.5
    bmp.inputs["Distance"].default_value = 0.18
    nt.links.new(mix.outputs["Color"], bmp.inputs["Height"])
    nt.links.new(bmp.outputs["Normal"], b.inputs["Normal"])
    return mat


def mat_water_volume(name="water", density=0.022, color=(0.02, 0.14, 0.16)):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    vol = nt.nodes.new("ShaderNodeVolumePrincipled")
    vol.inputs["Color"].default_value = (*color, 1.0)
    vol.inputs["Density"].default_value = density
    vol.inputs["Anisotropy"].default_value = 0.45
    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])
    return mat


# ---------------------------------------------------------------- geometry

def _smooth(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True
    return obj


def flat(obj):
    """Hard facets — right for crystal, wrong for hide."""
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = False
    return obj


def torus(name, loc, major, minor, mat, rot=(0, 0, 0), segs=40, rings=10):
    bpy.ops.mesh.primitive_torus_add(location=loc, major_radius=major,
                                     minor_radius=minor,
                                     major_segments=segs, minor_segments=rings)
    o = bpy.context.object
    o.name = name
    o.rotation_euler = rot
    if mat:
        o.data.materials.append(mat)
    _smooth(o)
    return o


def cube(name, loc, scale, mat, rot=(0, 0, 0), bevel=0.0, seg=2):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    if mat:
        o.data.materials.append(mat)
    if bevel:
        m = o.modifiers.new("bv", "BEVEL")
        m.width = bevel
        m.segments = seg
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def sphere(name, loc, scale, mat, rot=(0, 0, 0), seg=48, rings=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings,
                                         radius=1.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    if mat:
        o.data.materials.append(mat)
    _smooth(o)
    return o


def ico(name, loc, scale, mat, subdiv=3, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=1.0,
                                          location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.rotation_euler = rot
    if mat:
        o.data.materials.append(mat)
    _smooth(o)
    return o


def cyl(name, loc, radius, depth, mat, rot=(0, 0, 0), verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius,
                                        depth=depth, location=loc)
    o = bpy.context.object
    o.name = name
    o.rotation_euler = rot
    if mat:
        o.data.materials.append(mat)
    _smooth(o)
    return o


def cone(name, loc, r1, r2, depth, mat, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2,
                                    depth=depth, location=loc)
    o = bpy.context.object
    o.name = name
    o.rotation_euler = rot
    if mat:
        o.data.materials.append(mat)
    _smooth(o)
    return o


def displace(obj, strength=0.6, scale=1.2, seed=1, subdiv=4):
    """Subdivide then displace along normals with fractal noise."""
    bpy.context.view_layer.objects.active = obj
    m = obj.modifiers.new("sub", "SUBSURF")
    m.levels = subdiv
    m.render_levels = subdiv
    bpy.ops.object.modifier_apply(modifier=m.name)
    tex = bpy.data.textures.new(f"disp{seed}", "CLOUDS")
    tex.noise_scale = scale
    tex.noise_depth = 4
    d = obj.modifiers.new("disp", "DISPLACE")
    d.texture = tex
    d.strength = strength
    d.mid_level = 0.5
    d.texture_coords = "GLOBAL"
    bpy.ops.object.modifier_apply(modifier=d.name)
    _smooth(obj)
    return obj


def rock_wall(name, loc, size, rot, mat, seed=1, strength=0.9, subdiv=4):
    o = cube(name, loc, size, mat, rot=rot)
    return displace(o, strength=strength, scale=0.9, seed=seed, subdiv=subdiv)


def volume_box(name, loc, scale, mat):
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    o.data.materials.append(mat)
    return o


def marine_snow(count=380, area=(22, 22, 16), center=(0, 0, 0), size=0.012,
                mat=None, seed=3):
    """One joined mesh of tiny emissive motes — cheap and reads as snow."""
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=size,
                                          location=(0, 0, 0))
    proto = bpy.context.object
    verts = [v.co.copy() for v in proto.data.vertices]
    faces = [tuple(p.vertices) for p in proto.data.polygons]
    bpy.data.objects.remove(proto, do_unlink=True)

    import bmesh
    me = bpy.data.meshes.new("snow")
    bm = bmesh.new()
    for _ in range(count):
        c = Vector((center[0] + rnd.uniform(-1, 1) * area[0],
                    center[1] + rnd.uniform(-1, 1) * area[1],
                    center[2] + rnd.uniform(-1, 1) * area[2]))
        s = rnd.uniform(0.4, 1.6)
        vmap = [bm.verts.new(c + v * s) for v in verts]
        for f in faces:
            try:
                bm.faces.new([vmap[i] for i in f])
            except Exception:
                pass
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("snow", me)
    bpy.context.collection.objects.link(o)
    if mat:
        me.materials.append(mat)
    return o


# ---------------------------------------------------------------- lights

def sun(name, direction=(-0.3, 0.4, -1.0), energy=3.0, color=(0.75, 0.92, 1.0),
        angle=0.2):
    d = bpy.data.lights.new(name, "SUN")
    d.energy = energy
    d.color = color
    d.angle = angle
    o = bpy.data.objects.new(name, d)
    bpy.context.collection.objects.link(o)
    o.rotation_euler = Vector(direction).to_track_quat("-Z", "Y").to_euler()
    return o


def area(name, loc, energy, color, size=2.0, target=(0, 0, 0), shape="SQUARE"):
    d = bpy.data.lights.new(name, "AREA")
    d.energy = energy
    d.color = color
    d.size = size
    d.shape = shape
    o = bpy.data.objects.new(name, d)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def spot(name, loc, energy, color, size_deg=40.0, blend=0.4, target=(0, 0, 0)):
    d = bpy.data.lights.new(name, "SPOT")
    d.energy = energy
    d.color = color
    d.spot_size = math.radians(size_deg)
    d.spot_blend = blend
    d.shadow_soft_size = 0.6
    o = bpy.data.objects.new(name, d)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    return o


def point(name, loc, energy, color, radius=0.4):
    d = bpy.data.lights.new(name, "POINT")
    d.energy = energy
    d.color = color
    d.shadow_soft_size = radius
    o = bpy.data.objects.new(name, d)
    bpy.context.collection.objects.link(o)
    o.location = loc
    return o


# ---------------------------------------------------------------- camera

def set_world(strength=0.55, color=DEEP):
    """Raise the ambient so deep water never crushes to pure black."""
    bg = bpy.context.scene.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (*color, 1.0)
    bg.inputs["Strength"].default_value = strength


def boulders(name, count, xr, yr, zr, size=(1.0, 1.0, 1.0), mat=None, seed=1,
             subdiv=2, bump=0.0, flatten=1.0):
    """A scatter of displaced rocks — organic silhouettes instead of boxes."""
    rnd = random.Random(seed)
    out = []
    for i in range(count):
        loc = (rnd.uniform(*xr), rnd.uniform(*yr), rnd.uniform(*zr))
        s = (rnd.uniform(0.45, 1.0) * size[0],
             rnd.uniform(0.45, 1.0) * size[1],
             rnd.uniform(0.45, 1.0) * size[2] * flatten)
        o = ico(f"{name}{i}", loc, s, mat, subdiv=subdiv,
                rot=(rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4),
                     rnd.uniform(0, math.tau)))
        if bump:
            displace(o, bump, 0.7, seed=seed * 31 + i, subdiv=1)
        out.append(o)
    return out


def light_rig(cam_loc, target, fill=3200.0, rim=9000.0, rim_offset=(-7.0, 8.0, 6.0),
              cold=(0.20, 0.62, 0.78), fill_color=(0.45, 0.72, 0.82),
              rim_size=5.0, fill_size=6.0):
    """The standard three-light recipe: camera fill, cold rim, dark ambient.

    Fill sits beside and above the camera so nothing is lit flat-on; rim sits
    opposite the camera so silhouettes read; the world supplies the rest.
    """
    cam = Vector(cam_loc)
    tgt = Vector(target)
    d = (tgt - cam).normalized()
    right = d.cross(Vector((0, 0, 1)))
    if right.length < 1e-4:
        right = Vector((1, 0, 0))
    right.normalize()
    f = cam + right * 3.2 + Vector((0, 0, 2.2))
    area("fill", tuple(f), fill, fill_color, fill_size, target=tuple(tgt))
    r = tgt + Vector(rim_offset)
    area("rim", tuple(r), rim, cold, rim_size, target=tuple(tgt))
    return r


def camera(loc, target, lens=50.0, roll=0.0, name="cam", focus=None, fstop=2.8):
    d = bpy.data.cameras.new(name)
    d.lens = lens
    d.sensor_width = 36.0
    o = bpy.data.objects.new(name, d)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    if roll:
        o.rotation_euler.rotate_axis("Z", math.radians(roll))
    if focus is not None:
        d.dof.use_dof = True
        d.dof.focus_distance = float(focus)
        d.dof.aperture_fstop = float(fstop)
        d.dof.aperture_blades = 7
    bpy.context.scene.camera = o
    return o


def render(path):
    sc = bpy.context.scene
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("rendered:", path)
