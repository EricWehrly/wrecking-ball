"""The arena cast (player, thug, netter, brute, shieldman, spearman): MakeHuman bodies on the UE4-named `game_engine` rig with modelled
hot-climate gladiator gear, as skinned .glb files.

    blender --background --python gen_arena_humans.py [-- player thug ...]   build (all six by default)
    blender --background --python gen_arena_humans.py -- --preview           Workbench renders of the built .glb files

Writes assets/characters/arena/<name>.glb and arena_report.json; previews go to logs/blender/arena/. Run from the
project root with MPFB2 and the CC0 system assets set up (NOTES.md, "Characters (MakeHuman)"). docs/CHARACTERS.md.

Most gear is a *body shell*: body faces picked by bone, height or a plane band, copied, cut clean along parallel
planes (`Bands`), pushed out along the normals and closed with a rim back to the skin. Shell vertices are body
vertices, so they carry the body's own skin weights and deform with it. Body faces fully under a `cover` shell are
deleted from the body. Blender space while building: +Z up, the face looks toward -Y, feet at z=0, the character's
right side is -X.
"""
import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

ASSETS_DIR = os.path.abspath(os.environ.get("MH_SYSTEM_ASSETS", ".blender-ext/assets/system"))
OUT_DIR = os.path.abspath("assets/characters/arena")
PREVIEW_DIR = os.path.abspath("logs/blender/arena")
CAST = ["player", "thug", "netter", "brute", "shieldman", "spearman"]
MARGIN = 0.035

PALETTE = {
    "linen": "#E8DEC6", "linen_dirty": "#BFA982", "leather": "#8E5B32", "leather_dark": "#4E321D",
    "bronze": "#B5843C", "hair_dark": "#24180F", "hair_brown": "#4B3020", "eye": "#140E0A",
    "accent_player": "#D9A21E", "accent_thug": "#A3302A", "accent_netter": "#23858A", "accent_brute": "#5B3478",
    "accent_shieldman": "#2F57A3", "accent_spearman": "#5E8A34",
}

TORSO = {"pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r"}
HIPS = {"pelvis", "spine_01", "spine_02", "thigh_l", "thigh_r"}
UP = Vector((0, 0, 1))


def log(*args):
    print("[arena]", *args, flush=True)


def linear(hex_code):
    value = hex_code.lstrip("#")
    channels = [int(value[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels)


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3 - 2 * t)


def triangle_count(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def decimate_to(obj, target_tris):
    """Collapse-decimate to roughly `target_tris`; vertex groups are interpolated, so the skinning survives."""
    before = triangle_count(obj)
    if target_tris is None or before <= target_tris:
        return before
    modifier = obj.modifiers.new("decimate", "DECIMATE")
    modifier.decimate_type = "COLLAPSE"
    modifier.ratio = target_tris / before
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    return triangle_count(obj)


class Bands:
    """Slabs between parallel planes: distance along `direction` from `origin`, kept where inside any range."""

    def __init__(self, origin, direction, ranges):
        self.origin = Vector(origin)
        self.direction = Vector(direction).normalized()
        self.ranges = list(ranges)

    @staticmethod
    def z(low, high):
        return Bands((0, 0, 0), UP, [(low, high)])

    def contains(self, point, margin=0.0):
        distance = (point - self.origin).dot(self.direction)
        return any(low - margin < distance < high + margin for low, high in self.ranges)

    def plane_points(self):
        for low, high in self.ranges:
            for distance in (low, high):
                if abs(distance) < 20:
                    yield self.origin + self.direction * distance


class Materials:
    def __init__(self, prefix):
        self.prefix = prefix
        self.cache = {}

    def get(self, key, color=None, rough=0.75, double_sided=True):
        if key not in self.cache:
            material = bpy.data.materials.new("%s_%s" % (self.prefix, key))
            rgb = linear(color or PALETTE[key])
            material.diffuse_color = (*rgb, 1.0)
            material.use_nodes = True
            bsdf = material.node_tree.nodes["Principled BSDF"]
            bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
            bsdf.inputs["Roughness"].default_value = rough
            if key == "bronze":
                bsdf.inputs["Metallic"].default_value = 0.6
                bsdf.inputs["Roughness"].default_value = 0.45
            material.use_backface_culling = not double_sided
            self.cache[key] = material
        return self.cache[key]


class Body:
    """The rigged, full-resolution body plus everything gear needs to measure and copy it."""

    def __init__(self, name, base, arm, body_index, height):
        self.name, self.base, self.arm, self.height = name, base, arm, height
        self.scale = height / 1.8
        self.materials = Materials(name)
        self.parts = []
        self.cover = set()
        mesh = base.data
        self.bone_names = {b.name for b in arm.data.bones}
        self.group_index = {g.name: g.index for g in base.vertex_groups}
        index_to_bone = {g.index: g.name for g in base.vertex_groups if g.name in self.bone_names}
        count = len(mesh.vertices)
        self.membership = [None] * count
        self.weights = [None] * count
        self.is_body = [False] * count
        for vertex in mesh.vertices:
            groups = {g.group: g.weight for g in vertex.groups}
            self.membership[vertex.index] = set(groups)
            self.is_body[vertex.index] = body_index in groups
            self.weights[vertex.index] = {index_to_bone[g]: w for g, w in groups.items() if g in index_to_bone and w > 0}
        self.coords = [v.co.copy() for v in mesh.vertices]
        self.faces = {}
        self.vert_faces = {}
        for poly in mesh.polygons:
            vids = list(poly.vertices)
            if not all(self.is_body[i] for i in vids):
                continue
            totals = {}
            for i in vids:
                self.vert_faces.setdefault(i, []).append(poly.index)
                for bone, weight in self.weights[i].items():
                    totals[bone] = totals.get(bone, 0.0) + weight
            dominant = max(totals, key=totals.get) if totals else ""
            self.faces[poly.index] = (poly.center.copy(), poly.normal.copy(), dominant, vids)
        self.bvh = BVHTree.FromPolygons(self.coords, [f[3] for f in self.faces.values()])
        self.tree = KDTree(count)
        for i in range(count):
            if self.is_body[i]:
                self.tree.insert(self.coords[i], i)
        self.tree.balance()

    # Measuring -------------------------------------------------------------------------------------------------

    def bone(self, name):
        bone = self.arm.data.bones[name]
        return self.arm.matrix_world @ bone.head_local, self.arm.matrix_world @ bone.tail_local

    def lerp_bone(self, name, t):
        head, tail = self.bone(name)
        return head.lerp(tail, t)

    def t_along(self, name, point):
        head, tail = self.bone(name)
        axis = tail - head
        return (point - head).dot(axis) / axis.length_squared

    def along(self, bone, t0, t1, count=1, duty=1.0):
        """`count` stripes between t0 and t1 along a bone (0 head, 1 tail), each `duty` of its step."""
        head, tail = self.bone(bone)
        length = (tail - head).length
        step = (t1 - t0) / count
        return Bands(head, tail - head, [((t0 + k * step) * length, (t0 + k * step + duty * step) * length)
                                          for k in range(count)])

    def group_center(self, group):
        index = self.group_index[group]
        points = [self.coords[i] for i in range(len(self.coords)) if index in self.membership[i]]
        return sum(points, Vector()) / len(points)

    def in_group(self, face, group):
        index = self.group_index[group]
        return all(index in self.membership[i] for i in self.faces[face][3])

    def surface(self, x, z, side=-1):
        """Point on the body's front (side=-1) or back (side=+1) surface at (x, z)."""
        hit = self.bvh.ray_cast(Vector((x, side * 2.0, z)), Vector((0, -side, 0)))
        return hit[0] if hit[0] is not None else Vector((x, 0, z))

    def select(self, predicate, bands=(), margin=MARGIN):
        return {i for i, (center, normal, dominant, _) in self.faces.items()
                if all(b.contains(center, margin) for b in bands) and predicate(i, center, normal, dominant)}

    def belt_z(self):
        pelvis = self.bone("pelvis")[0].z
        return pelvis + 0.55 * (self.bone("spine_01")[0].z - pelvis) + 0.02 * self.scale

    def brow_z(self):
        return self.group_center("helper-l-eye").z + 0.022 * self.scale

    # Building parts --------------------------------------------------------------------------------------------

    def copy_base(self, label):
        obj = self.base.copy()
        obj.data = self.base.data.copy()
        obj.name = obj.data.name = "%s_%s" % (self.name, label)
        obj.modifiers.clear()
        obj.parent = None
        obj.data.materials.clear()
        bpy.context.scene.collection.objects.link(obj)
        return obj

    def shell(self, label, faces, offset, color, tris=None, cover=False, rim=True, bands=()):
        if not faces:
            log("WARNING empty shell", self.name, label)
            return None
        obj = self.copy_base(label)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bmesh.ops.delete(bm, geom=[f for index, f in enumerate(bm.faces) if index not in faces], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        for band in bands:
            for point in band.plane_points():
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-6,
                                       plane_co=point, plane_no=band.direction)
        if bands:
            outside = [f for f in bm.faces if not all(b.contains(f.calc_center_median()) for b in bands)]
            bmesh.ops.delete(bm, geom=outside, context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.normal_update()
        originals = [(v, v.normal.copy()) for v in bm.verts]
        if rim:
            bmesh.ops.extrude_edge_only(bm, edges=[e for e in bm.edges if e.is_boundary])
        offset *= self.scale ** 0.5
        for vertex, normal in originals:
            vertex.co += normal * offset
        bm.to_mesh(obj.data)
        bm.free()
        if cover:
            inside = {f for f in faces if all(all(b.contains(self.coords[i]) for b in bands) for i in self.faces[f][3])}
            self.cover |= {f for f in inside if all(set(self.vert_faces[i]) <= inside for i in self.faces[f][3])}
        return self.add(obj, color, tris)

    def helper(self, label, group, color, tris=None, keep=None):
        """A MakeHuman helper mesh (eyes, skirt) kept as its own part; `keep(face_center)` trims it."""
        index = self.group_index[group]
        obj = self.copy_base(label)
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if index not in self.membership[v.index]], context="VERTS")
        if keep:
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(obj.data)
        bm.free()
        return self.add(obj, color, tris)

    def primitive(self, label, bm, color, bone=None, tris=None):
        """A modelled part: rigid on `bone`, or skinned from the nearest body vertex when `bone` is None."""
        mesh = bpy.data.meshes.new("%s_%s" % (self.name, label))
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        if bone:
            obj.vertex_groups.new(name=bone).add(range(len(mesh.vertices)), 1.0, "REPLACE")
        else:
            for vertex in mesh.vertices:
                for name, weight in self.weights[self.tree.find(vertex.co)[1]].items():
                    group = obj.vertex_groups.get(name) or obj.vertex_groups.new(name=name)
                    group.add([vertex.index], weight, "REPLACE")
        return self.add(obj, color, tris)

    def rigid_weights(self, obj, bone):
        for group in list(obj.vertex_groups):
            obj.vertex_groups.remove(group)
        obj.vertex_groups.new(name=bone).add(range(len(obj.data.vertices)), 1.0, "REPLACE")

    def skirt_weights(self, obj, top_z, hem_z):
        """Pelvis at the waist blending toward the thigh on each side at the hem, split smoothly at the centre."""
        for group in list(obj.vertex_groups):
            obj.vertex_groups.remove(group)
        groups = {n: obj.vertex_groups.new(name=n) for n in ("pelvis", "thigh_l", "thigh_r")}
        for vertex in obj.data.vertices:
            leg = 0.75 * smoothstep(top_z, hem_z, vertex.co.z)
            left = smoothstep(-0.04, 0.04, vertex.co.x)
            groups["pelvis"].add([vertex.index], 1.0 - leg, "REPLACE")
            groups["thigh_l"].add([vertex.index], leg * left, "REPLACE")
            groups["thigh_r"].add([vertex.index], leg * (1.0 - left), "REPLACE")

    def add(self, obj, color, tris):
        for group in [g for g in obj.vertex_groups if g.name not in self.bone_names]:
            obj.vertex_groups.remove(group)
        obj.data.materials.clear()
        obj.data.materials.append(self.materials.get(color))
        self.parts.append((obj, tris))
        return obj


# Primitive builders (bmesh in Blender space) ------------------------------------------------------------------------

def box(center, size, rotation=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Translation(center) @ Euler(rotation).to_matrix().to_4x4() @ Matrix.Diagonal((*size, 1.0)))
    return bm


def cylinder(center, radius, depth, rotation=(0, 0, 0), segments=10, radius_top=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segments, radius1=radius,
                          radius2=radius if radius_top is None else radius_top, depth=depth)
    bm.transform(Matrix.Translation(center) @ Euler(rotation).to_matrix().to_4x4())
    return bm


def sphere(center, radii, segments=8, rings=6):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=1.0)
    bm.transform(Matrix.Translation(center) @ Matrix.Diagonal((*radii, 1.0)))
    return bm


# Shared gear ---------------------------------------------------------------------------------------------------------

def eyes(body):
    for side in ("l", "r"):
        part = body.helper("eye_" + side, "helper-%s-eye" % side, "eye", tris=48)
        body.rigid_weights(part, "head")


def cropped_hair(body, color, offset=0.009, nape=True):
    head_y = body.bone("head")[0].y
    ear_z = body.group_center("ears").z
    scalp = body.select(lambda i, c, n, d: body.in_group(i, "scalp"))
    if nape:
        scalp |= body.select(lambda i, c, n, d: d == "head" and c.y > head_y + 0.035 * body.scale
                             and c.z > ear_z - 0.035 * body.scale and not body.in_group(i, "ears"))
    body.shell("hair", scalp, offset, color, tris=260)


def beard(body, color):
    lips = body.group_center("lips")
    head_y = body.bone("head")[0].y
    faces = body.select(lambda i, c, n, d: d in ("head", "neck_01") and c.z < lips.z + 0.012 * body.scale
                        and c.z > lips.z - 0.085 * body.scale and c.y < head_y - 0.02 * body.scale
                        and not body.in_group(i, "lips") and n.z < 0.6)
    body.shell("beard", faces, 0.006, color, tris=180)


def belt(body, color, width, offset, z=None, tris=140, label=None):
    z = body.belt_z() if z is None else z
    half = width * body.scale / 2
    bands = [Bands.z(z - half, z + half)]
    body.shell(label or "belt_" + color, body.select(lambda i, c, n, d: d in HIPS, bands), offset, color, tris=tris,
               bands=bands)
    return z


def loincloth(body, color, offset=0.010):
    top = body.belt_z() + 0.01 * body.scale

    def wrapped(i, c, n, d):
        if d in ("pelvis", "spine_01"):
            return True
        return d in ("thigh_l", "thigh_r") and body.t_along(d, c) < 0.12
    bands = [Bands.z(-1.0, top)]
    body.shell("loincloth", body.select(wrapped, bands), offset, color, tris=220, cover=True, bands=bands)


def flaps(body, color, length, width):
    z = body.belt_z()
    s = body.scale
    for side in (-1, 1):
        surface = body.surface(0.0, z - length * s * 0.35, side)
        center = Vector((0.0, surface.y + side * 0.02 * s, z - length * s * 0.5))
        tilt = side * math.radians(8)
        body.primitive("flap_%d" % side, box(center, (width * s, 0.008 * s, length * s), (tilt, 0, 0)), color, bone="pelvis")


def buckle(body, color, z, size=0.05):
    surface = body.surface(0.0, z)
    body.primitive("buckle", box(surface + Vector((0, -0.024 * body.scale, 0)),
                                 (size * body.scale, 0.014 * body.scale, size * 0.8 * body.scale)), color, bone="pelvis")


def sandals(body, color, lacing=True):
    for side in ("l", "r"):
        foot, ball, calf = "foot_" + side, "ball_" + side, "calf_" + side
        body.shell("sole_" + side, body.select(lambda i, c, n, d: d in (foot, ball) and n.z < -0.55), 0.012,
                   "leather_dark", tris=80)
        straps = [body.along(foot, 0.3, 1.0, 2, 0.5)]
        body.shell("sandal_foot_" + side, body.select(lambda i, c, n, d: d in (foot, ball), straps), 0.008, color,
                   tris=120, bands=straps)
        ankle = [body.along(calf, 0.55 if lacing else 0.84, 0.97, 3 if lacing else 1, 0.45 if lacing else 1.0)]
        body.shell("sandal_ankle_" + side, body.select(lambda i, c, n, d: d in (calf, foot), ankle), 0.008, color,
                   tris=160 if lacing else 90, bands=ankle)


def greaves(body, top=0.1, bottom=0.88, sides=("l", "r")):
    s = body.scale
    for side in sides:
        calf, thigh = "calf_" + side, "thigh_" + side
        front = Bands(body.lerp_bone(calf, 0.5), Vector((0, -1, 0)), [(-0.012 * s, 1.0)])
        bands = [body.along(calf, top, bottom), front]
        body.shell("greave_" + side, body.select(lambda i, c, n, d: d in (calf, thigh), bands), 0.014, "bronze",
                   tris=200, cover=True, bands=bands)
        straps = [body.along(calf, top + 0.12, bottom - 0.08, 2, 0.22)]
        body.shell("greave_strap_" + side, body.select(lambda i, c, n, d: d == calf, straps), 0.009, "leather",
                   tris=70, bands=straps)


def manica(body, side, pad_color, segment_color=None, hand_color="leather", pad_stripes=None):
    upper, lower, hand = "upperarm_" + side, "lowerarm_" + side, "hand_" + side
    if pad_stripes:
        upper_bands = [body.along(upper, 0.12, 1.0, pad_stripes, 0.8)]
        lower_bands = [body.along(lower, 0.0, 0.95, pad_stripes + 1, 0.8)]
        body.shell("manica_upper_" + side, body.select(lambda i, c, n, d: d in (upper, lower), upper_bands), 0.009,
                   pad_color, tris=220, bands=upper_bands)
        body.shell("manica_lower_" + side, body.select(lambda i, c, n, d: d in (upper, lower, hand), lower_bands),
                   0.009, pad_color, tris=220, bands=lower_bands)
    else:
        bands = [body.along(upper, 0.12, 9.0)]
        pads = body.select(lambda i, c, n, d: d in (upper, lower, hand) and body.t_along(lower, c) < 1.2, bands)
        body.shell("manica_pad_" + side, pads, 0.008, pad_color, tris=300, cover=True, bands=bands)
    if segment_color:
        upper_bands = [body.along(upper, 0.18, 1.0, 4, 0.74)]
        lower_bands = [body.along(lower, 0.06, 0.86, 5, 0.7)]
        body.shell("manica_upper_seg_" + side, body.select(lambda i, c, n, d: d in (upper, lower), upper_bands), 0.018,
                   segment_color, tris=220, bands=upper_bands)
        body.shell("manica_lower_seg_" + side, body.select(lambda i, c, n, d: d in (upper, lower, hand), lower_bands),
                   0.018, segment_color, tris=260, bands=lower_bands)
    if hand_color:
        bands = [body.along(lower, 0.9, 9.0)]
        palm = body.select(lambda i, c, n, d: d in (lower, hand), bands)
        body.shell("hand_wrap_" + side, palm, 0.012, hand_color, tris=100, bands=bands)


def arm_wraps(body, side, color, start=0.45, count=6):
    lower, hand = "lowerarm_" + side, "hand_" + side
    bands = [body.along(lower, start, 1.32, count, 0.8)]
    body.shell("wrap_" + side, body.select(lambda i, c, n, d: d in (lower, hand), bands), 0.008, color, tris=220,
               bands=bands)


def shoulder_guard(body, side, offset=0.022, reach=0.45, inner=0.07):
    """A cap over the shoulder: the top of the upper arm down to `reach`, in toward the neck by `inner` metres."""
    upper = "upperarm_" + side
    joint, elbow = body.bone(upper)
    sign = 1 if side == "l" else -1
    axis = Vector((elbow.x - joint.x, 0, elbow.z - joint.z)).normalized()
    top_side = Vector((-axis.z, 0, axis.x)) if axis.x * sign > 0 else Vector((axis.z, 0, -axis.x))
    if top_side.z < 0:
        top_side = -top_side
    s = body.scale
    bands = [body.along(upper, -3.0, reach), Bands(joint, top_side, [(-0.015 * s, 5.0)]),
             Bands(joint, Vector((sign, 0, 0)), [(-inner * s, 5.0)])]
    faces = body.select(lambda i, c, n, d: (c - joint).length < 0.2 * s
                        and d in ("clavicle_" + side, upper, "spine_03"), bands)
    body.shell("shoulder_" + side, faces, offset, "bronze", tris=180, bands=bands)


def strap(body, label, start, end, width, bones, offset, color, tris=220):
    direction = Vector((end.x - start.x, 0, end.z - start.z)).normalized()
    normal = direction.cross(Vector((0, 1, 0))).normalized()
    bands = [Bands(start, normal, [(-width * body.scale / 2, width * body.scale / 2)]),
             Bands.z(min(start.z, end.z) - 0.03, max(start.z, end.z) + 0.15)]
    body.shell(label, body.select(lambda i, c, n, d: d in bones, bands), offset, color, tris=tris, bands=bands)


def skirt(body, color, hem_t, offset=0.0, tris=260):
    hem_z = body.lerp_bone("thigh_l", hem_t).z
    top_z = body.belt_z() - 0.03 * body.scale
    part = body.helper("skirt", "helper-skirt", color, tris=tris, keep=lambda c: hem_z < c.z < top_z)
    pelvis_y = body.bone("pelvis")[0].y
    if offset:
        for vertex in part.data.vertices:
            radial = Vector((vertex.co.x, vertex.co.y - pelvis_y, 0))
            if radial.length > 1e-4:
                vertex.co += radial.normalized() * offset * body.scale
    top = max(v.co.z for v in part.data.vertices)
    body.skirt_weights(part, top, hem_z)
    return part


# The cast ------------------------------------------------------------------------------------------------------------

def gear_player(body):
    s = body.scale
    eyes(body)
    cropped_hair(body, "hair_dark")
    loincloth(body, "linen")
    skirt(body, "linen", 0.30, offset=0.012)
    belt_z = belt(body, "leather", 0.075, 0.026)
    belt(body, "accent_player", 0.024, 0.03, z=belt_z - 0.05 * s, tris=100, label="sash")
    buckle(body, "bronze", belt_z, 0.06)
    shoulder_l = body.lerp_bone("clavicle_l", 0.7) + Vector((0, 0, 0.045 * s))
    hip_r = Vector((body.bone("thigh_r")[0].x * 0.85, 0, belt_z))
    strap(body, "baldric", shoulder_l, hip_r, 0.05, TORSO, 0.017, "leather_dark", tris=260)
    chest_z = body.group_center("nipple").z + 0.01 * s
    strap(body, "chest_strap", Vector((-1, 0, chest_z)), Vector((1, 0, chest_z)), 0.035, TORSO - {"pelvis"}, 0.014,
          "leather_dark", tris=200)
    ratio = (shoulder_l.z - chest_z) / (shoulder_l.z - hip_r.z)
    cross = shoulder_l.lerp(hip_r, ratio)
    disc = body.surface(cross.x, chest_z)
    body.primitive("phalera", cylinder(disc + Vector((0, -0.026 * s, 0)), 0.034 * s, 0.012 * s,
                                       rotation=(math.radians(90), 0, 0)), "bronze", bone="spine_03")
    manica(body, "r", "linen_dirty", segment_color="bronze")
    shoulder_guard(body, "r")
    arm_wraps(body, "l", "linen", start=0.55, count=4)
    sandals(body, "leather")


def gear_thug(body):
    s = body.scale
    eyes(body)
    cropped_hair(body, "hair_brown", nape=False)
    beard(body, "hair_brown")
    loincloth(body, "linen_dirty")
    belt(body, "accent_thug", 0.045, 0.02)
    flaps(body, "accent_thug", 0.2, 0.15)
    arm_wraps(body, "l", "linen_dirty")
    arm_wraps(body, "r", "linen_dirty")
    brow = body.brow_z()
    bands = [Bands.z(brow + 0.006 * s, brow + 0.034 * s)]
    body.shell("headband", body.select(lambda i, c, n, d: d == "head", bands), 0.015, "accent_thug", tris=120,
               bands=bands)
    for side in ("l", "r"):
        calf = "calf_" + side
        ankle = [body.along(calf, 0.8, 0.98, 3, 0.75)]
        body.shell("ankle_" + side, body.select(lambda i, c, n, d: d in (calf, "foot_" + side), ankle), 0.008,
                   "linen_dirty", tris=110, bands=ankle)


def gear_netter(body):
    s = body.scale
    eyes(body)
    cropped_hair(body, "hair_dark")
    head = body.bone("head")[0]
    body.primitive("bun", sphere(Vector((0, head.y + 0.088 * s, head.z + 0.055 * s)), (0.042 * s, 0.04 * s, 0.038 * s)),
                   "hair_dark", bone="head")
    armpit = Vector((-0.15 * s, 0, body.group_center("nipple").z + 0.05 * s))
    exomis = Bands(armpit, Vector((0.74, 0, -0.67)), [(0.0, 5.0)])
    bands = [exomis, Bands.z(body.lerp_bone("thigh_l", 0.04).z, 5.0)]
    body.shell("tunic", body.select(lambda i, c, n, d: d in TORSO, bands), 0.010, "accent_netter", tris=480,
               cover=True, bands=bands)
    skirt(body, "accent_netter", 0.38, offset=0.010)
    belt_z = belt(body, "leather", 0.035, 0.02)
    buckle(body, "bronze", belt_z, 0.035)
    shoulder_guard(body, "l", offset=0.02, reach=0.35, inner=0.08)
    joint = body.bone("upperarm_l")[0]
    plate = box(joint + Vector((0.045 * s, 0.0, 0.085 * s)), (0.016 * s, 0.16 * s, 0.11 * s), (0, math.radians(-28), 0))
    body.primitive("galerus", plate, "bronze", bone="clavicle_l")
    manica(body, "l", "linen", hand_color="leather", pad_stripes=5)
    greaves(body, top=0.42, bottom=0.88)
    sandals(body, "leather", lacing=False)


def gear_brute(body):
    s = body.scale
    eyes(body)
    beard(body, "hair_dark")
    loincloth(body, "linen_dirty", offset=0.012)
    belt_z = body.belt_z()
    wrap_bands = [Bands((0, 0, belt_z), UP, [(0.045 * s * k - 0.01 * s, 0.045 * s * k + 0.031 * s) for k in range(4)])]
    body.shell("belly_wrap", body.select(lambda i, c, n, d: d in TORSO, wrap_bands), 0.022, "accent_brute", tris=360,
               bands=wrap_bands)
    belt(body, "leather", 0.05, 0.03, z=belt_z - 0.005 * s)
    buckle(body, "bronze", belt_z - 0.005 * s, 0.07)
    brow = body.brow_z()
    head_y = body.bone("head")[0].y
    tilt = Bands((0, head_y, brow), Vector((0, 0.55, 1.0)), [(0.0, 5.0)])
    helmet = body.select(lambda i, c, n, d: d in ("head", "neck_01"), [tilt])
    body.shell("helmet", helmet, 0.026, "bronze", tris=300, cover=True, bands=[tilt])
    eye_y = body.group_center("helper-l-eye").y
    lips_z = body.group_center("lips").z
    guard = [Bands((0, head_y, brow), Vector((0, 0.55, 1.0)), [(-5.0, 0.0)]),
             Bands((0, eye_y + 0.035 * s, 0), Vector((0, 1, 0)), [(0.0, 5.0)]), Bands.z(lips_z - 0.03 * s, 5.0)]
    sides = body.select(lambda i, c, n, d: d in ("head", "neck_01"), guard)
    body.shell("helmet_guard", sides, 0.026, "bronze", tris=200, cover=True, bands=guard)
    inside = [body.faces[f][0] for f in helmet if tilt.contains(body.faces[f][0])]
    top = max(c.z for c in inside)
    center_y = sum((c.y for c in inside), 0.0) / len(inside)
    half_width = max(abs(c.x) for c in inside)
    body.primitive("crest", box(Vector((0, center_y + 0.015 * s, top + 0.035 * s)), (0.034 * s, 0.25 * s, 0.09 * s),
                                (math.radians(-8), 0, 0)), "accent_brute", bone="head")
    body.primitive("brim", cylinder(Vector((0, center_y, brow - 0.004 * s)), half_width + 0.05 * s, 0.012 * s,
                                    rotation=(math.radians(-12), 0, 0), segments=14,
                                    radius_top=half_width + 0.035 * s), "bronze", bone="head")
    greaves(body, top=-0.04, bottom=0.9)
    for side in ("l", "r"):
        thigh = "thigh_" + side
        pads = [body.along(thigh, 0.36, 0.9, 4, 0.84)]
        body.shell("thigh_pad_" + side, body.select(lambda i, c, n, d: d in (thigh, "calf_" + side), pads), 0.015,
                   "linen_dirty", tris=170, bands=pads)
    manica(body, "l", "leather_dark", hand_color="leather", pad_stripes=6)
    arm_wraps(body, "r", "linen_dirty", start=0.4, count=5)
    sandals(body, "leather_dark", lacing=False)


def gear_shieldman(body):
    s = body.scale
    eyes(body)
    loincloth(body, "linen")
    skirt(body, "accent_shieldman", 0.36, offset=0.014)
    belt_z = belt(body, "leather", 0.07, 0.034)
    buckle(body, "bronze", belt_z, 0.055)
    nipple_z = body.group_center("nipple").z
    spine_y = body.bone("spine_02")[0].y
    front = Bands((0, spine_y, 0), Vector((0, -1, 0)), [(-0.015 * s, 5.0)])
    plate = [Bands.z(belt_z + 0.03 * s, nipple_z + 0.085 * s), front]
    body.shell("cuirass", body.select(lambda i, c, n, d: d in TORSO, plate), 0.024, "bronze", tris=420, cover=True,
               bands=plate)
    body.shell("cuirass_skirt", body.select(lambda i, c, n, d: d in TORSO, [Bands.z(belt_z + 0.03 * s, belt_z + 0.075 * s)]),
               0.032, "leather_dark", tris=140, bands=[Bands.z(belt_z + 0.03 * s, belt_z + 0.075 * s)])
    brow = body.brow_z()
    head_y = body.bone("head")[0].y
    ear_z = body.group_center("ears").z
    tilt = Bands((0, head_y, brow), Vector((0, 0.35, 1.0)), [(0.0, 5.0)])
    helmet = body.select(lambda i, c, n, d: d in ("head", "neck_01"), [tilt])
    body.shell("helmet", helmet, 0.022, "bronze", tris=300, cover=True, bands=[tilt])
    nape = [Bands((0, head_y, 0), Vector((0, 1, 0)), [(0.015 * s, 5.0)]), Bands.z(ear_z - 0.09 * s, brow - 0.01 * s)]
    body.shell("neck_guard", body.select(lambda i, c, n, d: d in ("head", "neck_01"), nape), 0.03, "bronze", tris=160,
               cover=True, bands=nape)
    inside = [body.faces[f][0] for f in helmet if tilt.contains(body.faces[f][0])]
    top = max(c.z for c in inside)
    center_y = sum((c.y for c in inside), 0.0) / len(inside)
    body.primitive("crest", box(Vector((0, center_y, top + 0.04 * s)), (0.022 * s, 0.2 * s, 0.1 * s)),
                   "accent_shieldman", bone="head")
    manica(body, "r", "leather_dark", hand_color="leather", pad_stripes=4)
    shoulder_guard(body, "l", offset=0.02, reach=0.4, inner=0.07)
    arm_wraps(body, "l", "leather_dark", start=0.1, count=4)
    greaves(body, top=0.05, bottom=0.9, sides=("l",))
    sandals(body, "leather_dark", lacing=True)


def gear_spearman(body):
    s = body.scale
    eyes(body)
    cropped_hair(body, "hair_dark")
    loincloth(body, "linen_dirty")
    skirt(body, "accent_spearman", 0.30, offset=0.012)
    thigh_z = body.lerp_bone("thigh_l", 0.05).z
    clavicle_z = body.lerp_bone("clavicle_l", 0.5).z
    tunic = [Bands.z(thigh_z, clavicle_z + 0.012 * s)]
    body.shell("tunic", body.select(lambda i, c, n, d: d in TORSO, tunic), 0.010, "accent_spearman", tris=420,
               cover=True, bands=tunic)
    belt_z = belt(body, "leather", 0.05, 0.022)
    buckle(body, "bronze", belt_z, 0.04)
    shoulder_l = body.lerp_bone("clavicle_l", 0.7) + Vector((0, 0, 0.045 * s))
    hip_r = Vector((body.bone("thigh_r")[0].x * 0.85, 0, belt_z))
    strap(body, "baldric", shoulder_l, hip_r, 0.04, TORSO, 0.017, "leather_dark", tris=240)
    brow = body.brow_z()
    head_y = body.bone("head")[0].y
    tilt = Bands((0, head_y, brow + 0.012 * s), Vector((0, 0.25, 1.0)), [(0.0, 5.0)])
    cap = body.select(lambda i, c, n, d: d in ("head", "neck_01"), [tilt])
    body.shell("pilos", cap, 0.02, "bronze", tris=240, cover=True, bands=[tilt])
    inside = [body.faces[f][0] for f in cap if tilt.contains(body.faces[f][0])]
    top = max(c.z for c in inside)
    center_y = sum((c.y for c in inside), 0.0) / len(inside)
    body.primitive("pilos_peak", cylinder(Vector((0, center_y, top + 0.02 * s)), 0.07 * s, 0.07 * s, segments=10,
                                          radius_top=0.012 * s), "bronze", bone="head")
    body.primitive("pilos_band", cylinder(Vector((0, center_y, brow + 0.03 * s)), 0.098 * s, 0.014 * s, segments=14),
                   "accent_spearman", bone="head")
    arm_wraps(body, "l", "leather_dark", start=0.25, count=5)
    arm_wraps(body, "r", "leather_dark", start=0.25, count=5)
    greaves(body, top=0.1, bottom=0.88)
    sandals(body, "leather", lacing=False)


CHARACTERS = {
    "player": {
        "height_m": 1.82, "skin": "#C08A62", "body_tris": 2400, "gear": gear_player,
        "macro": {"gender": 1.0, "age": 0.5, "muscle": 0.85, "weight": 0.6, "proportions": 0.75, "height": 0.7},
    },
    "thug": {
        "height_m": 1.68, "skin": "#A56B47", "body_tris": 2400, "gear": gear_thug,
        "macro": {"gender": 0.9, "age": 0.42, "muscle": 0.62, "weight": 0.45, "proportions": 0.35, "height": 0.4},
    },
    "netter": {
        "height_m": 1.74, "skin": "#D4A27C", "body_tris": 2300, "gear": gear_netter,
        "macro": {"gender": 0.2, "age": 0.4, "muscle": 0.6, "weight": 0.25, "proportions": 0.8, "height": 0.6},
    },
    "brute": {
        "height_m": 1.9, "skin": "#7C4E34", "body_tris": 2300, "gear": gear_brute,
        "macro": {"gender": 1.0, "age": 0.6, "muscle": 0.75, "weight": 1.0, "proportions": 0.3, "height": 0.9},
    },
    "shieldman": {
        "height_m": 1.72, "skin": "#B07650", "body_tris": 2300, "gear": gear_shieldman,
        "macro": {"gender": 1.0, "age": 0.5, "muscle": 0.8, "weight": 0.7, "proportions": 0.3, "height": 0.35},
    },
    "spearman": {
        "height_m": 1.84, "skin": "#C99572", "body_tris": 2300, "gear": gear_spearman,
        "macro": {"gender": 1.0, "age": 0.35, "muscle": 0.45, "weight": 0.2, "proportions": 0.7, "height": 0.8},
    },
}


def strip_body(base, body_index, cover):
    """Delete covered faces, then the MakeHuman helper geometry (everything outside the `body` vertex group)."""
    bm = bmesh.new()
    bm.from_mesh(base.data)
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in sorted(cover)], context="FACES")
    layer = bm.verts.layers.deform.active
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if body_index not in v[layer] or not v.link_faces], context="VERTS")
    bm.to_mesh(base.data)
    bm.free()


def join(objects, name):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    objects[0].name = objects[0].data.name = name
    return objects[0]


def build(name, spec):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.rigservice import RigService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService

    macro = TargetService.get_default_macro_info_dict()
    macro.update(spec["macro"])
    base = HumanService.create_human(mask_helpers=False, feet_on_ground=False, macro_detail_dict=macro)
    TargetService.bake_targets(base)
    bpy.context.view_layer.objects.active = base
    if base.data.shape_keys:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    body_index = base.vertex_groups["body"].index
    lowest = min(v.co.z for v in base.data.vertices if body_index in [g.group for g in v.groups])
    base.location.z = -lowest
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    natural_height = max(v.co.z for v in base.data.vertices if body_index in [g.group for g in v.groups])
    factor = spec["height_m"] / natural_height
    base.scale = (factor, factor, factor)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    arm = HumanService.add_builtin_rig(base, "game_engine", import_weights=True)
    body = Body(name, base, arm, body_index, spec["height_m"])
    spec["gear"](body)

    strip_body(base, body_index, body.cover)
    for group in [g.name for g in base.vertex_groups if g.name not in body.bone_names]:
        base.vertex_groups.remove(base.vertex_groups[group])
    base.name = base.data.name = name + "_body"
    arm.name = name + "_rig"
    base.data.materials.clear()
    base.data.materials.append(body.materials.get("skin", spec["skin"], rough=0.8, double_sided=False))

    report = {"name": name, "height_m": spec["height_m"], "natural_height_m": round(natural_height, 3),
              "covered_faces": len(body.cover)}
    report["body_tris"] = decimate_to(base, spec["body_tris"])
    parts = {}
    for obj, tris in body.parts:
        parts[obj.name[len(name) + 1:]] = decimate_to(obj, tris)
    report["gear_parts_tris"] = parts
    gear = join([obj for obj, _ in body.parts], name + "_gear")
    report["gear_tris"] = triangle_count(gear)
    for obj in (base, gear):
        obj.parent = arm
        RigService.ensure_armature_modifier(obj, arm)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in (base, arm, gear):
        obj.select_set(True)
    out = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=False,
                              export_skins=True, export_yup=True, export_morph=False)
    report["total_tris"] = report["body_tris"] + report["gear_tris"]
    report["bytes"] = os.path.getsize(out)
    report["bones"] = len(arm.data.bones)
    report["materials"] = sorted(m.name for m in body.materials.cache.values())
    log(json.dumps(report))
    return report


# Preview -------------------------------------------------------------------------------------------------------------

POSE = {
    "upperarm_r": (0, 0, math.radians(-70)), "lowerarm_r": (0, 0, math.radians(-60)),
    "thigh_l": (math.radians(-45), 0, 0), "calf_l": (math.radians(70), 0, 0),
    "spine_02": (0, math.radians(20), 0), "upperarm_l": (0, 0, math.radians(40)),
}


def built_cast():
    return [name for name in CAST if os.path.isfile(os.path.join(OUT_DIR, name + ".glb"))]


def import_cast(spacing, turn=0.0, posed=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cast = built_cast()
    for index, name in enumerate(cast):
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(OUT_DIR, name + ".glb"))
        for obj in set(bpy.data.objects) - before:
            if obj.parent is None:
                obj.rotation_mode = "XYZ"
                obj.location.x += (index - (len(cast) - 1) / 2) * spacing
                obj.rotation_euler.z += turn
            if posed and obj.type == "ARMATURE":
                for bone_name, rotation in POSE.items():
                    pose_bone = obj.pose.bones.get(bone_name)
                    if pose_bone:
                        pose_bone.rotation_mode = "XYZ"
                        pose_bone.rotation_euler = rotation
    for obj in list(bpy.data.objects):
        if obj.name.startswith("Icosphere"):
            bpy.data.objects.remove(obj)
    return cast


def render(path, location, rotation, ortho_scale, resolution=(1600, 800), lens=None):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_cavity = True
    scene.render.resolution_x, scene.render.resolution_y = resolution
    camera_data = bpy.data.cameras.new("cam")
    if lens:
        camera_data.lens = lens
    else:
        camera_data.type = "ORTHO"
        camera_data.ortho_scale = ortho_scale
    camera = bpy.data.objects.new("cam", camera_data)
    scene.collection.objects.link(camera)
    camera.location = location
    camera.rotation_euler = rotation
    scene.camera = camera
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera)
    log("wrote", path)


def preview(only):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    views = (("front", 0.0, False), ("side", math.radians(-90), False), ("back", math.radians(180), False),
             ("posed", math.radians(-30), True))
    for label, turn, posed in views:
        if only and label not in only:
            continue
        import_cast(1.05, turn, posed)
        render(os.path.join(PREVIEW_DIR, label + ".png"), Vector((0, -8, 0.95)), (math.radians(90), 0, 0), 1.15 * len(built_cast()))
    cast = built_cast()
    for index, name in enumerate(cast):
        if only and name not in only:
            continue
        import_cast(1.05)
        x = (index - (len(cast) - 1) / 2) * 1.05
        render(os.path.join(PREVIEW_DIR, "closeup_%s.png" % name), Vector((x + 1.6, -2.6, 1.35)),
               (math.radians(82), 0, math.radians(32)), 0, resolution=(900, 1100), lens=50)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview([a for a in argv if a != "--preview"])
        return
    names = argv or CAST
    os.makedirs(OUT_DIR, exist_ok=True)
    report_path = os.path.join(OUT_DIR, "arena_report.json")
    reports = {}
    if os.path.isfile(report_path):
        with open(report_path, encoding="utf-8") as handle:
            reports = {r["name"]: r for r in json.load(handle)}
    for name in names:
        reports[name] = build(name, CHARACTERS[name])
    with open(report_path, "w", encoding="utf-8") as handle:
        json.dump([reports[n] for n in CAST if n in reports], handle, indent=1)


main()
