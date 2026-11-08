"""Three low-poly MakeHuman characters on the UE4-named `game_engine` rig (MPFB2), as skinned .glb files.

    blender.sh gen_humans.py [-- bruiser scrapper lanky]

Writes assets/characters/<name>.glb for each and assets/characters/skeleton_game_engine.json (bone names, parents,
rest head/tail in Blender space) once. Setup and technique: lib/edub-toolkit/docs/tools/blender/mpfb-human.md.
Blender space while building: +Z up, the face looks toward -Y, feet at z=0; the glTF exporter turns that into Godot's
+Z-facing, Y-up result.
"""
import json
import os
import sys

import bmesh
import bpy
from mathutils.kdtree import KDTree

ASSETS_DIR = os.path.abspath(os.environ.get("MH_SYSTEM_ASSETS", ".blender-ext/assets/system"))
OUT_DIR = os.path.abspath("assets/characters")
SKELETON_JSON = "skeleton_game_engine.json"

CHARACTERS = {
    "bruiser": {
        "height_m": 1.30,
        "macro": {"gender": 1.0, "age": 0.5, "muscle": 0.9, "weight": 0.85, "proportions": 0.45, "height": 0.8},
        "clothes": "male_casualsuit03", "shoes": "shoes03",
        "skin": (0.72, 0.50, 0.38), "outfit": (0.55, 0.16, 0.14), "shoe": (0.10, 0.08, 0.07),
        "body_tris": 2200, "clothes_tris": 1500, "shoe_tris": 260,
    },
    "scrapper": {
        "height_m": 1.05,
        "macro": {"gender": 0.0, "age": 0.35, "muscle": 0.55, "weight": 0.35, "proportions": 0.6, "height": 0.18},
        "clothes": "female_sportsuit01", "shoes": "shoes05",
        "skin": (0.86, 0.66, 0.52), "outfit": (0.16, 0.38, 0.60), "shoe": (0.85, 0.85, 0.82),
        "body_tris": 2200, "clothes_tris": 1500, "shoe_tris": 260,
    },
    "lanky": {
        "height_m": 1.45,
        "macro": {"gender": 0.85, "age": 0.65, "muscle": 0.1, "weight": 0.05, "proportions": 0.15, "height": 1.0},
        "clothes": "male_worksuit01", "shoes": "shoes01",
        "skin": (0.45, 0.31, 0.22), "outfit": (0.82, 0.62, 0.15), "shoe": (0.22, 0.14, 0.08),
        "body_tris": 2200, "clothes_tris": 1500, "shoe_tris": 260,
    },
}


def log(*args):
    print("[humans]", *args, flush=True)


def flat_material(name, color, rough=0.7):
    material = bpy.data.materials.new(name)
    material.diffuse_color = (*color, 1.0)
    material.use_nodes = True
    bsdf = material.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    return material


def triangle_count(obj):
    mesh = obj.data
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)


def decimate_to(obj, target_tris):
    """Collapse-decimate to roughly `target_tris`; vertex groups are interpolated, so the skinning survives."""
    if obj.data.shape_keys:
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    before = triangle_count(obj)
    if before <= target_tris:
        return before
    modifier = obj.modifiers.new("decimate", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = target_tris / before
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    return triangle_count(obj)


def strip_helpers(base, body_index):
    """Delete the MakeHuman helper geometry (joint cubes, proxies): everything outside the `body` vertex group."""
    bm = bmesh.new()
    bm.from_mesh(base.data)
    layer = bm.verts.layers.deform.active
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if body_index not in v[layer]], context="VERTS")
    bm.to_mesh(base.data)
    bm.free()


def body_weight_tree(base, body_index, bone_names):
    tree = KDTree(len(base.data.vertices))
    weights = {}
    for vertex in base.data.vertices:
        groups = {base.vertex_groups[g.group].name: g.weight for g in vertex.groups}
        if body_index in [g.group for g in vertex.groups]:
            weights[vertex.index] = {name: w for name, w in groups.items() if name in bone_names}
            tree.insert(vertex.co, vertex.index)
    tree.balance()
    return tree, weights


def fit_asset(HumanService, base, asset_type, relative_path, tree, weights):
    """Fit a MakeHuman clothes asset to the sculpted body and skin it from the nearest body vertex."""
    path = os.path.join(ASSETS_DIR, relative_path)
    if not os.path.isfile(path):
        raise FileNotFoundError(path)
    obj = HumanService.add_mhclo_asset(path, base, asset_type=asset_type, subdiv_levels=0,
                                       material_type="GAMEENGINE", set_up_rigging=False)
    obj.parent = None
    for group in list(obj.vertex_groups):
        obj.vertex_groups.remove(group)
    for vertex in obj.data.vertices:
        for bone, weight in weights[tree.find(vertex.co)[1]].items():
            (obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)).add([vertex.index], weight, "REPLACE")
    return obj


def dump_skeleton(arm):
    bones = []
    for bone in arm.data.bones:
        bones.append({
            "name": bone.name, "parent": bone.parent.name if bone.parent else "",
            "head": [round(c, 5) for c in bone.head_local], "tail": [round(c, 5) for c in bone.tail_local],
        })
    with open(os.path.join(OUT_DIR, SKELETON_JSON), "w", encoding="utf-8") as handle:
        json.dump({"rig": "game_engine", "space": "blender, +Z up, face toward -Y", "bones": bones}, handle, indent=1)
    log("skeleton", len(bones), "bones")


def build(name, spec, write_skeleton):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.rigservice import RigService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService

    macro = TargetService.get_default_macro_info_dict()
    macro.update(spec["macro"])
    base = HumanService.create_human(mask_helpers=False, feet_on_ground=False, macro_detail_dict=macro)
    TargetService.bake_targets(base)
    body_index = base.vertex_groups["body"].index
    lowest = min(v.co.z for v in base.data.vertices if body_index in [g.group for g in v.groups])
    base.location.z = -lowest
    bpy.context.view_layer.objects.active = base
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    height = max(v.co.z for v in base.data.vertices if body_index in [g.group for g in v.groups])
    natural_height = height
    factor = spec["height_m"] / height
    base.scale = (factor, factor, factor)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    height = spec["height_m"]

    arm = HumanService.add_builtin_rig(base, "game_engine", import_weights=True)
    bone_names = {b.name for b in arm.data.bones}
    tree, weights = body_weight_tree(base, body_index, bone_names)
    parts = []
    for asset_type, key, tris_key, color_key in (("Clothes", "clothes", "clothes_tris", "outfit"), ("Shoes", "shoes", "shoe_tris", "shoe")):
        obj = fit_asset(HumanService, base, asset_type, "clothes/%s/%s.mhclo" % (spec[key], spec[key]), tree, weights)
        obj.name = "%s_%s" % (name, key)
        obj.data.materials.clear()
        obj.data.materials.append(flat_material(obj.name, spec[color_key]))
        parts.append((obj, spec[tris_key]))

    strip_helpers(base, body_index)
    for group in [g.name for g in base.vertex_groups if g.name not in bone_names]:
        base.vertex_groups.remove(base.vertex_groups[group])
    base.name = name + "_body"
    arm.name = name + "_rig"
    base.data.materials.clear()
    base.data.materials.append(flat_material(name + "_skin", spec["skin"], 0.8))

    report = {"name": name, "height_m": round(height, 3), "natural_height_m": round(natural_height, 3)}
    report["body_tris"] = decimate_to(base, spec["body_tris"])
    for obj, tris in parts:
        report[obj.name + "_tris"] = decimate_to(obj, tris)
    for obj in [base] + [p[0] for p in parts]:
        obj.parent = arm
        RigService.ensure_armature_modifier(obj, arm)
    if write_skeleton:
        dump_skeleton(arm)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in [base, arm] + [p[0] for p in parts]:
        obj.select_set(True)
    out = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=False,
                              export_skins=True, export_yup=True, export_morph=False)
    report["total_tris"] = report["body_tris"] + sum(report[o.name + "_tris"] for o, _ in parts)
    report["bytes"] = os.path.getsize(out)
    report["bones"] = len(arm.data.bones)
    log(json.dumps(report))
    return report


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = argv or list(CHARACTERS)
    os.makedirs(OUT_DIR, exist_ok=True)
    reports = []
    for index, name in enumerate(names):
        reports.append(build(name, CHARACTERS[name], write_skeleton=index == 0))
    with open(os.path.join(OUT_DIR, "humans_report.json"), "w", encoding="utf-8") as handle:
        json.dump(reports, handle, indent=1)


main()
