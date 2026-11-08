@tool
class_name EnvMeshBuffer
extends RefCounted
## Packed-array mesh builder for the procedural environment. Winding is fixed from the given normal,
## so callers pass points in any order. UVs default to metres in the face plane (what env_stone expects).

var vertices: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var uvs: PackedVector2Array = PackedVector2Array()
var colors: PackedColorArray = PackedColorArray()
var tint: Color = Color.WHITE
## When set, every pushed vertex gets `forced_uv` (used to tag mesh parts for a shader).
var force_uv: bool = false
var forced_uv: Vector2 = Vector2.ZERO


static func planar_uv(point: Vector3, normal: Vector3) -> Vector2:
	if absf(normal.y) > 0.7:
		return Vector2(point.x, point.z)
	var along: Vector3 = Vector3(-normal.z, 0.0, normal.x).normalized()
	return Vector2(point.dot(along), point.y)


func add_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	add_triangle_full(a, b, c, normal, normal, normal, planar_uv(a, normal), planar_uv(b, normal), planar_uv(c, normal))


func add_triangle_full(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		uv_a: Vector2, uv_b: Vector2, uv_c: Vector2) -> void:
	var facing: Vector3 = na + nb + nc
	if (b - a).cross(c - a).dot(facing) > 0.0:
		_push(a, na, uv_a)
		_push(c, nc, uv_c)
		_push(b, nb, uv_b)
	else:
		_push(a, na, uv_a)
		_push(b, nb, uv_b)
		_push(c, nc, uv_c)


func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
	add_triangle(a, b, c, normal)
	add_triangle(a, c, d, normal)


func add_quad_uv(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
		uv_a: Vector2, uv_b: Vector2, uv_c: Vector2, uv_d: Vector2) -> void:
	add_triangle_full(a, b, c, normal, normal, normal, uv_a, uv_b, uv_c)
	add_triangle_full(a, c, d, normal, normal, normal, uv_a, uv_c, uv_d)


func add_box(xform: Transform3D, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = []
	for index: int in 8:
		var local: Vector3 = Vector3(
			h.x if index & 1 else -h.x,
			h.y if index & 2 else -h.y,
			h.z if index & 4 else -h.z)
		corners.append(xform * local)
	var faces: Array[PackedInt32Array] = [
		PackedInt32Array([1, 3, 7, 5]), PackedInt32Array([0, 4, 6, 2]),
		PackedInt32Array([2, 6, 7, 3]), PackedInt32Array([0, 1, 5, 4]),
		PackedInt32Array([4, 5, 7, 6]), PackedInt32Array([0, 2, 3, 1]),
	]
	var face_normals: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]
	for face_index: int in 6:
		var face: PackedInt32Array = faces[face_index]
		var normal: Vector3 = (xform.basis * face_normals[face_index]).normalized()
		add_quad(corners[face[0]], corners[face[1]], corners[face[2]], corners[face[3]], normal)


## Smooth-shaded frustum along local +Y. `arc` < TAU makes an engaged half-column centred on local +Z.
func add_cylinder(xform: Transform3D, radius_bottom: float, radius_top: float, height: float, sides: int,
		cap_top: bool = true, arc: float = TAU) -> void:
	var start_angle: float = PI * 0.5 - arc * 0.5
	var steps: int = sides
	var slope: float = (radius_bottom - radius_top) / maxf(height, 0.001)
	var circumference: float = maxf(radius_bottom, radius_top) * arc
	for step: int in steps:
		var a0: float = start_angle + arc * float(step) / float(steps)
		var a1: float = start_angle + arc * float(step + 1) / float(steps)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		var p00: Vector3 = xform * (d0 * radius_bottom)
		var p10: Vector3 = xform * (d1 * radius_bottom)
		var p01: Vector3 = xform * (d0 * radius_top + Vector3.UP * height)
		var p11: Vector3 = xform * (d1 * radius_top + Vector3.UP * height)
		var n0: Vector3 = (xform.basis * (d0 + Vector3.UP * slope)).normalized()
		var n1: Vector3 = (xform.basis * (d1 + Vector3.UP * slope)).normalized()
		var u0: float = circumference * float(step) / float(steps)
		var u1: float = circumference * float(step + 1) / float(steps)
		add_triangle_full(p00, p10, p11, n0, n1, n1, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, height))
		add_triangle_full(p00, p11, p01, n0, n1, n0, Vector2(u0, 0.0), Vector2(u1, height), Vector2(u0, height))
		if cap_top:
			var centre: Vector3 = xform * (Vector3.UP * height)
			add_triangle(centre, p01, p11, (xform.basis * Vector3.UP).normalized())


func _push(point: Vector3, normal: Vector3, uv: Vector2) -> void:
	vertices.append(point)
	normals.append(normal)
	uvs.append(forced_uv if force_uv else uv)
	colors.append(tint)


func is_empty() -> bool:
	return vertices.is_empty()


func to_mesh(material: Material = null) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if vertices.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if material != null:
		mesh.surface_set_material(0, material)
	return mesh
