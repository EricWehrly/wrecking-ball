@tool
class_name ColosseumArchitecture
extends RefCounted
## Arena wall (two arcade storeys), stands, top gallery, attic and masts. Rings are swept profiles
## merged into one mesh; repeated bays and columns are MultiMeshes.

const L = preload("res://scripts/environment/colosseum_layout.gd")
const STONE_MATERIAL: Material = preload("res://resources/environment/stone_material.tres")
const WOOD_MATERIAL: Material = preload("res://resources/environment/wood_material.tres")

const INTERIOR_TINT: Color = Color(0.5, 0.48, 0.45)
const SEAT_TINT: Color = Color(1.06, 1.04, 1.0)


static func build(container: Node3D, rng: RandomNumberGenerator) -> void:
	_build_bays(container, rng)
	var rings: EnvMeshBuffer = EnvMeshBuffer.new()
	_build_rings(rings)
	_build_collapse_masonry(rings, rng)
	var ring_instance: MeshInstance3D = ColosseumMeshKit.mesh_instance(rings.to_mesh(), STONE_MATERIAL)
	ring_instance.name = "Rings"
	container.add_child(ring_instance)
	_build_gallery_columns(container)
	_build_masts(container)


static func _build_bays(container: Node3D, rng: RandomNumberGenerator) -> void:
	var lower_mesh: ArrayMesh = ColosseumMeshKit.build_bay(L.BAY_WIDTH, L.STOREY1_TOP - L.FOUNDATION_Y,
		L.STOREY1_SPRING - L.FOUNDATION_Y, 0.55)
	var upper_mesh: ArrayMesh = ColosseumMeshKit.build_bay(L.BAY_WIDTH, L.STOREY2_TOP - L.STOREY1_TOP,
		L.STOREY2_SPRING - L.STOREY1_TOP, 0.5)
	var lower: Array[Transform3D] = []
	var upper: Array[Transform3D] = []
	var lower_tints: PackedColorArray = PackedColorArray()
	var upper_tints: PackedColorArray = PackedColorArray()
	for index: int in L.BAY_COUNT:
		if L.is_gate_bay(index):
			continue
		var theta: float = L.bay_theta(index)
		var x_scale: float = L.speed(theta) * L.bay_step() / L.BAY_WIDTH
		var basis: Basis = L.wall_basis(theta, 0.0, x_scale)
		var tone: float = rng.randf_range(0.93, 1.05)
		lower.append(Transform3D(basis, L.point(theta, 0.0, L.FOUNDATION_Y)))
		lower_tints.append(Color(tone, tone, tone * 0.98))
		if L.is_collapsed_bay(index):
			continue
		upper.append(Transform3D(basis, L.point(theta, 0.0, L.STOREY1_TOP)))
		upper_tints.append(Color(tone, tone, tone))
	var lower_instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(lower_mesh, lower, STONE_MATERIAL, lower_tints)
	lower_instance.name = "ArcadeLower"
	container.add_child(lower_instance)
	var upper_instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(upper_mesh, upper, STONE_MATERIAL, upper_tints)
	upper_instance.name = "ArcadeUpper"
	container.add_child(upper_instance)


static func _build_rings(buffer: EnvMeshBuffer) -> void:
	var whole: Array[Vector2] = L.spans(0.0, false)
	var intact: Array[Vector2] = L.spans(0.0, true)
	var slab_bottom: PackedVector2Array = PackedVector2Array([Vector2(L.CORRIDOR_BACK, L.STOREY1_TOP - 0.5), Vector2(0.0, L.STOREY1_TOP - 0.5)])
	var slab_top: PackedVector2Array = PackedVector2Array([Vector2(-0.05, L.STOREY1_TOP), Vector2(L.CORRIDOR_BACK, L.STOREY1_TOP)])
	var corridor_lower: PackedVector2Array = PackedVector2Array([Vector2(L.CORRIDOR_BACK, L.FOUNDATION_Y), Vector2(L.CORRIDOR_BACK, L.STOREY1_TOP - 0.5)])
	var corridor_upper: PackedVector2Array = PackedVector2Array([Vector2(L.CORRIDOR_BACK, L.STOREY1_TOP), Vector2(L.CORRIDOR_BACK, L.STOREY2_TOP - 0.5)])
	var upper_ceiling: PackedVector2Array = PackedVector2Array([Vector2(L.CORRIDOR_BACK, L.STOREY2_TOP - 0.5), Vector2(0.0, L.STOREY2_TOP - 0.5)])
	buffer.tint = INTERIOR_TINT
	for span: Vector2 in whole:
		sweep_profile(buffer, slab_bottom, span, 1.5)
		sweep_profile(buffer, corridor_lower, span, 1.5)
	for span: Vector2 in intact:
		sweep_profile(buffer, corridor_upper, span, 1.5)
		sweep_profile(buffer, upper_ceiling, span, 1.5)
	buffer.tint = Color.WHITE
	for span: Vector2 in whole:
		sweep_profile(buffer, slab_top, span, 1.5)

	var parapet: PackedVector2Array = PackedVector2Array([
		Vector2(-0.25, L.STOREY2_TOP), Vector2(-0.25, L.PARAPET_TOP), Vector2(L.PARAPET_DEPTH - 0.25, L.PARAPET_TOP),
		Vector2(L.PARAPET_DEPTH - 0.25, L.STOREY2_TOP)])
	var stands: PackedVector2Array = PackedVector2Array([Vector2(L.PARAPET_DEPTH - 0.25, L.STOREY2_TOP)])
	var row_y: float = L.STAND_BASE_Y
	stands.append(Vector2(L.STAND_FRONT, row_y))
	for row: int in L.STAND_ROWS:
		var row_front: float = L.STAND_FRONT + float(row) * L.ROW_DEPTH
		row_y += L.ROW_RISE
		stands.append(Vector2(row_front, row_y))
		var row_back: float = row_front + L.ROW_DEPTH if row < L.STAND_ROWS - 1 else L.ATTIC_INNER
		stands.append(Vector2(row_back, row_y))
	var gallery_floor_y: float = row_y
	var attic: PackedVector2Array = PackedVector2Array([
		Vector2(L.ATTIC_INNER, gallery_floor_y), Vector2(L.ATTIC_INNER, L.ATTIC_TOP), Vector2(L.ATTIC_OUTER, L.ATTIC_TOP),
		Vector2(L.ATTIC_OUTER, L.FOUNDATION_Y)])
	var entablature: PackedVector2Array = PackedVector2Array([
		Vector2(L.ATTIC_INNER, L.GALLERY_ROOF_Y), Vector2(L.GALLERY_COLUMN_OUTWARD - 0.6, L.GALLERY_ROOF_Y),
		Vector2(L.GALLERY_COLUMN_OUTWARD - 0.6, L.GALLERY_ROOF_Y + 1.2), Vector2(L.ATTIC_INNER, L.GALLERY_ROOF_Y + 1.2)])
	var attic_cornice: PackedVector2Array = PackedVector2Array([
		Vector2(L.ATTIC_INNER, L.ATTIC_TOP - 1.0), Vector2(L.ATTIC_INNER - 0.5, L.ATTIC_TOP - 1.0),
		Vector2(L.ATTIC_INNER - 0.5, L.ATTIC_TOP - 0.4), Vector2(L.ATTIC_INNER, L.ATTIC_TOP - 0.4)])
	for span: Vector2 in L.spans(0.0, true):
		sweep_profile(buffer, parapet, span, 1.5, L.STOREY2_TOP)
	buffer.tint = SEAT_TINT
	for span: Vector2 in L.spans(6.0, true):
		sweep_profile(buffer, stands, span, 1.2, L.STOREY1_TOP)
	buffer.tint = Color.WHITE
	for span: Vector2 in L.spans(20.0, true):
		sweep_profile(buffer, attic, span, 1.5, L.FOUNDATION_Y)
		sweep_profile(buffer, entablature, span, 1.5, L.GALLERY_ROOF_Y)
		sweep_profile(buffer, attic_cornice, span, 1.5)


## Sweeps a (outward, y) polyline around the ellipse over a theta span. Each edge faces the side its
## direction rotated +90 degrees points to. With `cap_bottom`, the span ends are closed down to that height.
static func sweep_profile(buffer: EnvMeshBuffer, profile: PackedVector2Array, span: Vector2,
		segment_length: float, cap_bottom: float = NAN) -> void:
	var mean_outward: float = 0.0
	for vertex: Vector2 in profile:
		mean_outward += vertex.x
	mean_outward /= float(profile.size())
	var mean_radius: float = (L.ARENA_A + L.ARENA_B) * 0.5 + mean_outward
	var segments: int = maxi(1, ceili((span.y - span.x) * mean_radius / segment_length))
	for segment: int in segments:
		var t0: float = lerpf(span.x, span.y, float(segment) / float(segments))
		var t1: float = lerpf(span.x, span.y, float(segment + 1) / float(segments))
		for edge: int in profile.size() - 1:
			var a: Vector2 = profile[edge]
			var b: Vector2 = profile[edge + 1]
			var direction: Vector2 = b - a
			if direction.length_squared() < 0.000001:
				continue
			var normal_2d: Vector2 = Vector2(-direction.y, direction.x).normalized()
			var n0: Vector3 = -L.inward(t0, a.x) * normal_2d.x + Vector3.UP * normal_2d.y
			var n1: Vector3 = -L.inward(t1, a.x) * normal_2d.x + Vector3.UP * normal_2d.y
			var horizontal: bool = absf(normal_2d.y) > 0.7
			var u0: float = t0 * mean_radius
			var u1: float = t1 * mean_radius
			var va: float = a.x if horizontal else a.y
			var vb: float = b.x if horizontal else b.y
			var p0: Vector3 = L.point(t0, a.x, a.y)
			var p1: Vector3 = L.point(t1, a.x, a.y)
			var p2: Vector3 = L.point(t1, b.x, b.y)
			var p3: Vector3 = L.point(t0, b.x, b.y)
			buffer.add_triangle_full(p0, p1, p2, n0, n1, n1, Vector2(u0, va), Vector2(u1, va), Vector2(u1, vb))
			buffer.add_triangle_full(p0, p2, p3, n0, n1, n0, Vector2(u0, va), Vector2(u1, vb), Vector2(u0, vb))
	if is_nan(cap_bottom):
		return
	for end: int in 2:
		var theta: float = span.x if end == 0 else span.y
		var normal: Vector3 = L.tangent(theta, mean_outward) * (-1.0 if end == 0 else 1.0)
		for edge: int in profile.size() - 1:
			var a: Vector2 = profile[edge]
			var b: Vector2 = profile[edge + 1]
			if absf(b.x - a.x) < 0.001:
				continue
			buffer.add_quad(L.point(theta, a.x, a.y), L.point(theta, b.x, b.y),
				L.point(theta, b.x, cap_bottom), L.point(theta, a.x, cap_bottom), normal)


static func _build_collapse_masonry(buffer: EnvMeshBuffer, rng: RandomNumberGenerator) -> void:
	for collapse: Vector2 in L.collapses():
		var start: float = collapse.x - collapse.y
		var end: float = collapse.x + collapse.y
		_broken_wall(buffer, rng, start, end, L.CORRIDOR_BACK, L.CORRIDOR_BACK + 0.8, L.STOREY1_TOP, 0.6, 4.5)
		_broken_wall(buffer, rng, start, end, L.ATTIC_INNER, L.ATTIC_OUTER, L.FOUNDATION_Y, 0.0, 0.0, true)
	for index: int in L.BAY_COUNT:
		if not L.is_collapsed_bay(index):
			continue
		for edge: float in [-0.5, 0.5]:
			var theta: float = L.bay_theta(index) + edge * L.bay_step()
			var height: float = rng.randf_range(1.2, 6.5)
			var basis: Basis = L.wall_basis(theta)
			var centre: Vector3 = L.point(theta, 0.0, L.STOREY1_TOP + height * 0.5) - basis.z * L.BAY_DEPTH * 0.5
			buffer.add_box(Transform3D(basis.rotated(Vector3.UP, rng.randf_range(-0.05, 0.05)), centre),
				Vector3(L.PIER_WIDTH, height, L.BAY_DEPTH))


## Crumbled ring wall: segments with jagged tops. `attic` mode drops the top deepest at the collapse centre.
static func _broken_wall(buffer: EnvMeshBuffer, rng: RandomNumberGenerator, start: float, end: float,
		inner: float, outer: float, base_y: float, min_height: float, max_height: float, attic: bool = false) -> void:
	var mean_radius: float = (L.ARENA_A + L.ARENA_B) * 0.5 + inner
	var segments: int = ceili((end - start) * mean_radius / 1.3)
	for segment: int in segments:
		var t0: float = lerpf(start, end, float(segment) / float(segments))
		var t1: float = lerpf(start, end, float(segment + 1) / float(segments))
		var top: float
		if attic:
			var weight: float = L.collapse_weight((t0 + t1) * 0.5)
			top = lerpf(L.ATTIC_TOP - 1.0, 15.0, pow(weight, 0.6)) + rng.randf_range(-1.8, 1.2)
		else:
			top = base_y + rng.randf_range(min_height, max_height)
		var corners: Array[Vector3] = [
			L.point(t0, inner, base_y), L.point(t1, inner, base_y), L.point(t1, inner, top), L.point(t0, inner, top),
			L.point(t0, outer, base_y), L.point(t1, outer, base_y), L.point(t1, outer, top), L.point(t0, outer, top)]
		var mid: float = (t0 + t1) * 0.5
		var into_arena: Vector3 = L.inward(mid, inner)
		buffer.add_quad(corners[0], corners[1], corners[2], corners[3], into_arena)
		buffer.add_quad(corners[4], corners[5], corners[6], corners[7], -into_arena)
		buffer.add_quad(corners[3], corners[2], corners[6], corners[7], Vector3.UP)
		buffer.add_quad(corners[0], corners[3], corners[7], corners[4], -L.tangent(mid, inner))
		buffer.add_quad(corners[1], corners[2], corners[6], corners[5], L.tangent(mid, inner))


static func _build_gallery_columns(container: Node3D) -> void:
	var gallery_floor_y: float = L.STAND_BASE_Y + float(L.STAND_ROWS) * L.ROW_RISE
	var column_mesh: ArrayMesh = ColosseumMeshKit.build_column(0.42, L.GALLERY_ROOF_Y - gallery_floor_y, true)
	var transforms: Array[Transform3D] = []
	for span: Vector2 in L.spans(L.GALLERY_COLUMN_OUTWARD, true):
		var radius: float = (L.ARENA_A + L.ARENA_B) * 0.5 + L.GALLERY_COLUMN_OUTWARD
		var count: int = maxi(1, floori((span.y - span.x) * radius / 3.2))
		for index: int in count:
			var theta: float = lerpf(span.x, span.y, (float(index) + 0.5) / float(count))
			transforms.append(Transform3D(L.wall_basis(theta, L.GALLERY_COLUMN_OUTWARD),
				L.point(theta, L.GALLERY_COLUMN_OUTWARD, gallery_floor_y)))
	var instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(column_mesh, transforms, STONE_MATERIAL)
	instance.name = "GalleryColumns"
	container.add_child(instance)


static func _build_masts(container: Node3D) -> void:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.add_cylinder(Transform3D.IDENTITY, 0.13, 0.09, L.MAST_TOP - 24.0, 6, true)
	var transforms: Array[Transform3D] = []
	for theta: float in mast_thetas():
		transforms.append(Transform3D(L.wall_basis(theta, L.MAST_OUTWARD), L.point(theta, L.MAST_OUTWARD, 24.0)))
	var instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(buffer.to_mesh(), transforms, WOOD_MATERIAL)
	instance.name = "VelariumMasts"
	container.add_child(instance)


## One mast per bay edge, skipping the gate and the collapses.
static func mast_thetas() -> Array[float]:
	var result: Array[float] = []
	for index: int in L.BAY_COUNT:
		var theta: float = L.GATE_THETA + float(index) * L.bay_step()
		if L.is_collapsed(theta) or L.is_gate_bay(index) or L.is_gate_bay(index - 1):
			continue
		result.append(theta)
	return result
