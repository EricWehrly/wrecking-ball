@tool
class_name ColosseumGreenery
extends RefCounted
## Unplanned growth: ivy and creepers hanging from cornices and into arch openings, climbing piers,
## trailing over the water; grass tufts on ledges, seats, rubble and ruin tops. Strands are polylines
## swept into thin stems; leaves are cards in one MultiMesh.

const L = preload("res://scripts/environment/colosseum_layout.gd")
const IVY_MATERIAL: Material = preload("res://resources/environment/foliage_ivy_material.tres")
const GRASS_MATERIAL: Material = preload("res://resources/environment/foliage_grass_material.tres")
const STEM_MATERIAL: Material = preload("res://resources/environment/vine_stem_material.tres")

const IVY_GREENS: Array[Color] = [
	Color(0.20, 0.36, 0.10), Color(0.16, 0.30, 0.09), Color(0.27, 0.42, 0.12), Color(0.33, 0.45, 0.14),
	Color(0.22, 0.33, 0.08), Color(0.42, 0.46, 0.16)]
const GRASS_COLORS: Array[Color] = [
	Color(0.42, 0.50, 0.18), Color(0.55, 0.55, 0.24), Color(0.35, 0.46, 0.15), Color(0.62, 0.58, 0.30)]


class Growth:
	var stems: EnvMeshBuffer = EnvMeshBuffer.new()
	var leaves: Array[Transform3D] = []
	var leaf_colors: PackedColorArray = PackedColorArray()
	var tufts: Array[Transform3D] = []
	var tuft_colors: PackedColorArray = PackedColorArray()


static func build(container: Node3D, rng: RandomNumberGenerator) -> void:
	var growth: Growth = Growth.new()
	growth.stems.tint = Color(0.32, 0.28, 0.16)
	_dress_bays(growth, rng)
	_dress_collapses(growth, rng)
	_dress_ruins(growth, rng)
	_dress_seats(growth, rng)
	add_to(container, growth, "Wild")


static func add_to(container: Node3D, growth: Growth, prefix: String) -> void:
	if not growth.leaves.is_empty():
		var leaves: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(card_mesh(false), growth.leaves, IVY_MATERIAL, growth.leaf_colors)
		leaves.name = prefix + "Leaves"
		container.add_child(leaves)
	if not growth.tufts.is_empty():
		var tufts: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(card_mesh(true), growth.tufts, GRASS_MATERIAL,
			growth.tuft_colors, PackedColorArray(), false)
		tufts.name = prefix + "Tufts"
		container.add_child(tufts)
	if not growth.stems.is_empty():
		var stems: MeshInstance3D = ColosseumMeshKit.mesh_instance(growth.stems.to_mesh(), STEM_MATERIAL, false)
		stems.name = prefix + "Stems"
		container.add_child(stems)


## Unit card: x in [-0.5, 0.5], y in [0, 1], facing +Z. `crossed` adds a second card at 90 degrees.
static func card_mesh(crossed: bool) -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	var rotations: Array[float] = [0.0]
	if crossed:
		rotations.append(PI * 0.5)
	for angle: float in rotations:
		var basis: Basis = Basis(Vector3.UP, angle)
		var a: Vector3 = basis * Vector3(-0.5, 0.0, 0.0)
		var b: Vector3 = basis * Vector3(0.5, 0.0, 0.0)
		var c: Vector3 = basis * Vector3(0.5, 1.0, 0.0)
		var d: Vector3 = basis * Vector3(-0.5, 1.0, 0.0)
		buffer.add_quad_uv(a, b, c, d, basis * Vector3.BACK, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0))
	return buffer.to_mesh()


static func add_leaf(growth: Growth, rng: RandomNumberGenerator, position: Vector3, facing: Vector3,
		tip_hint: Vector3, size: float, palette: Array[Color]) -> void:
	var normal: Vector3 = (facing + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.5, 0.7), rng.randf_range(-0.7, 0.7))).normalized()
	var tip: Vector3 = tip_hint + Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.9, 0.9))
	tip -= normal * tip.dot(normal)
	if tip.length_squared() < 0.0001:
		tip = normal.cross(Vector3.RIGHT)
	tip = tip.normalized()
	var side: Vector3 = tip.cross(normal).normalized()
	var basis: Basis = Basis(side * size * rng.randf_range(0.75, 1.0), tip * size, normal * size)
	growth.leaves.append(Transform3D(basis, position))
	var colour: Color = palette[rng.randi() % palette.size()]
	var shade: float = rng.randf_range(0.8, 1.15)
	growth.leaf_colors.append(Color(colour.r * shade, colour.g * shade, colour.b * shade))


static func add_tuft(growth: Growth, rng: RandomNumberGenerator, position: Vector3, size: float) -> void:
	var spin: Basis = Basis(Vector3.UP, rng.randf() * TAU)
	var basis: Basis = Basis(spin.x * size * rng.randf_range(0.9, 1.6), spin.y * size, spin.z * size * rng.randf_range(0.9, 1.6))
	growth.tufts.append(Transform3D(basis, position))
	growth.tuft_colors.append(GRASS_COLORS[rng.randi() % GRASS_COLORS.size()])


## Stem tube along the points plus leaves every `spacing` metres facing `facing` (or up on the water).
static func add_strand(growth: Growth, rng: RandomNumberGenerator, points: PackedVector3Array, facing: Vector3,
		spacing: float, leaf_size: Vector2, palette: Array[Color] = IVY_GREENS) -> void:
	if points.size() < 2:
		return
	var radius: float = 0.028
	for index: int in points.size() - 1:
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		var along: Vector3 = (b - a).normalized()
		var side: Vector3 = along.cross(facing).normalized()
		if side.length_squared() < 0.001:
			side = along.cross(Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(along).normalized()
		for corner: int in 3:
			var angle0: float = TAU * float(corner) / 3.0
			var angle1: float = TAU * float(corner + 1) / 3.0
			var o0: Vector3 = (side * cos(angle0) + up * sin(angle0)) * radius
			var o1: Vector3 = (side * cos(angle1) + up * sin(angle1)) * radius
			growth.stems.add_quad(a + o0, a + o1, b + o1, b + o0, (o0 + o1).normalized())
	var walked: float = 0.0
	var next_leaf: float = rng.randf_range(0.0, spacing)
	for index: int in points.size() - 1:
		var a: Vector3 = points[index]
		var b: Vector3 = points[index + 1]
		var segment: float = a.distance_to(b)
		while next_leaf <= walked + segment:
			var t: float = (next_leaf - walked) / maxf(segment, 0.0001)
			var spot: Vector3 = a.lerp(b, t)
			var on_water: bool = spot.y < L.WATER_Y + 0.08
			var leaf_facing: Vector3 = Vector3.UP if on_water else facing
			for leaf: int in rng.randi_range(1, 2):
				var size: float = rng.randf_range(leaf_size.x, leaf_size.y)
				var jitter: Vector3 = Vector3(rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.08, 0.08))
				if on_water:
					jitter.y = 0.0
					spot.y = L.WATER_Y + 0.03
				add_leaf(growth, rng, spot + jitter, leaf_facing, (b - a).normalized() + Vector3.DOWN * 0.5, size, palette)
			next_leaf += spacing * rng.randf_range(0.6, 1.4)
		walked += segment


## Hangs from `anchor` down in front of a wall (`facing` points away from it), trailing over the water.
static func hanging_points(rng: RandomNumberGenerator, anchor: Vector3, facing: Vector3, length: float,
		swing_axis: Vector3) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array([anchor])
	var position: Vector3 = anchor
	var travelled: float = 0.0
	var wander: float = rng.randf_range(-1.0, 1.0)
	var trail_left: float = rng.randf_range(1.0, 3.5)
	while travelled < length:
		var step: float = 0.32
		wander = clampf(wander + rng.randf_range(-0.35, 0.35), -1.0, 1.0)
		if position.y > L.WATER_Y + 0.05:
			position += Vector3.DOWN * step + swing_axis * wander * 0.12 + facing * rng.randf_range(-0.02, 0.05)
			position.y = maxf(position.y, L.WATER_Y + 0.02)
		else:
			if trail_left <= 0.0:
				break
			position += (facing + swing_axis * wander * 0.8).normalized() * step
			position.y = L.WATER_Y + 0.02
			trail_left -= step
		points.append(position)
		travelled += step
	return points


static func climbing_points(rng: RandomNumberGenerator, base: Vector3, direction: Vector3, height: float,
		swing_axis: Vector3) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array([base])
	var position: Vector3 = base
	var wander: float = 0.0
	var climbed: float = 0.0
	while climbed < height:
		wander = clampf(wander + rng.randf_range(-0.4, 0.4), -1.0, 1.0)
		position += direction * 0.3 + swing_axis * wander * 0.12
		points.append(position)
		climbed += 0.3
	return points


static func _dress_bays(growth: Growth, rng: RandomNumberGenerator) -> void:
	var lower_height: float = L.STOREY1_TOP - L.FOUNDATION_Y
	for index: int in L.BAY_COUNT:
		if L.is_gate_bay(index):
			continue
		var theta: float = L.bay_theta(index)
		var x_scale: float = L.speed(theta) * L.bay_step() / L.BAY_WIDTH
		var lower: Transform3D = Transform3D(L.wall_basis(theta, 0.0, x_scale), L.point(theta, 0.0, L.FOUNDATION_Y))
		var upper: Transform3D = Transform3D(L.wall_basis(theta, 0.0, x_scale), L.point(theta, 0.0, L.STOREY1_TOP))
		var facing: Vector3 = L.inward(theta)
		var along_wall: Vector3 = L.tangent(theta)
		var half: float = L.BAY_WIDTH * 0.5
		var lushness: float = 0.5 + 0.5 * sin(theta * 3.0 + 1.3) * cos(theta * 1.7)

		if rng.randf() < 0.35 + 0.4 * lushness:
			for strand: int in rng.randi_range(1, 3):
				var anchor: Vector3 = lower * Vector3(rng.randf_range(-half, half), lower_height - 0.05, 0.62)
				add_strand(growth, rng, hanging_points(rng, anchor, facing, rng.randf_range(2.5, 10.0), along_wall),
					facing, 0.16, Vector2(0.2, 0.34))
		if rng.randf() < 0.3 + 0.3 * lushness:
			var apex: Vector3 = lower * Vector3(rng.randf_range(-0.6, 0.6), L.STOREY1_SPRING - L.FOUNDATION_Y + L.ARCH_RADIUS - 0.1, -0.4)
			add_strand(growth, rng, hanging_points(rng, apex, facing, rng.randf_range(2.0, 6.0), along_wall),
				facing, 0.15, Vector2(0.18, 0.3))
		if rng.randf() < 0.25 + 0.35 * lushness:
			var base: Vector3 = lower * Vector3(half + rng.randf_range(-0.3, 0.3), L.WATER_Y - L.FOUNDATION_Y, 0.6)
			var climb: PackedVector3Array = climbing_points(rng, base, Vector3.UP, rng.randf_range(2.5, 8.0), along_wall)
			add_strand(growth, rng, climb, facing, 0.13, Vector2(0.2, 0.32))
			for branch: int in rng.randi_range(1, 3):
				var start: Vector3 = climb[rng.randi_range(2, climb.size() - 1)]
				var sideways: Vector3 = (Vector3.UP + along_wall * rng.randf_range(-1.6, 1.6)).normalized()
				add_strand(growth, rng, climbing_points(rng, start, sideways, rng.randf_range(0.8, 2.5), along_wall),
					facing, 0.14, Vector2(0.18, 0.28))

		if L.is_collapsed_bay(index):
			continue
		if rng.randf() < 0.15 + 0.35 * lushness:
			for strand: int in rng.randi_range(1, 2):
				var top: Vector3 = upper * Vector3(rng.randf_range(-half, half), L.PARAPET_TOP - L.STOREY1_TOP, 0.75)
				add_strand(growth, rng, hanging_points(rng, top, facing, rng.randf_range(2.0, 9.0), along_wall),
					facing, 0.16, Vector2(0.2, 0.32))
		if rng.randf() < 0.25:
			var apex: Vector3 = upper * Vector3(rng.randf_range(-0.5, 0.5), L.STOREY2_SPRING - L.STOREY1_TOP + L.ARCH_RADIUS - 0.1, -0.5)
			add_strand(growth, rng, hanging_points(rng, apex, facing, rng.randf_range(1.5, 4.5), along_wall),
				facing, 0.15, Vector2(0.18, 0.28))
		for tuft: int in rng.randi_range(0, 4):
			add_tuft(growth, rng, upper * Vector3(rng.randf_range(-half, half), 0.0, rng.randf_range(0.1, 0.5)), rng.randf_range(0.25, 0.5))


static func _dress_collapses(growth: Growth, rng: RandomNumberGenerator) -> void:
	for collapse: Vector2 in L.collapses():
		for strand: int in 14:
			var theta: float = collapse.x + rng.randf_range(-1.0, 1.0) * collapse.y
			var anchor: Vector3 = L.point(theta, rng.randf_range(-0.6, 3.0), L.STOREY1_TOP + rng.randf_range(0.5, 4.0))
			add_strand(growth, rng, hanging_points(rng, anchor, L.inward(theta), rng.randf_range(3.0, 10.0), L.tangent(theta)),
				L.inward(theta), 0.13, Vector2(0.2, 0.34))
		for tuft: int in 60:
			var theta: float = collapse.x + rng.randf_range(-1.0, 1.0) * collapse.y
			var along: float = rng.randf()
			var spot: Vector3 = L.point(theta, lerpf(18.0, 0.5, along), lerpf(16.0, L.STOREY1_TOP + 0.6, pow(along, 0.8)))
			add_tuft(growth, rng, spot, rng.randf_range(0.3, 0.7))
		for patch: int in 30:
			var theta: float = collapse.x + rng.randf_range(-1.0, 1.0) * collapse.y
			var along: float = rng.randf()
			var spot: Vector3 = L.point(theta, lerpf(17.0, 1.0, along), lerpf(16.5, L.STOREY1_TOP + 0.9, pow(along, 0.8)))
			for leaf: int in 6:
				add_leaf(growth, rng, spot + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 0.3), rng.randf_range(-0.6, 0.6)),
					Vector3.UP, L.inward(theta), rng.randf_range(0.22, 0.36), IVY_GREENS)


static func _dress_ruins(growth: Growth, rng: RandomNumberGenerator) -> void:
	for top: Vector4 in ColosseumRuins.tops:
		var spot: Vector3 = Vector3(top.x, top.y, top.z)
		for tuft: int in rng.randi_range(1, 3):
			add_tuft(growth, rng, spot + Vector3(rng.randf_range(-top.w, top.w) * 0.6, -0.02, rng.randf_range(-top.w, top.w) * 0.6), rng.randf_range(0.25, 0.5))
		if rng.randf() < 0.55:
			var outward_dir: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
			var anchor: Vector3 = spot + outward_dir * top.w * 0.9
			add_strand(growth, rng, hanging_points(rng, anchor, outward_dir, rng.randf_range(1.5, 6.0), outward_dir.cross(Vector3.UP)),
				outward_dir, 0.14, Vector2(0.18, 0.3))


static func _dress_seats(growth: Growth, rng: RandomNumberGenerator) -> void:
	for span: Vector2 in L.spans(6.0, true):
		for tuft: int in 260:
			var theta: float = rng.randf_range(span.x, span.y)
			var row: int = rng.randi_range(0, L.STAND_ROWS - 1)
			var outward: float = L.STAND_FRONT + (float(row) + rng.randf_range(0.05, 0.25)) * L.ROW_DEPTH
			var y: float = L.STAND_BASE_Y + float(row + 1) * L.ROW_RISE
			add_tuft(growth, rng, L.point(theta, outward, y), rng.randf_range(0.18, 0.35))
