"""Workbench still of the generated humans side by side, for the author to check proportions and skinning.

    blender.sh render_humans_preview.py [-- out.png]

Author-only artifact (logs/blender/humans_preview.png by default); judge silhouette and fit, not look.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

CHARACTERS = ["bruiser", "scrapper", "lanky"]
SPACING = 1.1


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = os.path.abspath(argv[0] if argv else "logs/blender/humans_preview.png")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for index, name in enumerate(CHARACTERS):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.abspath("assets/characters/%s.glb" % name))
        for obj in set(bpy.data.objects) - before:
            if obj.parent is None:
                obj.location.x += (index - 1) * SPACING
    for obj in list(bpy.data.objects):
        if obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.render.resolution_x, scene.render.resolution_y = 1500, 700
    camera_data = bpy.data.cameras.new("cam")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 3.6
    camera = bpy.data.objects.new("cam", camera_data)
    scene.collection.objects.link(camera)
    camera.location = Vector((0, 6, 0.8))
    camera.rotation_euler = (math.radians(90), 0, math.radians(180))
    scene.camera = camera
    scene.render.filepath = out
    os.makedirs(os.path.dirname(out), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print("[preview] wrote", out)


main()
