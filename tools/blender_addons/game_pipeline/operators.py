import math
import os

import bpy
from bpy.props import (
    BoolProperty,
    FloatProperty,
    IntProperty,
    StringProperty,
)
from mathutils import Vector


# ---------------------------------------------------------------- helpers

def _selected_meshes(context):
    return [o for o in context.selected_objects if o.type == "MESH"]


def _bbox(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        for corner in o.bound_box:
            p = o.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, p.x), min(lo.y, p.y), min(lo.z, p.z)))
            hi = Vector((max(hi.x, p.x), max(hi.y, p.y), max(hi.z, p.z)))
    return lo, hi


def _join_duplicates(context, meshes, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = context.view_layer.objects.active
    obj.name = name
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    return obj


def _decimate(obj, faces):
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    if faces > 0 and tris > faces:
        mod = obj.modifiers.new("game_decimate", "DECIMATE")
        mod.ratio = max(0.01, faces / float(tris))
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)


def _origin_bottom_center(obj):
    lo, hi = _bbox([obj])
    center = (lo + hi) * 0.5
    obj.location = Vector((-center.x, -center.y, -lo.z))
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)


# ---------------------------------------------------------------- scene

class GAME_OT_setup_scene(bpy.types.Operator):
    bl_idname = "game.setup_scene"
    bl_label = "Setup Game Scene"
    bl_description = "Metric units, 30 fps, AgX, EEVEE and a neutral studio light"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        scene = context.scene
        scene.unit_settings.system = "METRIC"
        scene.unit_settings.scale_length = 1.0
        scene.render.fps = 30
        scene.render.resolution_x = 1024
        scene.render.resolution_y = 1024
        scene.render.resolution_percentage = 100
        scene.render.image_settings.file_format = "PNG"
        for engine in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
            try:
                scene.render.engine = engine
                break
            except Exception:
                continue
        try:
            scene.view_settings.view_transform = "AgX"
        except Exception:
            pass

        world = scene.world or bpy.data.worlds.new("GameWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.05, 0.06, 0.07, 1.0)
            bg.inputs["Strength"].default_value = 0.6

        if not any(o.type == "LIGHT" for o in scene.objects):
            d = bpy.data.lights.new("Key", "AREA")
            d.energy = 220.0
            d.size = 4.0
            key = bpy.data.objects.new("Key", d)
            key.location = (3.5, -4.0, 4.0)
            key.rotation_euler = (Vector((0, 0, 0.5)) - key.location).to_track_quat(
                "-Z", "Y").to_euler()
            context.collection.objects.link(key)
            d2 = bpy.data.lights.new("Rim", "AREA")
            d2.energy = 90.0
            d2.size = 3.0
            d2.color = (0.55, 0.8, 0.95)
            rim = bpy.data.objects.new("Rim", d2)
            rim.location = (-4.0, 3.0, 2.5)
            rim.rotation_euler = (Vector((0, 0, 0.5)) - rim.location).to_track_quat(
                "-Z", "Y").to_euler()
            context.collection.objects.link(rim)
        self.report({"INFO"}, "Game scene ready (metric, 30 fps, AgX, EEVEE)")
        return {"FINISHED"}


# ---------------------------------------------------------------- export

class GAME_OT_export_asset(bpy.types.Operator):
    bl_idname = "game.export_asset"
    bl_label = "Export Game Asset (GLB)"
    bl_description = "Duplicate, clean, scale and export the selected meshes for the game"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        scene = context.scene
        meshes = _selected_meshes(context)
        if not meshes:
            self.report({"ERROR"}, "Select at least one mesh")
            return {"CANCELLED"}

        # Rigged assets: export the armature with the mesh, untouched, so the
        # skin and action survive. Cleaning/joining would destroy the skinning.
        armature = None
        for o in meshes:
            if o.parent is not None and o.parent.type == "ARMATURE":
                armature = o.parent
                break
        if armature is not None:
            bpy.ops.object.select_all(action="DESELECT")
            for o in meshes:
                o.select_set(True)
            armature.select_set(True)
            context.view_layer.objects.active = armature
            out_dir = bpy.path.abspath(scene.game_export_dir)
            os.makedirs(out_dir, exist_ok=True)
            path = os.path.join(out_dir, armature.name.replace("_SwimRig", "") + ".glb")
            bpy.ops.export_scene.gltf(
                filepath=path,
                export_format="GLB",
                use_selection=True,
                export_apply=False,
                export_yup=True,
                export_animations=True,
                export_materials="EXPORT",
                export_cameras=False,
                export_lights=False,
            )
            self.report({"INFO"}, "Exported rigged %s" % path)
            return {"FINISHED"}

        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        context.view_layer.objects.active = meshes[0]
        bpy.ops.object.duplicate()
        dups = [o for o in context.selected_objects if o.type == "MESH"]
        obj = _join_duplicates(context, dups, meshes[0].name)

        if scene.game_target_size > 0.0:
            lo, hi = _bbox([obj])
            longest = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
            if longest > 1e-6:
                s = scene.game_target_size / longest
                obj.scale = (s, s, s)
                bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

        _decimate(obj, scene.game_faces)
        _origin_bottom_center(obj)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")

        out_dir = bpy.path.abspath(scene.game_export_dir)
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, obj.name + ".glb")
        bpy.ops.export_scene.gltf(
            filepath=path,
            export_format="GLB",
            use_selection=True,
            export_apply=True,
            export_yup=True,
            export_animations=True,
            export_materials="EXPORT",
            export_cameras=False,
            export_lights=False,
        )
        tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
        bpy.data.objects.remove(obj, do_unlink=True)
        self.report({"INFO"}, "Exported %s (%d tris)" % (path, tris))
        return {"FINISHED"}


# ---------------------------------------------------------------- swim rig

class GAME_OT_swim_rig(bpy.types.Operator):
    bl_idname = "game.swim_rig"
    bl_label = "Creature Swim Rig"
    bl_description = "Build a spine along the body, skin it, and bake a looping swim cycle"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        scene = context.scene
        meshes = _selected_meshes(context)
        if len(meshes) != 1:
            self.report({"ERROR"}, "Select exactly one creature mesh")
            return {"CANCELLED"}
        mesh = meshes[0]
        lo, hi = _bbox([mesh])
        size = hi - lo
        along_y = size.y >= size.x
        length = size.y if along_y else size.x
        if length < 1e-4:
            self.report({"ERROR"}, "Mesh is too small")
            return {"CANCELLED"}
        cx = (lo.x + hi.x) * 0.5
        cy = (lo.y + hi.y) * 0.5
        cz = (lo.z + hi.z) * 0.5

        arm_data = bpy.data.armatures.new(mesh.name + "_SwimRig")
        arm = bpy.data.objects.new(mesh.name + "_SwimRig", arm_data)
        context.collection.objects.link(arm)
        bpy.context.view_layer.objects.active = arm
        arm.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")

        bones = max(4, int(scene.game_rig_bones))
        prev = None
        for i in range(bones):
            t0 = i / float(bones)
            t1 = (i + 1) / float(bones)
            b = arm_data.edit_bones.new("spine_%02d" % i)
            if along_y:
                b.head = Vector((cx, lo.y + length * t0, cz))
                b.tail = Vector((cx, lo.y + length * t1, cz))
            else:
                b.head = Vector((lo.x + length * t0, cy, cz))
                b.tail = Vector((lo.x + length * t1, cy, cz))
            if prev is not None:
                b.parent = prev
                b.use_connect = True
            prev = b
        bpy.ops.object.mode_set(mode="OBJECT")

        # Deterministic skinning: linear weights along the body axis. Bone-heat
        # weighting fails on disjoint low-poly meshes and leaves no weights.
        mesh.vertex_groups.clear()
        groups = []
        for i in range(bones):
            groups.append(mesh.vertex_groups.new(name="spine_%02d" % i))
        mw = mesh.matrix_world
        for v in mesh.data.vertices:
            p = mw @ v.co
            t = (p.y - lo.y) / length if along_y else (p.x - lo.x) / length
            f = min(max(t, 0.0), 0.99999) * bones
            i0 = int(f)
            i1 = min(i0 + 1, bones - 1)
            w = f - i0
            groups[i0].add([v.index], 1.0 - w, "REPLACE")
            if i1 != i0 and w > 0.0:
                groups[i1].add([v.index], w, "REPLACE")
        mesh.parent = arm
        mesh.matrix_parent_inverse = arm.matrix_world.inverted()
        mod = mesh.modifiers.get("Armature")
        if mod is None:
            mod = mesh.modifiers.new("Armature", "ARMATURE")
        mod.object = arm

        bpy.context.view_layer.objects.active = arm
        bpy.ops.object.mode_set(mode="POSE")
        for pb in arm.pose.bones:
            pb.rotation_mode = "XYZ"

        frames = max(12, int(scene.game_swim_frames))
        amp = float(scene.game_swim_amplitude)
        for f in range(1, frames + 1, 3):
            phase = (f - 1) / float(frames) * math.tau
            for i, pb in enumerate(arm.pose.bones):
                falloff = i / float(max(1, bones - 1))
                pb.rotation_euler[2] = math.sin(phase - i * 0.7) * amp * falloff
                pb.keyframe_insert("rotation_euler", frame=f)
        bpy.ops.object.mode_set(mode="OBJECT")

        if arm.animation_data and arm.animation_data.action:
            arm.animation_data.action.name = "Swim"
            arm.animation_data.action.use_fake_user = True
        scene.frame_start = 1
        scene.frame_end = frames
        self.report({"INFO"}, "Swim rig ready: %d bones, %d frames" % (bones, frames))
        return {"FINISHED"}


# ---------------------------------------------------------------- mixamo

class GAME_OT_mixamo_export(bpy.types.Operator):
    bl_idname = "game.mixamo_export"
    bl_label = "Export for Mixamo"
    bl_description = "Export the selected mesh as a clean FBX to upload to Mixamo"
    bl_options = {"REGISTER", "UNDO"}

    def execute(self, context):
        meshes = _selected_meshes(context)
        if not meshes:
            self.report({"ERROR"}, "Select a mesh")
            return {"CANCELLED"}
        # Rigged assets: export the armature with the mesh, untouched, so the
        # skin and action survive. Cleaning/joining would destroy the skinning.
        armature = None
        for o in meshes:
            if o.parent is not None and o.parent.type == "ARMATURE":
                armature = o.parent
                break
        if armature is not None:
            bpy.ops.object.select_all(action="DESELECT")
            for o in meshes:
                o.select_set(True)
            armature.select_set(True)
            context.view_layer.objects.active = armature
            out_dir = bpy.path.abspath(scene.game_export_dir)
            os.makedirs(out_dir, exist_ok=True)
            path = os.path.join(out_dir, armature.name.replace("_SwimRig", "") + ".glb")
            bpy.ops.export_scene.gltf(
                filepath=path,
                export_format="GLB",
                use_selection=True,
                export_apply=False,
                export_yup=True,
                export_animations=True,
                export_materials="EXPORT",
                export_cameras=False,
                export_lights=False,
            )
            self.report({"INFO"}, "Exported rigged %s" % path)
            return {"FINISHED"}

        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        context.view_layer.objects.active = meshes[0]
        bpy.ops.object.duplicate()
        dups = [o for o in context.selected_objects if o.type == "MESH"]
        obj = _join_duplicates(context, dups, meshes[0].name)
        _origin_bottom_center(obj)
        path = os.path.join(bpy.path.abspath(context.scene.game_export_dir),
                            obj.name + "_mixamo.fbx")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.fbx(
            filepath=path,
            use_selection=True,
            global_scale=1.0,
            axis_forward="-Z",
            axis_up="Y",
            apply_scale_options="FBX_SCALE_ALL",
            bake_anim=False,
        )
        bpy.data.objects.remove(obj, do_unlink=True)
        self.report({"INFO"}, "Mixamo upload: %s" % path)
        return {"FINISHED"}


class GAME_OT_mixamo_import(bpy.types.Operator):
    bl_idname = "game.mixamo_import"
    bl_label = "Import Mixamo FBX"
    bl_description = "Import an animated Mixamo FBX and name its action"
    bl_options = {"REGISTER", "UNDO"}

    filepath: StringProperty(subtype="FILE_PATH")
    action_name: StringProperty(default="Mixamo")

    def execute(self, context):
        if not self.filepath:
            self.report({"ERROR"}, "Choose an FBX file")
            return {"CANCELLED"}
        bpy.ops.import_scene.fbx(filepath=self.filepath)
        imported = [o for o in context.selected_objects if o.type == "ARMATURE"]
        if not imported:
            self.report({"WARNING"}, "No armature in the FBX")
            return {"FINISHED"}
        arm = imported[0]
        if arm.animation_data and arm.animation_data.action:
            arm.animation_data.action.name = self.action_name
            arm.animation_data.action.use_fake_user = True
        self.report({"INFO"}, "Imported %s" % arm.name)
        return {"FINISHED"}


# ---------------------------------------------------------------- register

classes = (
    GAME_OT_setup_scene,
    GAME_OT_export_asset,
    GAME_OT_swim_rig,
    GAME_OT_mixamo_export,
    GAME_OT_mixamo_import,
)


def register():
    for c in classes:
        bpy.utils.register_class(c)
    bpy.types.Scene.game_export_dir = StringProperty(
        name="Export folder", subtype="DIR_PATH", default="//exports/")
    bpy.types.Scene.game_target_size = FloatProperty(
        name="Target size (m)", default=0.0, min=0.0,
        description="Largest dimension in metres; 0 keeps the source scale")
    bpy.types.Scene.game_faces = IntProperty(
        name="Triangle budget", default=0, min=0,
        description="0 keeps the source density")
    bpy.types.Scene.game_rig_bones = IntProperty(name="Spine bones", default=6, min=3, max=12)
    bpy.types.Scene.game_swim_frames = IntProperty(name="Swim frames", default=60, min=12, max=240)
    bpy.types.Scene.game_swim_amplitude = FloatProperty(
        name="Swim amplitude", default=0.35, min=0.0, max=1.2)


def unregister():
    for attr in ("game_export_dir", "game_target_size", "game_faces",
                 "game_rig_bones", "game_swim_frames", "game_swim_amplitude"):
        if hasattr(bpy.types.Scene, attr):
            delattr(bpy.types.Scene, attr)
    for c in reversed(classes):
        bpy.utils.unregister_class(c)
