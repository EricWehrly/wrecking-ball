class_name TrackMeshData
extends RefCounted
## Flat-shaded triangle soup. The same faces feed the render mesh and the concave collision shape, so what you see is
## exactly what you roll on. Godot treats clockwise triangles as front faces; add_triangle orients each one by the
## outward normal the caller expects instead of trusting vertex order.

const MIN_AREA := 1e-7

var vertices: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()


## Returns false (and adds nothing) when the triangle is degenerate.
func add_triangle(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> bool:
	var facing := (c - a).cross(b - a)
	if facing.length() * 0.5 < MIN_AREA:
		return false
	if facing.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		facing = -facing
	var normal := facing.normalized()
	vertices.append_array(PackedVector3Array([a, b, c]))
	normals.append_array(PackedVector3Array([normal, normal, normal]))
	return true


func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	add_triangle(a, b, c, outward)
	add_triangle(a, c, d, outward)


func append(other: TrackMeshData) -> void:
	vertices.append_array(other.vertices)
	normals.append_array(other.normals)


func triangle_count() -> int:
	return vertices.size() / 3


func is_empty() -> bool:
	return vertices.is_empty()


func content_hash() -> int:
	return hash([vertices, normals])


func bounds() -> AABB:
	if vertices.is_empty():
		return AABB()
	var box := AABB(vertices[0], Vector3.ZERO)
	for vertex in vertices:
		box = box.expand(vertex)
	return box


func degenerate_triangle_count() -> int:
	var count := 0
	for i in range(0, vertices.size(), 3):
		var area := (vertices[i + 1] - vertices[i]).cross(vertices[i + 2] - vertices[i]).length() * 0.5
		if area < MIN_AREA:
			count += 1
	return count


## Edges used by an odd number of triangles; zero for a watertight, consistently shared surface.
func open_edge_count() -> int:
	var uses := {}
	for i in range(0, vertices.size(), 3):
		for corner in 3:
			var from_key := _key(vertices[i + corner])
			var to_key := _key(vertices[i + (corner + 1) % 3])
			var edge := [from_key, to_key] if from_key < to_key else [to_key, from_key]
			uses[edge] = int(uses.get(edge, 0)) + 1
	var open := 0
	for edge in uses:
		if int(uses[edge]) != 2:
			open += 1
	return open


func to_array_mesh() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if vertices.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Concave trimesh with backfaces enabled so a fast ball that gets inside the slab is pushed back out, not through.
func to_collision_shape() -> ConcavePolygonShape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(vertices)
	return shape


static func _key(point: Vector3) -> Vector3i:
	return Vector3i(roundi(point.x * 1000.0), roundi(point.y * 1000.0), roundi(point.z * 1000.0))
