import bpy


class GAME_PT_pipeline(bpy.types.Panel):
    bl_label = "Abyssal Pipeline"
    bl_idname = "GAME_PT_pipeline"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Game"

    def draw(self, context):
        layout = self.layout
        scene = context.scene

        col = layout.column(align=True)
        col.operator("game.setup_scene", icon="SCENE_DATA")

        box = layout.box()
        box.label(text="Export to game", icon="EXPORT")
        box.prop(scene, "game_export_dir")
        row = box.row(align=True)
        row.prop(scene, "game_target_size")
        row.prop(scene, "game_faces")
        box.operator("game.export_asset", icon="MESH_MONKEY")

        box = layout.box()
        box.label(text="Creature animation", icon="ARMATURE_DATA")
        box.prop(scene, "game_rig_bones")
        box.prop(scene, "game_swim_frames")
        box.prop(scene, "game_swim_amplitude")
        box.operator("game.swim_rig", icon="MOD_ARMATURE")

        box = layout.box()
        box.label(text="Humanoids (Mixamo)", icon="USER")
        box.operator("game.mixamo_export", icon="EXPORT")
        op = box.operator("game.mixamo_import", icon="IMPORT")
        op.filepath = ""


class GAME_PT_help(bpy.types.Panel):
    bl_label = "How to use"
    bl_idname = "GAME_PT_help"
    bl_space_type = "VIEW_3D"
    bl_region_type = "UI"
    bl_category = "Game"
    bl_options = {"DEFAULT_CLOSED"}

    def draw(self, context):
        col = self.layout.column(align=True)
        col.label(text="1. Model, then Setup Game Scene")
        col.label(text="2. Select mesh -> Export Game Asset")
        col.label(text="3. Creatures: select mesh -> Swim Rig")
        col.label(text="4. Humans: Export for Mixamo, upload,")
        col.label(text="   download FBX, Import Mixamo FBX")
        col.separator()
        col.label(text="Exports land in the folder above.")
        col.label(text="Target size 0 keeps source scale.")


classes = (GAME_PT_pipeline, GAME_PT_help)


def register():
    for c in classes:
        bpy.utils.register_class(c)


def unregister():
    for c in reversed(classes):
        bpy.utils.unregister_class(c)
