"""Weapon props for the arena cast, as small textured .glb files with a `Grip` empty at the hand-hold.

    blender --background --python gen_arena_weapons.py [-- gladius scutum ...]   build (all seven by default)
    blender --background --python gen_arena_weapons.py -- --preview              renders of the built .glb files

Writes assets/weapons/<name>.glb and weapons_report.json; previews go to logs/blender/weapons/. Run from the project
root. docs/CHARACTERS.md ("Weapons").

Frame, Blender space (Godot space after export in brackets): the weapon's long axis is +Z (+Y), the cutting edge or the
shield's outward face is +Y (-Z, Godot forward), and the origin is the hand-hold, where the `Grip` empty sits. Metres.
Materials are procedural: numpy builds tileable albedo, normal and roughness/metal maps (hammered bronze, grained
wood, brushed and nicked iron, pebbled leather, twisted rope) that ride along as small embedded textures.
"""
import json
import math
import os
import struct
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

OUT_DIR = os.path.abspath("assets/weapons")
HUMAN_DIR = os.path.abspath("assets/characters/arena")
PREVIEW_DIR = os.path.abspath("logs/blender/weapons")
TEXTURE_DIR = os.path.join(PREVIEW_DIR, "textures")
TEXTURE_SIZE = 256
WEAPONS = ["gladius", "scutum", "spear", "hand_axe", "great_axe", "net", "trident"]
TRI_BUDGET = 2000


def log(*args):
    print("[weapons]", *args, flush=True)


# Textures ------------------------------------------------------------------------------------------------------------

def smooth(edge0, edge1, x):
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


def color(r, g, b):
    return np.array([r, g, b], dtype=np.float32)


def fft_noise(shape, rng, beta=2.0, stretch_v=1.0, stretch_u=1.0):
    """Tileable noise, zero mean and unit deviation. Large `stretch_v` elongates features along v (the grain)."""
    height, width = shape
    spectrum = np.fft.fft2(rng.standard_normal(shape))
    fv = np.fft.fftfreq(height)[:, None] * height
    fu = np.fft.fftfreq(width)[None, :] * width
    amplitude = 1.0 / (1.0 + (fu * stretch_u) ** 2 + (fv * stretch_v) ** 2) ** (beta / 2)
    amplitude[0, 0] = 0.0
    out = np.fft.ifft2(spectrum * amplitude).real
    return ((out - out.mean()) / (out.std() + 1e-9)).astype(np.float32)


def cells(shape, rng, count):
    """Tileable distance to the nearest of `count` random points, in units of the mean cell radius."""
    height, width = shape
    ys = (np.arange(height)[:, None] + 0.5) / height
    xs = (np.arange(width)[None, :] + 0.5) / width
    best = np.full(shape, 9.0, dtype=np.float32)
    for px, py in rng.random((count, 2)):
        dx = np.abs(xs - px)
        dy = np.abs(ys - py)
        dx = np.minimum(dx, 1 - dx)
        dy = np.minimum(dy, 1 - dy)
        best = np.minimum(best, dx * dx + dy * dy)
    return np.sqrt(best) / (0.5 / math.sqrt(count))


def normal_map(height_field, strength):
    gu = (np.roll(height_field, -1, axis=1) - np.roll(height_field, 1, axis=1)) * 0.5
    gv = (np.roll(height_field, -1, axis=0) - np.roll(height_field, 1, axis=0)) * 0.5
    normal = np.stack([-gu * strength, -gv * strength, np.ones_like(height_field)], axis=-1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    return normal * 0.5 + 0.5


def pack(albedo, height_field, roughness, metallic, normal_strength, occlusion=None, alpha=None):
    occlusion = np.ones_like(roughness) if occlusion is None else occlusion
    maps = {"albedo": np.clip(albedo, 0, 1), "normal": normal_map(height_field, normal_strength),
            "orm": np.stack([occlusion, np.clip(roughness, 0, 1), np.clip(metallic, 0, 1)], axis=-1)}
    if alpha is not None:
        maps["albedo"] = np.concatenate([maps["albedo"], alpha[..., None]], axis=-1)
    return maps


def tex_bronze(rng, n):
    shape = (n, n)
    dist = cells(shape, rng, 190)
    bowl = np.clip(dist / 1.05, 0, 1) ** 2
    fine = fft_noise(shape, rng, 1.6)
    low = fft_noise(shape, rng, 3.0)
    height_field = bowl + 0.12 * fine
    patina = smooth(0.3, 1.4, 0.7 * low - (bowl - 0.5) * 1.5 + 0.25 * fine)
    base = mix(color(0.80, 0.56, 0.26), color(0.66, 0.44, 0.19), smooth(-1, 1, low))
    base = base + 0.14 * smooth(0.55, 1.0, bowl)[..., None]
    base = mix(base, color(0.30, 0.34, 0.20), 0.75 * patina)
    return pack(base, height_field, 0.34 + 0.32 * patina + 0.05 * fine, 1.0 - 0.5 * patina, 2.5,
                occlusion=1.0 - 0.3 * (1 - bowl) * patina)


def tex_iron(rng, n):
    shape = (n, n)
    forged = fft_noise(shape, rng, 1.5, stretch_u=12)
    low = fft_noise(shape, rng, 3.0)
    pits = smooth(1.5, 2.3, fft_noise(shape, rng, 0.8))
    rust = smooth(0.9, 1.9, low + 0.6 * pits * 3 + 0.3 * fft_noise(shape, rng, 1.2))
    base = mix(color(0.38, 0.39, 0.42), color(0.30, 0.31, 0.34), smooth(-1, 1, low))
    base = base + 0.05 * forged[..., None]
    base = mix(base, color(0.10, 0.09, 0.09), 0.8 * pits)
    base = mix(base, color(0.46, 0.23, 0.10), 0.85 * rust)
    return pack(base, 0.5 * forged - pits, 0.5 + 0.12 * forged + 0.35 * rust, 1.0 - 0.75 * rust, 2.0)


def tex_blade(rng, n, symmetric):
    """u across the blade: 0.5 is the spine of a double-edged blade (symmetric), or u=0 is the cutting edge."""
    shape = (n, n)
    u = ((np.arange(n)[None, :] + 0.5) / n) * np.ones(shape, dtype=np.float32)
    edge = np.abs(u - 0.5) * 2 if symmetric else 1 - u
    streak = fft_noise(shape, rng, 1.4, stretch_v=14)
    spot = smooth(1.4, 2.2, fft_noise(shape, rng, 1.0))
    nick = smooth(1.7, 2.6, fft_noise(shape, rng, 0.5, stretch_u=0.6)) * smooth(0.86, 0.96, edge)
    base = mix(color(0.64, 0.65, 0.68), color(0.46, 0.47, 0.50), 1 - smooth(0.0, 0.9, edge))
    base = base + 0.06 * streak[..., None] + 0.12 * smooth(0.88, 0.99, edge)[..., None]
    base = mix(base, color(0.30, 0.28, 0.26), 0.55 * spot)
    base = mix(base, color(0.22, 0.20, 0.19), 0.8 * nick)
    rough = 0.26 + 0.12 * (1 - edge) + 0.06 * streak + 0.35 * spot + 0.5 * nick
    return pack(base, 0.5 * streak - 1.6 * nick - 0.5 * spot, rough + 0.1, np.full(shape, 0.85, dtype=np.float32), 1.6)


def tex_wood(rng, n):
    shape = (n, n)
    u = ((np.arange(n)[None, :] + 0.5) / n) * np.ones(shape, dtype=np.float32)
    warp = fft_noise(shape, rng, 2.0, stretch_v=10)
    rings = 0.5 + 0.5 * np.sin(2 * np.pi * (u * 6 + 0.35 * warp))
    dark = rings ** 3
    fibre = fft_noise(shape, rng, 1.2, stretch_v=28)
    pores = smooth(1.3, 2.2, fft_noise(shape, rng, 0.9, stretch_v=14))
    tone = np.clip(0.5 * dark + 0.22 * fibre + 0.4 * pores, 0, 1)
    base = mix(color(0.55, 0.37, 0.19), color(0.30, 0.18, 0.09), tone)
    return pack(base, -0.5 * dark + 0.3 * fibre - 0.6 * pores, 0.72 + 0.1 * fibre, np.zeros(shape, np.float32), 1.5)


def tex_leather(rng, n):
    shape = (n, n)
    pebble = np.clip(cells(shape, rng, 700) / 1.0, 0, 1) ** 1.5
    crease = 1 - np.abs(fft_noise(shape, rng, 2.4))
    crease = smooth(0.55, 1.0, crease)
    wear = smooth(0.8, 1.9, fft_noise(shape, rng, 2.6))
    base = mix(color(0.48, 0.30, 0.15), color(0.31, 0.18, 0.09), 0.35 * (1 - pebble) + 0.5 * crease)
    base = mix(base, color(0.60, 0.42, 0.24), 0.35 * wear)
    return pack(base, pebble * 0.6 - crease * 0.9, 0.5 + 0.2 * pebble + 0.15 * wear, np.zeros(shape, np.float32), 2.2)


def tex_rope(rng, n):
    shape = (n, n)
    u = ((np.arange(n)[None, :] + 0.5) / n) * np.ones(shape, dtype=np.float32)
    v = ((np.arange(n)[:, None] + 0.5) / n) * np.ones(shape, dtype=np.float32)
    twist = np.abs(np.sin(np.pi * (u * 6 + v * 3 + 0.12 * fft_noise(shape, rng, 2.0))))
    fuzz = fft_noise(shape, rng, 0.9, stretch_v=2.0)
    base = mix(color(0.36, 0.26, 0.14), color(0.72, 0.60, 0.40), smooth(0.05, 0.85, twist))
    base = base + 0.05 * fuzz[..., None]
    return pack(base, twist * 1.2 + 0.12 * fuzz, 0.88 + 0.05 * fuzz, np.zeros(shape, np.float32), 2.0,
                occlusion=0.55 + 0.45 * smooth(0.05, 0.85, twist))


def tex_lead(rng, n):
    shape = (n, n)
    low = fft_noise(shape, rng, 2.6)
    dents = fft_noise(shape, rng, 1.0)
    oxide = smooth(0.2, 1.6, low)
    base = mix(color(0.40, 0.41, 0.45), color(0.62, 0.62, 0.62), 0.6 * oxide) + 0.03 * dents[..., None]
    return pack(base, 0.6 * dents, 0.7 + 0.2 * oxide, 0.6 - 0.4 * oxide, 1.6)


def tex_shield_face(rng, n):
    """Painted, dyed leather for the scutum's face: a border band, a roundel and a spine line, chipped."""
    height, width = n * 3 // 2, n
    shape = (height, width)
    x = (np.arange(width)[None, :] + 0.5) / width * np.ones(shape, dtype=np.float32)
    y = (np.arange(height)[:, None] + 0.5) / height * np.ones(shape, dtype=np.float32)
    xm, ym = (x - 0.5) * 0.62, (y - 0.5) * 0.92
    inset = np.minimum(np.minimum(x, 1 - x) * 0.62, np.minimum(y, 1 - y) * 0.92)
    radius = np.hypot(xm, ym)
    band = ((inset > 0.034) & (inset < 0.058)) | ((inset > 0.072) & (inset < 0.079))
    ring = ((radius > 0.112) & (radius < 0.13)) | ((radius > 0.15) & (radius < 0.157))
    spine = (np.abs(xm) < 0.0055) & (radius > 0.16) & (inset > 0.08)
    painted = (band | ring | spine).astype(np.float32)
    pebble = np.clip(cells(shape, rng, 900) / 1.0, 0, 1) ** 1.5
    crease = smooth(0.55, 1.0, 1 - np.abs(fft_noise(shape, rng, 2.4)))
    chip = smooth(0.9, 1.9, fft_noise(shape, rng, 1.6) + 1.4 * smooth(0.06, 0.0, inset))
    dye = mix(color(0.15, 0.27, 0.52), color(0.09, 0.17, 0.36), 0.4 * (1 - pebble) + 0.5 * crease)
    paint = mix(color(0.84, 0.72, 0.42), color(0.62, 0.50, 0.28), 0.4 * crease)
    base = mix(dye, paint, painted * (1 - chip))
    base = mix(base, color(0.34, 0.24, 0.14), 0.8 * chip * painted)
    rough = 0.55 + 0.2 * pebble + 0.15 * painted
    return pack(base, pebble * 0.5 - crease * 0.7 + 0.5 * painted * (1 - chip), rough, np.zeros(shape, np.float32), 2.0)


def tex_net(rng, n):
    shape = (n, n)
    u = ((np.arange(n)[None, :] + 0.5) / n) * np.ones(shape, dtype=np.float32)
    v = ((np.arange(n)[:, None] + 0.5) / n) * np.ones(shape, dtype=np.float32)
    a, b = (u + v) * 3, (u - v) * 3
    da, db = np.abs(a - np.round(a)), np.abs(b - np.round(b))
    line = np.maximum(1 - smooth(0.07, 0.12, da), 1 - smooth(0.07, 0.12, db))
    knot = (1 - smooth(0.1, 0.2, np.hypot(da, db)))
    fuzz = fft_noise(shape, rng, 0.9)
    base = mix(color(0.36, 0.27, 0.15), color(0.70, 0.58, 0.38), 0.5 + 0.2 * fuzz) + 0.05 * knot[..., None]
    alpha = np.clip(line + knot, 0, 1)
    return pack(base, line * 0.8 + knot * 0.5, np.full(shape, 0.9, np.float32), np.zeros(shape, np.float32), 1.5,
                alpha=alpha)


# key -> (texture function, tile size in metres for box and cylinder projections, alpha)
TEXTURES = {
    "bronze": (tex_bronze, 0.30), "iron": (tex_iron, 0.30), "wood": (tex_wood, 0.25), "leather": (tex_leather, 0.20),
    "rope": (tex_rope, 0.10), "lead": (tex_lead, 0.10), "net": (tex_net, 0.12), "shield_face": (tex_shield_face, 1.0),
    "blade": (lambda rng, n: tex_blade(rng, n, True), 0.25), "axehead": (lambda rng, n: tex_blade(rng, n, False), 0.25),
}
FILE_FORMAT = {"albedo": "PNG", "normal": "PNG", "orm": "PNG"}


def make_image(name, array, srgb):
    """Write the map to a PNG and load that, so the exporter embeds real file bytes. Blender sRGB-encodes the pixels
    it saves, so they are decoded first and the file holds the map's own values."""
    height, width, channels = array.shape
    scratch = bpy.data.images.new(name + "_src", width, height, alpha=channels == 4, float_buffer=False)
    rgba = np.ones((height, width, 4), dtype=np.float32)
    rgba[..., :channels] = array
    colour = rgba[..., :3]
    rgba[..., :3] = np.where(colour <= 0.04045, colour / 12.92, ((colour + 0.055) / 1.055) ** 2.4)
    scratch.pixels.foreach_set(rgba.ravel())
    scratch.file_format = "PNG"
    scratch.filepath_raw = os.path.join(TEXTURE_DIR, name + ".png")
    scratch.save()
    bpy.data.images.remove(scratch)
    image = bpy.data.images.load(os.path.join(TEXTURE_DIR, name + ".png"))
    image.name = name
    image.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    image.pack()
    return image


def make_material(key, seed):
    function, _ = TEXTURES[key]
    maps = function(np.random.default_rng(seed), TEXTURE_SIZE)
    material = bpy.data.materials.new(key)
    material.use_nodes = True
    material.use_backface_culling = False
    tree = material.node_tree
    bsdf = tree.nodes["Principled BSDF"]
    bsdf.inputs["Specular IOR Level"].default_value = 0.5

    def image_node(label, srgb):
        node = tree.nodes.new("ShaderNodeTexImage")
        node.image = make_image("%s_%s" % (key, label), maps[label], srgb)
        node.interpolation = "Linear"
        return node
    albedo = image_node("albedo", True)
    tree.links.new(albedo.outputs["Color"], bsdf.inputs["Base Color"])
    if maps["albedo"].shape[-1] == 4:
        tree.links.new(albedo.outputs["Alpha"], bsdf.inputs["Alpha"])
    orm = image_node("orm", False)
    split = tree.nodes.new("ShaderNodeSeparateColor")
    tree.links.new(orm.outputs["Color"], split.inputs["Color"])
    tree.links.new(split.outputs["Green"], bsdf.inputs["Roughness"])
    tree.links.new(split.outputs["Blue"], bsdf.inputs["Metallic"])
    normal = image_node("normal", False)
    bump = tree.nodes.new("ShaderNodeNormalMap")
    tree.links.new(normal.outputs["Color"], bump.inputs["Color"])
    tree.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return material


# Geometry ------------------------------------------------------------------------------------------------------------

def ring_ellipse(z, rx, ry, segments, cx=0.0, cy=0.0):
    if rx <= 0 or ry <= 0:
        return [Vector((cx, cy, z))]
    return [Vector((cx + rx * math.cos(2 * math.pi * k / segments), cy + ry * math.sin(2 * math.pi * k / segments), z))
            for k in range(segments)]


class Builder:
    """Collects every part of one prop into one bmesh with a material slot per texture."""

    def __init__(self, keys, seed):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.verify()
        self.keys = list(keys)
        self.materials = [make_material(key, seed + i) for i, key in enumerate(self.keys)]

    def start(self):
        return len(self.bm.faces)

    def loft(self, rings, closed=True, caps=True, loop=False):
        """Quads between consecutive rings (a single-vertex ring is an apex); returns {vertex: (ring, index)}."""
        bm = self.bm
        verts = [[bm.verts.new(p) for p in ring] for ring in rings]
        where = {v: (i, j) for i, ring in enumerate(verts) for j, v in enumerate(ring)}

        def face(*vs):
            try:
                bm.faces.new(vs)
            except ValueError:
                pass
        pairs = list(range(len(verts) - 1)) + ([len(verts) - 1] if loop else [])
        for i in pairs:
            a, c = verts[i], verts[(i + 1) % len(verts)]
            n, m = len(a), len(c)
            if n == m:
                for j in range(n if closed else n - 1):
                    face(a[j], a[(j + 1) % n], c[(j + 1) % n], c[j])
            elif m == 1:
                for j in range(n if closed else n - 1):
                    face(a[j], a[(j + 1) % n], c[0])
            elif n == 1:
                for j in range(m if closed else m - 1):
                    face(c[(j + 1) % m], c[j], a[0])
        if closed and caps and not loop:
            for ring in (verts[0], verts[-1]):
                if len(ring) > 2:
                    face(*ring)
        return where

    def sweep(self, points, section, closed=False, hints=None, scales=None):
        count = len(points)
        rings = []
        for i, point in enumerate(points):
            before = points[(i - 1) % count] if closed else points[max(i - 1, 0)]
            after = points[(i + 1) % count] if closed else points[min(i + 1, count - 1)]
            tangent = (after - before).normalized()
            hint = hints[i] if hints else Vector((0, 1, 0))
            normal = hint - tangent * hint.dot(tangent)
            if normal.length < 1e-6:
                normal = Vector((1, 0, 0)) - tangent * tangent.x
            normal.normalize()
            binormal = tangent.cross(normal)
            scale = scales[i] if scales else 1.0
            rings.append([point] if scale <= 0 else [point + (normal * a + binormal * b) * scale for a, b in section])
        return self.loft(rings, loop=closed)

    def finish(self, key, start, project="box", matrix=None, smooth_faces=False, where=None, uv=None, outward=None):
        """Assign the material to the faces made since `start`, orient and project them, then place them."""
        bm = self.bm
        bm.faces.ensure_lookup_table()
        faces = [bm.faces[i] for i in range(start, len(bm.faces))]
        if not faces:
            return
        index = self.keys.index(key)
        tile = TEXTURES[key][1]
        solid = outward is None
        if solid:
            bmesh.ops.recalc_face_normals(bm, faces=faces)
        else:
            votes = sum(1 for f in faces if f.normal.dot(outward(f.calc_center_median())) < 0)
            if votes > len(faces) / 2:
                for f in faces:
                    f.normal_flip()
        layer = self.uv
        if project == "custom":
            for f in faces:
                for loop in f.loops:
                    loop[layer].uv = uv(loop.vert, where)
        elif project == "cyl":
            radius = max(math.hypot(l.vert.co.x, l.vert.co.y) for f in faces for l in f.loops)
            count = max(1, round(2 * math.pi * radius / tile))
            for f in faces:
                loops = list(f.loops)
                first = math.atan2(loops[0].vert.co.y, loops[0].vert.co.x)
                for loop in loops:
                    angle = math.atan2(loop.vert.co.y, loop.vert.co.x)
                    angle = first + (angle - first + math.pi) % (2 * math.pi) - math.pi
                    loop[layer].uv = (angle / (2 * math.pi) * count, loop.vert.co.z / tile)
        else:
            for f in faces:
                normal = f.normal
                axis = max(range(3), key=lambda a: abs(normal[a]))
                for loop in f.loops:
                    p = loop.vert.co
                    u, v = ((p.y, p.z), (p.x, p.z), (p.x, p.y))[axis]
                    loop[layer].uv = (u / tile, v / tile)
        for f in faces:
            f.material_index = index
            f.smooth = smooth_faces and len(f.verts) <= 4
        if matrix is not None:
            bmesh.ops.transform(bm, matrix=matrix, verts=list({v for f in faces for v in f.verts}))

    def lathe(self, key, profile, segments=8, matrix=None, rx=1.0, ry=1.0, cx=0.0, cy=0.0, project="cyl"):
        start = self.start()
        self.loft([ring_ellipse(z, r * rx, r * ry, segments, cx, cy) for z, r in profile])
        self.finish(key, start, project, matrix, smooth_faces=True)

    def box(self, key, center, size, matrix=None):
        start = self.start()
        result = bmesh.ops.create_cube(self.bm, size=1.0)
        bmesh.ops.transform(self.bm, matrix=Matrix.Translation(center) @ Matrix.Diagonal((*size, 1.0)),
                            verts=result["verts"])
        self.finish(key, start, "box", matrix)

    def ellipsoid(self, key, center, radii, u_segments=8, v_segments=5, matrix=None, project="box"):
        start = self.start()
        result = bmesh.ops.create_uvsphere(self.bm, u_segments=u_segments, v_segments=v_segments, radius=1.0)
        bmesh.ops.transform(self.bm, matrix=Matrix.Translation(center) @ Matrix.Diagonal((*radii, 1.0)),
                            verts=result["verts"])
        self.finish(key, start, project, matrix, smooth_faces=True)

    def blade(self, key, z0, length, half_width, half_thick, stations=12, across=(0, 1, 0), thick=(1, 0, 0),
              matrix=None):
        """A double-edged leaf blade. `half_width(s)` for s in 0..1 along it; a diamond section, a point at the tip."""
        across, thick = Vector(across), Vector(thick)
        rings, v_values = [], []
        for k in range(stations):
            s = k / (stations - 1)
            z = z0 + length * s
            w = half_width(s)
            if k == stations - 1:
                rings.append([Vector((0, 0, z))])
            else:
                rings.append([across * -w + Vector((0, 0, z)), thick * half_thick + Vector((0, 0, z)),
                              across * w + Vector((0, 0, z)), thick * -half_thick + Vector((0, 0, z))])
            v_values.append(z / 0.25)
        start = self.start()
        where = self.loft(rings)
        u_values = [0.0, 0.5, 1.0, 0.5]
        self.finish(key, start, "custom", matrix, where=where,
                    uv=lambda vert, w: (u_values[w[vert][1] % 4] if len(rings[w[vert][0]]) > 1 else 0.5,
                                        v_values[w[vert][0]]))

    def axe_head(self, z0, z1, reach, thickness, back_y, edge_curve, thickness_curve, samples=12, matrix=None):
        """A wedge head: its edge at +Y, its eye at `back_y`, `edge_curve(t)` how far the edge stands out."""
        rings, v_values = [], []
        for k in range(samples):
            t = k / (samples - 1)
            z = z0 + (z1 - z0) * t
            edge_y = back_y + reach * edge_curve(t)
            half = thickness * thickness_curve(t)
            shoulder_y = edge_y - 0.45 * (edge_y - back_y)
            rings.append([Vector((0, edge_y, z)), Vector((half, shoulder_y, z)), Vector((half, back_y, z)),
                          Vector((-half, back_y, z)), Vector((-half, shoulder_y, z))])
            v_values.append(z / 0.25)
        start = self.start()
        where = self.loft(rings)
        u_values = [0.0, 0.5, 1.0, 1.0, 0.5]
        self.finish("axehead", start, "custom", matrix, where=where,
                    uv=lambda vert, w: (u_values[w[vert][1]], v_values[w[vert][0]]))

    def tube(self, key, points, radii, segments=6, hints=None, matrix=None):
        section = [(math.cos(2 * math.pi * k / segments), math.sin(2 * math.pi * k / segments)) for k in range(segments)]
        start = self.start()
        self.sweep(points, section, hints=hints, scales=radii)
        self.finish(key, start, "box", matrix, smooth_faces=True)

    def build(self, name):
        bm = self.bm
        bm.normal_update()
        mesh = bpy.data.meshes.new(name + "_mesh")
        bm.to_mesh(mesh)
        bm.free()
        for material in self.materials:
            mesh.materials.append(material)
        return mesh


def rot_x(degrees):
    return Matrix.Rotation(math.radians(degrees), 4, "X")


def at(x, y, z, rotation=None):
    return Matrix.Translation((x, y, z)) @ (rotation or Matrix.Identity(4))


# The props -----------------------------------------------------------------------------------------------------------

def build_gladius(b):
    b.lathe("wood", [(-0.058, 0.012), (-0.045, 0.0145), (0.0, 0.0155), (0.045, 0.0145), (0.058, 0.012)], 8, rx=0.8)
    for z in (-0.036, -0.018, 0.0, 0.018, 0.036):
        b.lathe("rope", [(z - 0.006, 0.0158), (z, 0.0172), (z + 0.006, 0.0158)], 8, rx=0.8)
    b.lathe("bronze", [(-0.060, 0.010), (-0.068, 0.019), (-0.082, 0.022), (-0.098, 0.016), (-0.108, 0.0)], 10)
    b.ellipsoid("bronze", (0, 0, 0.068), (0.015, 0.052, 0.011), 10, 5)

    def width(s):
        if s < 0.3:
            return 0.026 + 0.009 * s / 0.3
        if s < 0.62:
            return 0.035 - 0.013 * (s - 0.3) / 0.32
        return 0.022 * (1 - (s - 0.62) / 0.38) ** 0.75
    b.blade("blade", 0.075, 0.48, width, 0.0045, stations=14)


def build_scutum(b):
    height, half_width_angle, radius_out, thickness = 0.92, math.radians(40), 0.46, 0.02
    radius_in = radius_out - thickness
    axis_y = 0.065 - radius_out

    def outline(z):
        t = abs(z) / (height / 2)
        return 1 - 0.3 * max(0.0, (t - 0.84) / 0.16) ** 2

    def surface(radius, theta, z):
        return Vector((radius * math.sin(theta), axis_y + radius * math.cos(theta), z))
    levels = [height / 2 * t for t in (-1, -0.93, -0.78, -0.55, -0.28, 0, 0.28, 0.55, 0.78, 0.93, 1)]
    arcs = 9
    slab = []
    face_rings = []
    for z in levels:
        limit = half_width_angle * outline(z)
        thetas = [-limit + 2 * limit * k / (arcs - 1) for k in range(arcs)]
        slab.append([surface(radius_out, t, z) for t in thetas] + [surface(radius_in, t, z) for t in reversed(thetas)])
        face_rings.append([surface(radius_out + 0.003, t, z) for t in thetas])
    start = b.start()
    b.loft(slab)
    b.finish("wood", start)
    start = b.start()
    where = b.loft(face_rings, closed=False)
    x_extent = radius_out * math.sin(half_width_angle)
    b.finish("shield_face", start, "custom", where=where, outward=lambda p: Vector((p.x, p.y - axis_y, 0)),
             uv=lambda vert, w: (0.5 + vert.co.x / (2 * x_extent), 0.5 + vert.co.z / height))

    perimeter, hints = [], []
    top, bottom = height / 2, -height / 2
    for k in range(9):
        perimeter.append((-half_width_angle * outline(top) + 2 * half_width_angle * outline(top) * k / 8, top))
    for k in range(1, 12):
        z = top - height * k / 12
        perimeter.append((half_width_angle * outline(z), z))
    for k in range(9):
        perimeter.append((half_width_angle * outline(bottom) - 2 * half_width_angle * outline(bottom) * k / 8, bottom))
    for k in range(1, 12):
        z = bottom + height * k / 12
        perimeter.append((-half_width_angle * outline(z), z))
    radius_mid = (radius_out + radius_in) / 2
    points = [surface(radius_mid, theta, z) for theta, z in perimeter]
    hints = [Vector((math.sin(theta), math.cos(theta), 0)) for theta, _ in perimeter]
    section = [(-0.017, -0.011), (0.017, -0.011), (0.017, 0.011), (-0.017, 0.011)]
    start = b.start()
    b.sweep(points, section, closed=True, hints=hints)
    b.finish("bronze", start)

    boss_y = 0.065
    b.lathe("bronze", [(0.0, 0.078), (0.012, 0.078), (0.022, 0.062), (0.034, 0.032), (0.04, 0.0)], 12,
            matrix=at(0, boss_y - 0.001, 0, rot_x(-90)),
            project="box")
    b.box("wood", (0, 0.0, 0), (0.17, 0.028, 0.034))
    for side in (-1, 1):
        b.box("leather", (side * 0.09, 0.022, 0), (0.026, 0.05, 0.05))


def build_spear(b):
    b.lathe("wood", [(-0.72, 0.0145), (-0.3, 0.016), (0.5, 0.0165), (1.32, 0.0135)], 8)
    b.lathe("leather", [(-0.09, 0.0166), (-0.08, 0.0178), (0.08, 0.0178), (0.09, 0.0166)], 8)
    for z in (-0.055, 0.0, 0.055):
        b.lathe("rope", [(z - 0.007, 0.0178), (z, 0.0192), (z + 0.007, 0.0178)], 8)
    b.lathe("bronze", [(-0.715, 0.0185), (-0.735, 0.0195), (-0.8, 0.0135), (-0.9, 0.0)], 8)
    b.lathe("iron", [(1.30, 0.0175), (1.31, 0.021), (1.39, 0.0165), (1.43, 0.0125)], 8)
    b.lathe("bronze", [(1.285, 0.0165), (1.294, 0.0225), (1.318, 0.0225), (1.327, 0.0165)], 8)

    def width(s):
        return 0.012 + 0.025 * math.sin(math.pi * min(1.0, s / 0.8) * 0.5) ** 1.2 if s < 0.4 else \
            0.037 * (1 - (s - 0.4) / 0.6) ** 0.8
    b.blade("blade", 1.42, 0.31, width, 0.0065, stations=12)


def hand_axe_curves(span):
    return (lambda t: 0.22 + 0.78 * math.sin(math.pi * t ** 0.8) ** 0.8,
            lambda t: 0.35 + 0.65 * math.sin(math.pi * t) ** 0.5)


def build_hand_axe(b):
    b.lathe("wood", [(-0.15, 0.0175), (-0.13, 0.0155), (0.1, 0.0148), (0.4, 0.0148), (0.47, 0.0135)], 8, ry=1.25)
    b.lathe("leather", [(-0.11, 0.0158), (-0.1, 0.0175), (0.09, 0.0175), (0.1, 0.0158)], 8, ry=1.25)
    b.lathe("iron", [(0.295, 0.0165), (0.305, 0.0215), (0.395, 0.0215), (0.405, 0.0165)], 8, ry=1.25)
    edge, thickness = hand_axe_curves(0.26)
    b.axe_head(0.18, 0.48, 0.19, 0.02, -0.025, edge, thickness, samples=11)
    b.lathe("rope", [(0.1, 0.0158), (0.11, 0.0176), (0.12, 0.0158)], 8, ry=1.25)


def build_great_axe(b):
    b.lathe("wood", [(-0.45, 0.027), (-0.40, 0.024), (0.5, 0.0245), (1.0, 0.0255)], 8, ry=1.2)
    for low, high in ((-0.17, 0.17), (0.33, 0.6)):
        b.lathe("leather", [(low, 0.0255), (low + 0.01, 0.0270), (high - 0.01, 0.0270), (high, 0.0255)], 8, ry=1.2)
    for z in (-0.17, 0.17, 0.33, 0.6):
        b.lathe("rope", [(z - 0.008, 0.0270), (z, 0.0288), (z + 0.008, 0.0288), (z + 0.016, 0.0270)], 8, ry=1.2)
    b.lathe("iron", [(-0.45, 0.027), (-0.47, 0.036), (-0.5, 0.038), (-0.54, 0.024), (-0.56, 0.0)], 8)
    for side in (-1, 1):
        b.box("iron", (side * 0.0285, -0.002, 0.77), (0.008, 0.04, 0.42))
        b.box("iron", (side * 0.0285, -0.002, 0.77), (0.011, 0.05, 0.02))
    span_z0, span_z1 = 0.34, 1.0
    b.axe_head(span_z0, span_z1, 0.36, 0.026, -0.04, lambda t: 0.32 + 0.68 * (2 * t - 1) ** 2,
               lambda t: 0.3 + 0.7 * math.sin(math.pi * t) ** 0.6, samples=15)
    b.lathe("iron", [(0.0, 0.036), (0.06, 0.028), (0.17, 0.013), (0.27, 0.0)], 8,
            matrix=at(0, -0.035, 0.68, rot_x(90)), project="box")
    b.lathe("iron", [(0.98, 0.0265), (1.0, 0.0285), (1.12, 0.015), (1.24, 0.0)], 8)
    for z in (0.58, 0.72, 0.86):
        for side in (-1, 1):
            b.ellipsoid("bronze", (side * 0.0335, 0.0, z), (0.01, 0.014, 0.014), 6, 4)


def build_net(b):
    folds, rows = 18, 7
    skirt = []
    for r in range(rows):
        s = r / (rows - 1)
        z = -0.03 - 0.31 * s
        ring = []
        for k in range(folds):
            theta = 2 * math.pi * k / folds
            radius = 0.018 + 0.135 * s ** 0.8
            radius *= 1 + 0.2 * s * math.sin(5 * theta + 3 * s) + 0.08 * s * math.sin(2 * theta + 1)
            ring.append(Vector((radius * math.cos(theta), radius * math.sin(theta),
                                z - 0.04 * s * (1 + math.sin(3 * theta)))))
        skirt.append(ring)
    start = b.start()
    where = b.loft(skirt, caps=False)
    b.finish("net", start, "custom", where=where, outward=lambda p: Vector((p.x, p.y, 0)),
             uv=lambda vert, w: (w[vert][1] / folds * 6, w[vert][0] / (rows - 1) * 1.6))
    hem = skirt[-1]
    start = b.start()
    b.sweep(hem, [(0.006 * math.cos(a * math.pi / 2), 0.006 * math.sin(a * math.pi / 2)) for a in range(4)],
            closed=True, hints=[Vector((0, 0, 1))] * folds)
    b.finish("rope", start)
    b.ellipsoid("rope", (0, 0, -0.15), (0.055, 0.055, 0.1), 8, 5)
    b.lathe("rope", [(0.035, 0.0), (0.03, 0.018), (0.0, 0.028), (-0.035, 0.022), (-0.05, 0.0)], 8)
    for k in range(0, folds, 2):
        point = hem[k]
        b.ellipsoid("lead", (point.x * 1.02, point.y * 1.02, point.z - 0.012), (0.019, 0.019, 0.017), 6, 4)
    for k in range(0, folds, 3):
        theta = 2 * math.pi * k / folds
        path = [Vector((0.01 * math.cos(theta), 0.01 * math.sin(theta), -0.04))]
        for s in (0.33, 0.66, 1.0):
            path.append(Vector((0.15 * s ** 0.8 * math.cos(theta), 0.15 * s ** 0.8 * math.sin(theta), -0.03 - 0.31 * s)))
        b.tube("rope", path, [0.005, 0.0045, 0.0045, 0.0045], 4, hints=[Vector((0, 0, 1))] * 4)


def build_trident(b):
    b.lathe("wood", [(-0.9, 0.014), (-0.5, 0.0155), (0.3, 0.0165), (0.93, 0.0155)], 8)
    b.lathe("leather", [(-0.1, 0.0167), (-0.09, 0.018), (0.09, 0.018), (0.1, 0.0167)], 8)
    b.lathe("iron", [(-0.9, 0.0145), (-0.92, 0.017), (-0.98, 0.012), (-1.06, 0.0)], 8)
    b.lathe("bronze", [(0.92, 0.0175), (0.94, 0.0235), (1.0, 0.0225), (1.07, 0.0145)], 8)
    b.lathe("bronze", [(1.06, 0.0125), (1.075, 0.0215), (1.095, 0.0215), (1.108, 0.0125)], 8)

    def centre_width(s):
        return 0.012 + 0.006 * s if s < 0.6 else 0.018 * (1 - (s - 0.6) / 0.4) ** 0.9
    b.blade("blade", 1.1, 0.3, centre_width, 0.0055, stations=10)
    for side in (-1, 1):
        path = [Vector((side * x, 0, z)) for x, z in ((0.01, 1.08), (0.05, 1.11), (0.075, 1.16), (0.078, 1.24),
                                                      (0.074, 1.31), (0.072, 1.4))]
        b.tube("blade", path, [0.011, 0.0095, 0.0085, 0.008, 0.007, 0.0], 6)
        barb = [Vector((side * 0.0765, 0, 1.285)), Vector((side * 0.055, 0, 1.248)), Vector((side * 0.046, 0, 1.226))]
        b.tube("blade", barb, [0.0065, 0.0045, 0.0], 5)


BUILDERS = {
    "gladius": (build_gladius, ["wood", "rope", "bronze", "blade"], "hand_r"),
    "scutum": (build_scutum, ["wood", "shield_face", "bronze", "leather"], "lowerarm_l"),
    "spear": (build_spear, ["wood", "leather", "rope", "bronze", "iron", "blade"], "hand_r"),
    "hand_axe": (build_hand_axe, ["wood", "leather", "iron", "rope", "axehead"], "hand_r"),
    "great_axe": (build_great_axe, ["wood", "leather", "rope", "iron", "axehead", "bronze"], "hand_r"),
    "net": (build_net, ["net", "rope", "lead"], "hand_l"),
    "trident": (build_trident, ["wood", "leather", "iron", "bronze", "blade"], "hand_r"),
}


# Build and export ----------------------------------------------------------------------------------------------------

def triangle_count(mesh):
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)


def patch_glb(path, alpha_materials):
    """Mark alpha-textured materials as cut-out and double-sided in the .glb's JSON chunk."""
    with open(path, "rb") as handle:
        data = handle.read()
    json_length, _ = struct.unpack_from("<II", data, 12)
    document = json.loads(data[20:20 + json_length])
    for material in document.get("materials", []):
        if material.get("name") in alpha_materials:
            material["alphaMode"] = "MASK"
            material["alphaCutoff"] = 0.45
            material["doubleSided"] = True
    encoded = json.dumps(document, separators=(",", ":")).encode("utf-8")
    encoded += b" " * (-len(encoded) % 4)
    rest = data[20 + json_length:]
    total = 12 + 8 + len(encoded) + len(rest)
    with open(path, "wb") as handle:
        handle.write(data[:8] + struct.pack("<I", total) + struct.pack("<II", len(encoded), 0x4E4F534A) + encoded + rest)


def bounds(mesh):
    xs, ys, zs = zip(*[tuple(v.co) for v in mesh.vertices])
    return [round(min(xs), 3), round(min(ys), 3), round(min(zs), 3), round(max(xs), 3), round(max(ys), 3),
            round(max(zs), 3)]


def build(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(TEXTURE_DIR, exist_ok=True)
    function, keys, bone = BUILDERS[name]
    builder = Builder(keys, 1000 + 17 * WEAPONS.index(name))
    function(builder)
    mesh = builder.build(name)
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    body = bpy.data.objects.new(name + "_mesh", mesh)
    bpy.context.scene.collection.objects.link(body)
    body.parent = root
    grip = bpy.data.objects.new("Grip", None)
    grip.empty_display_type = "ARROWS"
    grip.empty_display_size = 0.05
    bpy.context.scene.collection.objects.link(grip)
    grip.parent = root
    extra = {"great_axe": ("Grip2", (0, 0, 0.45))}.get(name)
    if extra:
        second = bpy.data.objects.new(extra[0], None)
        second.location = extra[1]
        bpy.context.scene.collection.objects.link(second)
        second.parent = root

    os.makedirs(OUT_DIR, exist_ok=True)
    out = os.path.join(OUT_DIR, name + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    if os.path.exists(out):
        os.remove(out)  # worktrees share assets by hard link: never write into the old file
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_yup=True,
                              export_image_format="AUTO", export_apply=False)
    patch_glb(out, {"net"} if "net" in keys else set())
    report = {"name": name, "bone": bone, "tris": triangle_count(mesh), "bounds_m_blender": bounds(mesh),
              "bytes": os.path.getsize(out), "materials": keys}
    if report["tris"] > TRI_BUDGET:
        log("WARNING over budget", name, report["tris"])
    log(json.dumps(report))
    return report


# Preview -------------------------------------------------------------------------------------------------------------

def setup_lighting(scene):
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT", "CYCLES"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    if scene.render.engine == "CYCLES":
        scene.cycles.samples = 24
        scene.cycles.device = "CPU"
    world = bpy.data.worlds.new("preview")
    scene.world = world
    world.use_nodes = True
    tree = world.node_tree
    tree.nodes.clear()
    sky = tree.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "MULTIPLE_SCATTERING"
    sky.sun_elevation = math.radians(45)
    sky.sun_rotation = math.radians(210)
    lit = tree.nodes.new("ShaderNodeBackground")
    flat = tree.nodes.new("ShaderNodeBackground")
    flat.inputs["Color"].default_value = (0.42, 0.43, 0.46, 1)
    path = tree.nodes.new("ShaderNodeLightPath")
    chooser = tree.nodes.new("ShaderNodeMixShader")
    output = tree.nodes.new("ShaderNodeOutputWorld")
    tree.links.new(sky.outputs["Color"], lit.inputs["Color"])
    tree.links.new(path.outputs["Is Camera Ray"], chooser.inputs["Fac"])
    tree.links.new(lit.outputs["Background"], chooser.inputs[1])
    tree.links.new(flat.outputs["Background"], chooser.inputs[2])
    tree.links.new(chooser.outputs["Shader"], output.inputs["Surface"])
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(50), 0, math.radians(35))
    scene.collection.objects.link(sun)
    scene.view_settings.view_transform = "Standard"


def aim(camera, target):
    camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()


def render_view(path, target, azimuth, elevation, ortho_scale, resolution):
    scene = bpy.context.scene
    data = bpy.data.cameras.new("cam")
    data.type = "ORTHO"
    data.ortho_scale = ortho_scale
    data.clip_end = 50
    camera = bpy.data.objects.new("cam", data)
    scene.collection.objects.link(camera)
    direction = Vector((math.sin(azimuth) * math.cos(elevation), math.cos(azimuth) * math.cos(elevation),
                        math.sin(elevation)))
    camera.location = target + direction * 8
    aim(camera, target)
    scene.camera = camera
    scene.render.resolution_x, scene.render.resolution_y = resolution
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(camera)


def read_pixels(path):
    image = bpy.data.images.load(path)
    pixels = np.array(image.pixels[:], dtype=np.float32).reshape(image.size[1], image.size[0], 4)
    bpy.data.images.remove(image)
    return pixels


def write_pixels(path, pixels):
    image = bpy.data.images.new("combined", pixels.shape[1], pixels.shape[0])
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = path
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)


def import_glb(path, offset=(0.0, 0.0, 0.0), turn=0.0):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = set(bpy.data.objects) - before
    for obj in new:
        if obj.parent is None:
            obj.rotation_mode = "XYZ"
            obj.location = Vector(offset)
            obj.rotation_euler.z += turn
    return new


def mesh_bounds(objects):
    corners = [obj.matrix_world @ Vector(c) for obj in objects if obj.type == "MESH" for c in obj.bound_box]
    low = Vector((min(c[i] for c in corners) for i in range(3)))
    high = Vector((max(c[i] for c in corners) for i in range(3)))
    return low, high


def preview(only):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    names = [n for n in WEAPONS if os.path.isfile(os.path.join(OUT_DIR, n + ".glb")) and (not only or n in only)]
    for name in names:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        setup_lighting(bpy.context.scene)
        new = import_glb(os.path.join(OUT_DIR, name + ".glb"))
        low, high = mesh_bounds(new)
        center = (low + high) / 2
        size = high - low
        longest = max(size)
        scale = longest * 1.12 + 0.04
        angles = ((math.radians(145), math.radians(14)), (math.radians(55), math.radians(14)))
        rows = [(center, scale)]
        if size.z > 1.0:
            rows.insert(0, (Vector((center.x, center.y, high.z - 0.34)), 0.8))
        panels = []
        for row, (target, view_scale) in enumerate(rows):
            pixels = []
            for k, (azimuth, elevation) in enumerate(angles):
                path = os.path.join(PREVIEW_DIR, "_%s_%d_%d.png" % (name, row, k))
                render_view(path, target, azimuth, elevation, view_scale, (700, 700))
                pixels.append(read_pixels(path))
                os.remove(path)
            panels.append(np.concatenate(pixels, axis=1))
        write_pixels(os.path.join(PREVIEW_DIR, name + ".png"), np.concatenate(panels, axis=0))
        log("preview", name)
    if only:
        return
    bpy.ops.wm.read_factory_settings(use_empty=True)
    setup_lighting(bpy.context.scene)
    x, left, right = 0.0, 0.0, 0.0
    placed = [(human, 0.0, 0.0) for human in ("shieldman", "spearman")]
    placed += [(name, math.radians(180), 0.9 if name != "net" else 1.1) for name in names]
    for name, turn, lift in placed:
        path = os.path.join(HUMAN_DIR if name in ("shieldman", "spearman") else OUT_DIR, name + ".glb")
        if not os.path.isfile(path):
            continue
        new = import_glb(path, (x, 0, lift), turn)
        low, high = mesh_bounds(new)
        shift = x - (low.x + high.x) / 2
        for obj in new:
            if obj.parent is None:
                obj.location.x += shift
        x += (high.x - low.x) + 0.3
        right = x - 0.3
    width = right - left + 0.5
    render_view(os.path.join(PREVIEW_DIR, "lineup.png"), Vector((left + width / 2 - 0.25, 0, 1.0)), 0.0, 0.0,
                max(width, 2.4 * 1800 / 760 * 0.8), (1800, 760))
    log("preview lineup")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if "--preview" in argv:
        preview([a for a in argv if a != "--preview"])
        return
    names = argv or WEAPONS
    reports = {}
    report_path = os.path.join(OUT_DIR, "weapons_report.json")
    if os.path.isfile(report_path):
        with open(report_path, encoding="utf-8") as handle:
            reports = {r["name"]: r for r in json.load(handle)}
    for name in names:
        reports[name] = build(name)
    if os.path.exists(report_path):
        os.remove(report_path)
    with open(report_path, "w", encoding="utf-8") as handle:
        json.dump([reports[n] for n in WEAPONS if n in reports], handle, indent=1)


main()
