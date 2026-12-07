bl_info = {
    "name": "Abyssal Game Pipeline",
    "author": "Bezaleel Paul",
    "version": (1, 1, 0),
    "blender": (4, 2, 0),
    "location": "View3D > Sidebar > Game",
    "description": "Scene presets, game-ready GLB export, creature swim rigs and Mixamo prep",
    "category": "Game",
}

import bpy

from . import operators, ui


def register():
    operators.register()
    ui.register()


def unregister():
    ui.unregister()
    operators.unregister()
