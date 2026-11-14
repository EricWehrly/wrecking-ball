@tool
class_name ColosseumRuins
extends RefCounted
## Broken and toppled columns, fallen blocks and rubble in the flooded arena, plus the water and its floor.
## Everything above water stays outside CLEAR_RADIUS and out of the gate approach.

const L = preload("res://scripts/environment/colosseum_layout.gd")
const STONE_MATERIAL: Material = preload("res://resources/environment/stone_material.tres")
## Water plane size (m) and subdivisions (half-metre squares, fine enough for a wave front).
const WATER_SIZE: float = 120.0
const WATER_SUBDIVISIONS: int = 240
const WATER_MATERIAL: Material = preload("res://resources/environment/water_material.tres")
const FLOOR_MATERIAL: Material = preload("res://resources/environment/arena_floor_material.tres")

const DRUM_RADIUS: float = 0.75
const DRUM_HEIGHT: float = 1.45

## Ruin pieces above water, as Vector4(x, y, z, size) for the greenery pass to dress.
static var tops: Array[Vector4] = []


static func build(container: Node3D, rng: RandomNumberGenerator) -> void:
	tops.clear()
	_build_water(container)
	var drums: Array[Transform3D] = []
	var blocks: Array[Transform3D] = []
	var capitals: Array[Transform3D] = []
	_standing_columns(rng, drums, capitals)
	_toppled_columns(rng, drums, capitals)
	_fallen_blocks(rng, blocks)
	_collapse_rubble(rng, blocks)
	_submerged_blocks(rng, blocks)
	var tints: PackedColorArray = PackedColorArray()
	for index: int in blocks.size():
		var tone: float = rng.randf_range(0.85, 1.05)
		tints.append(Color(tone, tone * 0.98, tone * 0.95))
	container.add_child(_named(ColosseumMeshKit.multimesh_instance(ColosseumMeshKit.build_drum(DRUM_RADIUS), drums, STONE_MATERIAL), "ColumnDrums"))
	container.add_child(_named(ColosseumMeshKit.multimesh_instance(ColosseumMeshKit.build_unit_box(), blocks, STONE_MATERIAL, tints), "Blocks"))
	container.add_child(_named(ColosseumMeshKit.multimesh_instance(ColosseumMeshKit.build_capital(), capitals, STONE_MATERIAL), "Capitals"))


static func scale_local(basis: Basis, scale: Vector3) -> Basis:
	return Basis(basis.x * scale.x, basis.y * scale.y, basis.z * scale.z)


static func _named(node: Node3D, node_name: String) -> Node3D:
	node.name = node_name
	return node


## The water: one finely divided plane over the arena (it carries the waves; the walls hide its
## edge), and the `WaterWaves` that drive it and the rafts.
static func _build_water(container: Node3D) -> void:
	var water_mesh: PlaneMesh = PlaneMesh.new()
	water_mesh.size = Vector2(WATER_SIZE, WATER_SIZE)
	water_mesh.subdivide_width = WATER_SUBDIVISIONS
	water_mesh.subdivide_depth = WATER_SUBDIVISIONS
	var water: MeshInstance3D = ColosseumMeshKit.mesh_instance(water_mesh, WATER_MATERIAL, false)
	water.name = "Water"
	water.position.y = L.WATER_Y
	water.extra_cull_margin = 2.0
	container.add_child(water)
	var waves := WaterWaves.new()
	waves.name = "WaterWaves"
	waves.water_material = WATER_MATERIAL as ShaderMaterial
	container.add_child(waves)
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(700.0, 700.0)
	var arena_floor: MeshInstance3D = ColosseumMeshKit.mesh_instance(floor_mesh, FLOOR_MATERIAL, false)
	arena_floor.name = "SubmergedFloor"
	arena_floor.position.y = L.FLOOR_Y
	container.add_child(arena_floor)


## Random spot in the ring between the clear radius and the wall, away from the gate approach.
static func _ring_spot(rng: RandomNumberGenerator, margin: float, max_fraction: float = 0.93) -> Vector3:
	for attempt: int in 64:
		var theta: float = rng.randf() * TAU
		var fraction: float = rng.randf_range(0.6, max_fraction)
		var spot: Vector3 = Vector3(L.ARENA_A * fraction * cos(theta), 0.0, L.ARENA_B * fraction * sin(theta))
		if L.horizontal_distance(spot) - margin < L.CLEAR_RADIUS + 0.5:
			continue
		if L.in_gate_approach(spot) or (spot.z < 0.0 and absf(spot.x) < L.gate_half_width() + 2.0):
			continue
		return spot
	return Vector3(L.ARENA_A * 0.9, 0.0, 0.0)


static func _standing_columns(rng: RandomNumberGenerator, drums: Array[Transform3D], capitals: Array[Transform3D]) -> void:
	for column: int in 10:
		var spot: Vector3 = _ring_spot(rng, DRUM_RADIUS + 0.4)
		var tilt_axis: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized()
		var tilt: float = rng.randf_range(0.0, 0.12) if column > 1 else 0.0
		var top_y: float = L.WATER_Y + (rng.randf_range(5.0, 8.5) if column < 3 else rng.randf_range(0.4, 4.5))
		var lean: Basis = Basis(tilt_axis, tilt)
		var y: float = L.FLOOR_Y
		while y < top_y:
			var height: float = minf(DRUM_HEIGHT, top_y - y + 0.05)
			var drum_basis: Basis = scale_local(lean * Basis(Vector3.UP, rng.randf() * TAU), Vector3(1.0, height, 1.0))
			var base: Vector3 = spot + lean * Vector3(0.0, y - L.FLOOR_Y, 0.0) + Vector3(0.0, L.FLOOR_Y, 0.0)
			drums.append(Transform3D(drum_basis, base))
			y += DRUM_HEIGHT
		var top: Vector3 = spot + lean * Vector3(0.0, top_y - L.FLOOR_Y, 0.0) + Vector3(0.0, L.FLOOR_Y, 0.0)
		if column < 2:
			capitals.append(Transform3D(lean * Basis(Vector3.UP, rng.randf() * TAU), top))
		tops.append(Vector4(top.x, top.y, top.z, DRUM_RADIUS))


static func _toppled_columns(rng: RandomNumberGenerator, drums: Array[Transform3D], capitals: Array[Transform3D]) -> void:
	for column: int in 5:
		var spot: Vector3 = _ring_spot(rng, 5.0, 0.86)
		var radial: Vector3 = Vector3(spot.x, 0.0, spot.z).normalized()
		var along: Vector3 = radial.rotated(Vector3.UP, PI * 0.5 + rng.randf_range(-0.5, 0.5))
		var count: int = rng.randi_range(3, 5)
		var axis_y: float = L.WATER_Y - rng.randf_range(0.05, 0.4)
		for drum: int in count:
			var offset: float = (float(drum) - float(count) * 0.5) * (DRUM_HEIGHT + rng.randf_range(0.05, 0.5))
			var wobble: Vector3 = along.rotated(Vector3.UP, rng.randf_range(-0.25, 0.25))
			var lying: Basis = Basis(Vector3.UP, wobble, Vector3.UP.cross(wobble)).rotated(wobble, rng.randf() * TAU)
			lying = scale_local(lying, Vector3(1.0, DRUM_HEIGHT * 0.95, 1.0))
			var centre: Vector3 = spot + along * offset + Vector3(0.0, axis_y - rng.randf_range(0.0, 0.3), 0.0)
			var base: Vector3 = centre - wobble * DRUM_HEIGHT * 0.5
			if L.horizontal_distance(centre) - DRUM_HEIGHT < L.CLEAR_RADIUS:
				continue
			drums.append(Transform3D(lying, base))
			if drum % 2 == 0:
				tops.append(Vector4(centre.x, axis_y + DRUM_RADIUS, centre.z, DRUM_RADIUS))
		if column % 2 == 0:
			var capital_spot: Vector3 = spot + along * (float(count) * 0.5 + 1.2) * DRUM_HEIGHT
			if L.horizontal_distance(capital_spot) - 1.5 > L.CLEAR_RADIUS:
				var tumbled: Basis = Basis(Vector3(rng.randf(), 0.0, rng.randf()).normalized(), rng.randf_range(0.4, 1.4))
				capitals.append(Transform3D(tumbled, Vector3(capital_spot.x, L.WATER_Y - 0.6, capital_spot.z)))


static func _fallen_blocks(rng: RandomNumberGenerator, blocks: Array[Transform3D]) -> void:
	for block: int in 34:
		var near_collapse: bool = block < 16
		var spot: Vector3
		if near_collapse:
			var collapse: Vector2 = L.collapses()[block % L.collapses().size()]
			var theta: float = collapse.x + rng.randf_range(-collapse.y, collapse.y) * 1.2
			spot = L.point(theta, -rng.randf_range(0.8, 6.0), 0.0)
			if L.horizontal_distance(spot) - 1.5 < L.CLEAR_RADIUS:
				continue
		else:
			spot = _ring_spot(rng, 1.6, 0.95)
		var size: Vector3 = Vector3(rng.randf_range(1.0, 2.6), rng.randf_range(0.6, 1.1), rng.randf_range(0.7, 1.3))
		var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.05, 0.5))
		var top_above_water: float = rng.randf_range(-0.25, 1.1)
		var centre_y: float = L.WATER_Y + top_above_water - size.y * 0.45
		blocks.append(Transform3D(scale_local(basis, size), Vector3(spot.x, centre_y, spot.z)))
		if top_above_water > 0.15:
			tops.append(Vector4(spot.x, L.WATER_Y + top_above_water, spot.z, size.x * 0.4))


## Heaps inside each collapse: blocks sliding from the broken attic down over storey 1 into the water.
static func _collapse_rubble(rng: RandomNumberGenerator, blocks: Array[Transform3D]) -> void:
	for collapse: Vector2 in L.collapses():
		for block: int in 70:
			var along: float = rng.randf()
			var theta: float = collapse.x + rng.randf_range(-0.9, 0.9) * collapse.y * (1.0 - 0.35 * along)
			var outward: float = lerpf(18.0, 0.5, along) + rng.randf_range(-1.5, 1.5)
			var surface_y: float = lerpf(15.5, L.STOREY1_TOP + 0.3, pow(along, 0.8)) + rng.randf_range(-0.6, 0.6)
			var size: Vector3 = Vector3(rng.randf_range(0.7, 2.2), rng.randf_range(0.5, 1.0), rng.randf_range(0.6, 1.4))
			var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
			var spot: Vector3 = L.point(theta, outward, surface_y)
			blocks.append(Transform3D(scale_local(basis, size), spot))
			if block % 6 == 0:
				tops.append(Vector4(spot.x, spot.y + size.y * 0.5, spot.z, size.x * 0.4))


static func _submerged_blocks(rng: RandomNumberGenerator, blocks: Array[Transform3D]) -> void:
	for block: int in 26:
		var theta: float = rng.randf() * TAU
		var radius: float = rng.randf_range(13.0, 29.0)
		var size: Vector3 = Vector3(rng.randf_range(1.0, 3.0), rng.randf_range(0.6, 1.4), rng.randf_range(0.8, 2.0))
		var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
		var top_below: float = rng.randf_range(0.45, 1.6)
		var centre: Vector3 = Vector3(radius * cos(theta), L.WATER_Y - top_below - size.y * 0.6, radius * sin(theta))
		blocks.append(Transform3D(scale_local(basis, size), centre))
