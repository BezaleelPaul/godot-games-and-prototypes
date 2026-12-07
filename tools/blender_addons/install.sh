#!/usr/bin/env bash
# Install the Abyssal Game Pipeline add-on and the recommended Blender 5 setup.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
VERSION="$(blender --version | head -1 | awk '{print $2}' | cut -d. -f1,2)"
ADDONS="${HOME}/.config/blender/${VERSION}/scripts/addons"

mkdir -p "${ADDONS}"
rm -rf "${ADDONS}/game_pipeline"
cp -r "${HERE}/game_pipeline" "${ADDONS}/game_pipeline"

blender -b --factory-startup --python-expr "
import bpy
bpy.ops.preferences.addon_enable(module='game_pipeline')
for mod in ('rigify', 'node_wrangler', 'pose_library', 'io_mesh_uv_layout'):
    try:
        bpy.ops.preferences.addon_enable(module=mod)
    except Exception as exc:
        print('skip', mod, exc)
bpy.ops.wm.save_userpref()
print('game_pipeline installed for Blender ${VERSION}')
"

blender --command extension install \
  "PolyQuilt_Fork,Real_Time_Paths,AnimCurveSorter,SMEAR,VAT,SimplyLoopy,Grid_Layout,Mesh2Rig" \
  --enable || echo "extension install skipped (offline?)"

echo "Done. Open Blender, press N in the 3D Viewport, and use the Game tab."
