"""Greybox-plus guns for the ball (feature: gun-models). Run from the project root:
    blender --background --python tools/blender/gen_guns.py            (native)
    blender.sh gen_guns.py                                             (toolkit docker route)
Writes assets/guns/pistol.glb, rifle.glb, cannon.glb (relative to the working directory) and re-imports each to check it.

DESIGN: three cheap, chunky silhouettes that read at a glance from a distant camera: a pistol (short, one grip, amber
muzzle), a rifle (long barrel, stock, magazine, scope, lime muzzle) and a cannon (fat tube on a block, orange muzzle ring).
Boxes and 8-sided prisms only, a vertex colour per part, no textures. The engine owns the real material.
ORIENTATION: authored with the barrel along +Y, width along X, up along Z. The glTF exporter maps (x, y, z) to
(x, z, -y), so in Godot the barrel points along -Z, width X, up Y. The origin is the centre of the rear face of the gun:
the mount point that sits on the ball, with the barrel running outward from it. `Muzzle` is an empty at the barrel tip.
"""
import math
import os
import sys

import bmesh
import bpy
import mathutils

# ===== PARAMETERS — edit, regenerate, look =====
OUTPUT_DIR = "assets/guns"          # relative to the working directory
TRIANGLE_BUDGET = 300               # per gun, after triangulation
PRISM_SEGMENTS = 8                  # sides of every barrel/tube
SINK = 0.004                        # metres: attached parts overlap their neighbour by this much

STEEL = "#7A828F"                   # main body
DARK = "#2E333B"                    # grips, stocks, magazines
PISTOL_ACCENT = "#F0B040"           # amber
RIFLE_ACCENT = "#8CCB4A"            # lime
CANNON_ACCENT = "#F07A2A"           # orange

# Pistol: slide on top, raked grip below, short muzzle.
PISTOL_SLIDE = (0.050, 0.170, 0.050)
PISTOL_GRIP = (0.046, 0.055, 0.085)
PISTOL_GRIP_RAKE_DEG = 14.0
PISTOL_MUZZLE_RADIUS = 0.017
PISTOL_MUZZLE_LENGTH = 0.045

# Rifle: stock, receiver, long barrel, magazine, scope.
RIFLE_STOCK = (0.040, 0.070, 0.070)
RIFLE_RECEIVER = (0.050, 0.095, 0.060)
RIFLE_HANDGUARD = (0.046, 0.065, 0.046)
RIFLE_BARREL_RADIUS = 0.012
RIFLE_BARREL_LENGTH = 0.065
RIFLE_MAGAZINE = (0.032, 0.036, 0.075)
RIFLE_SCOPE_RADIUS = 0.016
RIFLE_SCOPE_LENGTH = 0.070
RIFLE_MUZZLE_RADIUS = 0.017
RIFLE_MUZZLE_LENGTH = 0.025

# Cannon: block base, fat tube, muzzle ring, side drum.
CANNON_BASE = (0.140, 0.070, 0.110)
CANNON_TUBE_RADIUS = 0.052
CANNON_TUBE_LENGTH = 0.150
CANNON_RING_RADIUS = 0.066
CANNON_RING_LENGTH = 0.040
CANNON_DRUM_RADIUS = 0.034
CANNON_DRUM_LENGTH = 0.060
CANNON_SIGHT = (0.030, 0.050, 0.030)


# ===== BUILDERS — pure functions on a bmesh =====
def hex_to_rgba(hex_string):
    """bmesh colour layers are stored sRGB-encoded and the glTF exporter linearises them, so hand it the hex as written."""
    value = hex_string.lstrip("#")
    return tuple(int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4)) + (1.0,)


def paint(bm, verts, color):
    layer = bm.loops.layers.color.get("Col") or bm.loops.layers.color.new("Col")
    rgba = hex_to_rgba(color)
    for face in {face for vert in verts for face in vert.link_faces}:
        for loop in face.loops:
            loop[layer] = rgba


def add_box(bm, center, size, color, rake_deg=0.0):
    """size is the full (x, y, z) extent; rake_deg tilts it about X around its own centre (grips)."""
    made = bmesh.ops.create_cube(bm, size=1.0)
    rotation = mathutils.Matrix.Rotation(math.radians(rake_deg), 4, "X")
    for vert in made["verts"]:
        local = mathutils.Vector((vert.co.x * size[0], vert.co.y * size[1], vert.co.z * size[2]))
        vert.co = rotation @ local + mathutils.Vector(center)
    paint(bm, made["verts"], color)


def add_prism(bm, axis_matrix, offset, radius, length, color):
    """Closed prism: built along Z, turned by axis_matrix, then moved to offset."""
    made = bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=PRISM_SEGMENTS,
        radius1=radius, radius2=radius, depth=length,
    )
    for vert in made["verts"]:
        vert.co = axis_matrix @ vert.co + mathutils.Vector(offset)
    paint(bm, made["verts"], color)


ALONG_Y = mathutils.Matrix.Rotation(math.radians(-90.0), 4, "X")
ALONG_X = mathutils.Matrix.Rotation(math.radians(90.0), 4, "Y")


def add_prism_along_y(bm, y_start, y_end, radius, color, center_x=0.0, center_z=0.0):
    length = y_end - y_start
    add_prism(bm, ALONG_Y, (center_x, y_start + length / 2.0, center_z), radius, length, color)


def build_pistol():
    bm = bmesh.new()
    slide_y = PISTOL_SLIDE[1]
    slide_z = PISTOL_SLIDE[2]
    grip_y = PISTOL_GRIP[1]
    grip_z = PISTOL_GRIP[2]
    add_box(bm, (0.0, slide_y / 2.0, 0.0), PISTOL_SLIDE, STEEL)
    add_box(bm, (0.0, grip_y / 2.0 + 0.010, -(slide_z / 2.0 + grip_z / 2.0 - SINK)), PISTOL_GRIP, DARK, PISTOL_GRIP_RAKE_DEG)
    add_prism_along_y(bm, slide_y - SINK, slide_y + PISTOL_MUZZLE_LENGTH, PISTOL_MUZZLE_RADIUS, PISTOL_ACCENT)
    add_box(bm, (0.0, 0.020, slide_z / 2.0 + 0.006 - SINK), (0.012, 0.016, 0.012), DARK)
    add_box(bm, (0.0, slide_y - 0.020, slide_z / 2.0 + 0.006 - SINK), (0.008, 0.012, 0.012), PISTOL_ACCENT)
    return bm, slide_y + PISTOL_MUZZLE_LENGTH


def build_rifle():
    bm = bmesh.new()
    stock_y = RIFLE_STOCK[1]
    add_box(bm, (0.0, stock_y / 2.0, -0.008), RIFLE_STOCK, DARK)
    receiver_start = stock_y - SINK
    add_box(bm, (0.0, receiver_start + RIFLE_RECEIVER[1] / 2.0, 0.0), RIFLE_RECEIVER, STEEL)
    guard_start = receiver_start + RIFLE_RECEIVER[1] - SINK
    add_box(bm, (0.0, guard_start + RIFLE_HANDGUARD[1] / 2.0, -0.004), RIFLE_HANDGUARD, DARK)
    barrel_start = guard_start + RIFLE_HANDGUARD[1] - SINK
    barrel_end = barrel_start + RIFLE_BARREL_LENGTH
    add_prism_along_y(bm, barrel_start, barrel_end, RIFLE_BARREL_RADIUS, STEEL)
    add_prism_along_y(bm, barrel_end - SINK, barrel_end + RIFLE_MUZZLE_LENGTH, RIFLE_MUZZLE_RADIUS, RIFLE_ACCENT)
    magazine_z = -(RIFLE_RECEIVER[2] / 2.0 + RIFLE_MAGAZINE[2] / 2.0 - SINK)
    add_box(bm, (0.0, receiver_start + 0.050, magazine_z), RIFLE_MAGAZINE, DARK, 8.0)
    scope_z = RIFLE_RECEIVER[2] / 2.0 + RIFLE_SCOPE_RADIUS - SINK
    scope_start = receiver_start + 0.010
    add_prism_along_y(bm, scope_start, scope_start + RIFLE_SCOPE_LENGTH, RIFLE_SCOPE_RADIUS, RIFLE_ACCENT, center_z=scope_z)
    return bm, barrel_end + RIFLE_MUZZLE_LENGTH


def build_cannon():
    bm = bmesh.new()
    base_y = CANNON_BASE[1]
    add_box(bm, (0.0, base_y / 2.0, 0.0), CANNON_BASE, DARK)
    tube_start = base_y - SINK
    tube_end = tube_start + CANNON_TUBE_LENGTH
    add_prism_along_y(bm, tube_start, tube_end, CANNON_TUBE_RADIUS, STEEL)
    add_prism_along_y(bm, tube_end - SINK, tube_end + CANNON_RING_LENGTH, CANNON_RING_RADIUS, CANNON_ACCENT)
    sight_z = CANNON_TUBE_RADIUS + CANNON_SIGHT[2] / 2.0 - SINK
    add_box(bm, (0.0, tube_start + 0.050, sight_z), CANNON_SIGHT, CANNON_ACCENT)
    drum_x = CANNON_BASE[0] / 2.0 + CANNON_DRUM_RADIUS * 0.4
    add_prism(bm, ALONG_X, (drum_x, base_y * 0.55, -0.010), CANNON_DRUM_RADIUS, CANNON_DRUM_LENGTH, STEEL)
    return bm, tube_end + CANNON_RING_LENGTH


GUNS = {"pistol": build_pistol, "rifle": build_rifle, "cannon": build_cannon}


# ===== ASSEMBLY / EXPORT =====
def triangle_count(bm):
    return sum(len(face.verts) - 2 for face in bm.faces)


def make_material():
    material = bpy.data.materials.new("role:gun_palette")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    color_node = nodes.new("ShaderNodeVertexColor")
    color_node.layer_name = "Col"
    material.node_tree.links.new(color_node.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return material


def build_scene(builder):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bm, muzzle_y = builder()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    triangles = triangle_count(bm)
    mesh = bpy.data.meshes.new("Body")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(make_material())
    body = bpy.data.objects.new("Body", mesh)
    bpy.context.scene.collection.objects.link(body)
    muzzle = bpy.data.objects.new("Muzzle", None)
    muzzle.empty_display_type = "ARROWS"
    muzzle.location = (0.0, muzzle_y, 0.0)
    bpy.context.scene.collection.objects.link(muzzle)
    return triangles


def export(name):
    path = os.path.join(os.getcwd(), OUTPUT_DIR, name + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=False, export_apply=True,
        export_animations=False, export_yup=True, export_vertex_color="ACTIVE",
    )
    return path


def reimport_and_measure(path):
    """What the engine will get: nodes, bbox in Godot's frame, triangles."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    low = mathutils.Vector((1e9,) * 3)
    high = -low
    triangles = 0
    names = set()
    has_color = False
    muzzle_godot = None
    for obj in bpy.context.scene.objects:
        names.add(obj.name)
        if obj.name == "Muzzle":
            world = obj.matrix_world.translation
            muzzle_godot = (round(world.x, 3), round(world.z, 3), round(-world.y, 3))
        if obj.type != "MESH":
            continue
        has_color = has_color or len(obj.data.color_attributes) > 0
        for corner in obj.bound_box:
            world = obj.matrix_world @ mathutils.Vector(corner)
            low = mathutils.Vector(map(min, low, world))
            high = mathutils.Vector(map(max, high, world))
        mesh_bm = bmesh.new()
        mesh_bm.from_mesh(obj.data)
        triangles += triangle_count(mesh_bm)
        mesh_bm.free()
    size = high - low
    return {
        "names": sorted(names), "triangles": triangles, "has_vertex_color": has_color,
        "size_godot_xyz": (round(size.x, 3), round(size.z, 3), round(size.y, 3)),
        "min_godot": (round(low.x, 3), round(low.z, 3), round(-high.y, 3)),
        "max_godot": (round(high.x, 3), round(high.z, 3), round(-low.y, 3)),
        "muzzle_godot": muzzle_godot,
    }


def main():
    failures = []
    for name, builder in GUNS.items():
        triangles = build_scene(builder)
        path = export(name)
        report = reimport_and_measure(path)
        print("%-7s tris=%d (budget %d) size(x,y,z godot)=%s min=%s max=%s muzzle(godot)=%s vertex_color=%s -> %s" % (
            name, report["triangles"], TRIANGLE_BUDGET, report["size_godot_xyz"], report["min_godot"],
            report["max_godot"], report["muzzle_godot"], report["has_vertex_color"], path))
        if report["triangles"] != triangles:
            failures.append("%s: triangle count changed on reimport (%d vs %d)" % (name, triangles, report["triangles"]))
        if report["triangles"] > TRIANGLE_BUDGET:
            failures.append("%s: over the triangle budget" % name)
        if not {"Body", "Muzzle"} <= set(report["names"]):
            failures.append("%s: missing Body or Muzzle node" % name)
        if report["muzzle_godot"] is None or report["muzzle_godot"][2] > -0.1:
            failures.append("%s: muzzle is not forward along -Z" % name)
        if report["max_godot"][2] > 0.001:
            failures.append("%s: body extends behind the mount origin" % name)
        if not report["has_vertex_color"]:
            failures.append("%s: palette vertex colours did not survive export" % name)
    for failure in failures:
        print("FAIL", failure)
    if failures:
        sys.exit(1)


main()
