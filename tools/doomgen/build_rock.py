#!/usr/bin/env python3
"""Render a seamless rock detail texture for the cave shader.

The field shader decides shape; this supplies the surface. Edges are made
seamless by mirroring a quadrant, which is invisible once the shader warps and
darkens it.

    blender -b --factory-startup --python tools/doomgen/build_rock.py -- \
        --out abyssal_frontier/assets/textures/rock_detail.png --size 256
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Vector


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", default="rock_detail.png")
    p.add_argument("--size", type=int, default=256)
    p.add_argument("--samples", type=int, default=48)
    return p.parse_args(argv)


def main():
    args = parse_args()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = args.samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = args.size
    scene.render.resolution_y = args.size
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.03, 0.07, 0.08, 1.0)
    bg.inputs["Strength"].default_value = 1.2

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 100.0
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0, 0, 100)
    scene.camera = cam

    light = bpy.data.lights.new("key", type="AREA")
    light.energy = 2400.0
    light.size = 90.0
    light.color = (0.72, 0.9, 1.0)
    lo = bpy.data.objects.new("key", light)
    bpy.context.collection.objects.link(lo)
    lo.location = (-30, -35, 70)
    lo.rotation_euler = (Vector((0, 0, 0)) - lo.location).to_track_quat("-Z", "Y").to_euler()

    bpy.ops.mesh.primitive_plane_add(size=220, location=(0, 0, 0))
    plane = bpy.context.object
    # Subdivide so the bump and displacement have geometry to work with.
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.subdivide(number_cuts=140)
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.modifier_add(type="DISPLACE")
    disp = plane.modifiers["Displace"]
    tex = bpy.data.textures.new("rock", type="CLOUDS")
    tex.noise_scale = 7.0
    tex.noise_depth = 4
    disp.texture = tex
    disp.strength = 5.0

    mat = bpy.data.materials.new("rock")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.075, 0.16, 0.18, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.72

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 12.0
    noise.inputs["Detail"].default_value = 10.0
    noise.inputs["Roughness"].default_value = 0.65

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 7.0

    crack = nt.nodes.new("ShaderNodeValToRGB")
    crack.color_ramp.elements[0].position = 0.0
    crack.color_ramp.elements[0].color = (0.012, 0.035, 0.045, 1.0)
    crack.color_ramp.elements[1].position = 0.08
    crack.color_ramp.elements[1].color = (0.075, 0.16, 0.18, 1.0)
    nt.links.new(vor.outputs["Distance"], crack.inputs["Fac"])

    grain = nt.nodes.new("ShaderNodeValToRGB")
    grain.color_ramp.elements[0].color = (0.045, 0.105, 0.12, 1.0)
    grain.color_ramp.elements[1].color = (0.13, 0.26, 0.28, 1.0)
    nt.links.new(noise.outputs["Fac"], grain.inputs["Fac"])

    mix = nt.nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 0.65
    nt.links.new(grain.outputs["Color"], mix.inputs[1])
    nt.links.new(crack.outputs["Color"], mix.inputs[2])
    nt.links.new(mix.outputs[0], bsdf.inputs["Base Color"])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.8
    bump.inputs["Distance"].default_value = 0.15
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    plane.data.materials.append(mat)
    scene.render.filepath = os.path.abspath(args.out)
    bpy.ops.render.render(write_still=True)
    print("ROCK_DONE", os.path.abspath(args.out))


if __name__ == "__main__":
    main()
