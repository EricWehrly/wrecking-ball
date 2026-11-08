@tool
class_name ColosseumCrowd
extends RefCounted
## The audience and its deliberately adorned stands: spectators, velarium awnings, flower garlands
## strung between piers, potted laurel and bougainvillea on the parapet, festoons on the gate.

const L = preload("res://scripts/environment/colosseum_layout.gd")
const G = preload("res://scripts/environment/colosseum_greenery.gd")
const SPECTATOR_MATERIAL: Material = preload("res://resources/environment/spectator_material.tres")
const VELARIUM_MATERIAL: Material = preload("res://resources/environment/velarium_material.tres")
const BLOSSOM_MATERIAL: Material = preload("res://resources/environment/foliage_blossom_material.tres")
const TERRACOTTA_MATERIAL: Material = preload("res://resources/environment/terracotta_material.tres")

const TUNICS: Array[Color] = [
	Color(0.93, 0.90, 0.82), Color(0.90, 0.86, 0.74), Color(0.80, 0.30, 0.18), Color(0.86, 0.62, 0.22),
	Color(0.62, 0.20, 0.22), Color(0.36, 0.45, 0.62), Color(0.55, 0.58, 0.40), Color(0.95, 0.94, 0.90),
	Color(0.70, 0.46, 0.30), Color(0.42, 0.25, 0.45)]
const AWNING_DYES: Array[Color] = [Color(0.93, 0.87, 0.72), Color(0.74, 0.24, 0.14), Color(0.93, 0.87, 0.72), Color(0.90, 0.64, 0.22)]
const LAUREL_GREENS: Array[Color] = [Color(0.12, 0.24, 0.08), Color(0.16, 0.29, 0.10), Color(0.10, 0.20, 0.07), Color(0.20, 0.32, 0.12)]
const GARLAND_SCHEMES: Array[PackedColorArray] = [
	[Color(0.80, 0.08, 0.12), Color(0.95, 0.93, 0.88)],
	[Color(0.98, 0.70, 0.10), Color(0.95, 0.45, 0.08)],
	[Color(0.95, 0.55, 0.70), Color(0.98, 0.96, 0.92)],
	[Color(0.55, 0.25, 0.70), Color(0.98, 0.85, 0.30)],
]
const BOUGAINVILLEA: Array[Color] = [Color(0.86, 0.12, 0.52), Color(0.78, 0.08, 0.45), Color(0.92, 0.25, 0.60)]

const SEAT_SPACING: float = 0.62


class Blossoms:
	var transforms: Array[Transform3D] = []
	var colors: PackedColorArray = PackedColorArray()

	func add(rng: RandomNumberGenerator, position: Vector3, facing: Vector3, size: float, colour: Color) -> void:
		var normal: Vector3 = (facing + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.4, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
		var side: Vector3 = normal.cross(Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT).normalized()
		var up: Vector3 = side.cross(normal).normalized()
		var basis: Basis = Basis(side * size, up * size, normal * size).rotated(normal, rng.randf() * TAU)
		transforms.append(Transform3D(basis, position - basis.y * 0.5))
		var shade: float = rng.randf_range(0.85, 1.1)
		colors.append(Color(colour.r * shade, colour.g * shade, colour.b * shade))


static func build(container: Node3D, rng: RandomNumberGenerator) -> void:
	_build_spectators(container, rng)
	_build_velarium(container, rng)
	var foliage: G.Growth = G.Growth.new()
	foliage.stems.tint = Color(0.35, 0.3, 0.18)
	var blossoms: Blossoms = Blossoms.new()
	var pots: Array[Transform3D] = []
	var pot_colors: PackedColorArray = PackedColorArray()
	_build_garlands(rng, foliage, blossoms)
	_build_planters(rng, foliage, blossoms, pots, pot_colors)
	_build_gate_festoons(rng, foliage, blossoms, pots, pot_colors)
	G.add_to(container, foliage, "Adorned")
	var blossom_instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(G.card_mesh(false), blossoms.transforms,
		BLOSSOM_MATERIAL, blossoms.colors)
	blossom_instance.name = "Blossoms"
	container.add_child(blossom_instance)
	var pot_instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(_pot_mesh(), pots, TERRACOTTA_MATERIAL, pot_colors)
	pot_instance.name = "Planters"
	container.add_child(pot_instance)


## Seated figure facing local +Z, origin at the seat. UV.x tags parts for env_spectator.
static func _spectator_mesh(cheering: bool) -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.force_uv = true
	buffer.forced_uv = Vector2(0.0, 0.0)
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.33, 0.0)), Vector3(0.42, 0.62, 0.26))
	buffer.add_box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.09, 0.2)), Vector3(0.38, 0.18, 0.42))
	buffer.forced_uv = Vector2(1.0, 0.0)
	buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.64, 0.0)), 0.07, 0.07, 0.08, 5, false)
	buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 0.0)), 0.11, 0.1, 0.2, 6, false)
	for side: float in [-1.0, 1.0]:
		if cheering:
			var raised: Basis = Basis(Vector3.BACK, side * -0.35)
			buffer.add_box(Transform3D(raised, Vector3(side * 0.33, 0.85, 0.02)), Vector3(0.09, 0.5, 0.09))
		else:
			buffer.add_box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(side * 0.25, 0.36, 0.1)), Vector3(0.09, 0.46, 0.09))
	buffer.forced_uv = Vector2(0.5, 0.0)
	buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.86, 0.0)), 0.115, 0.06, 0.1, 6, true)
	return buffer.to_mesh()


static func _build_spectators(container: Node3D, rng: RandomNumberGenerator) -> void:
	var seated: Array[Transform3D] = []
	var seated_colors: PackedColorArray = PackedColorArray()
	var seated_custom: PackedColorArray = PackedColorArray()
	var cheering: Array[Transform3D] = []
	var cheering_colors: PackedColorArray = PackedColorArray()
	var cheering_custom: PackedColorArray = PackedColorArray()
	for row: int in L.STAND_ROWS:
		var outward: float = L.STAND_FRONT + (float(row) + 0.55) * L.ROW_DEPTH
		var seat_y: float = L.STAND_BASE_Y + float(row + 1) * L.ROW_RISE
		for span: Vector2 in L.spans(outward, true):
			var theta: float = span.x + 0.02
			while theta < span.y - 0.02:
				var crowding: float = 0.5 + 0.3 * sin(theta * 9.0 + float(row) * 0.4) + 0.2 * sin(theta * 23.0 - float(row))
				if row < 2:
					crowding += 0.25
				if rng.randf() < clampf(crowding, 0.05, 0.92):
					var facing_jitter: float = rng.randf_range(-0.35, 0.35)
					var basis: Basis = L.wall_basis(theta, outward).rotated(Vector3.UP, facing_jitter)
					var scale: float = rng.randf_range(0.92, 1.12)
					var position: Vector3 = L.point(theta, outward + rng.randf_range(-0.12, 0.12), seat_y)
					var transform: Transform3D = Transform3D(basis.scaled(Vector3(scale, scale, scale)), position)
					var tunic: Color = TUNICS[rng.randi() % TUNICS.size()]
					var excited: bool = rng.randf() < 0.16
					var custom: Color = Color(rng.randf(), rng.randf(), rng.randf_range(0.6, 1.0) if excited else rng.randf_range(0.0, 0.3), rng.randf())
					if excited:
						cheering.append(transform)
						cheering_colors.append(tunic)
						cheering_custom.append(custom)
					else:
						seated.append(transform)
						seated_colors.append(tunic)
						seated_custom.append(custom)
				theta += SEAT_SPACING / L.speed(theta, outward) * rng.randf_range(0.9, 1.15)
	var seated_instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(_spectator_mesh(false), seated,
		SPECTATOR_MATERIAL, seated_colors, seated_custom, false)
	seated_instance.name = "SpectatorsSeated"
	container.add_child(seated_instance)
	var cheering_instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(_spectator_mesh(true), cheering,
		SPECTATOR_MATERIAL, cheering_colors, cheering_custom, false)
	cheering_instance.name = "SpectatorsCheering"
	container.add_child(cheering_instance)


static func _strip_mesh() -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	var across: int = 3
	var along: int = 22
	for i: int in across:
		for j: int in along:
			var x0: float = float(i) / float(across) - 0.5
			var x1: float = float(i + 1) / float(across) - 0.5
			var z0: float = float(j) / float(along)
			var z1: float = float(j + 1) / float(along)
			buffer.add_quad_uv(Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1), Vector3.UP,
				Vector2(x0 + 0.5, z0), Vector2(x1 + 0.5, z0), Vector2(x1 + 0.5, z1), Vector2(x0 + 0.5, z1))
	return buffer.to_mesh()


static func _build_velarium(container: Node3D, rng: RandomNumberGenerator) -> void:
	var masts: Array[float] = ColosseumArchitecture.mast_thetas()
	var strips: Array[Transform3D] = []
	var dyes: PackedColorArray = PackedColorArray()
	var custom: PackedColorArray = PackedColorArray()
	for index: int in masts.size() - 1:
		var t0: float = masts[index]
		var t1: float = masts[index + 1]
		if absf(t1 - t0) > L.bay_step() * 1.5:
			continue
		var theta: float = (t0 + t1) * 0.5
		var outer: Vector3 = L.point(theta, L.MAST_OUTWARD - 0.4, L.MAST_TOP - 1.2)
		var inner: Vector3 = L.point(theta, 3.0, 31.5 + rng.randf_range(-0.6, 0.6))
		var length_vector: Vector3 = inner - outer
		var width: float = L.speed(theta, 9.0) * (t1 - t0) * 0.82
		var x_axis: Vector3 = L.tangent(theta, 9.0)
		var y_axis: Vector3 = length_vector.normalized().cross(x_axis).normalized()
		strips.append(Transform3D(Basis(x_axis * width, y_axis, length_vector), outer))
		dyes.append(AWNING_DYES[index % AWNING_DYES.size()])
		custom.append(Color(rng.randf_range(1.2, 2.2), rng.randf(), length_vector.length(), 0.0))
	var instance: MultiMeshInstance3D = ColosseumMeshKit.multimesh_instance(_strip_mesh(), strips, VELARIUM_MATERIAL, dyes, custom)
	instance.name = "Velarium"
	instance.extra_cull_margin = 4.0
	container.add_child(instance)


static func _catenary(a: Vector3, b: Vector3, sag: float, steps: int) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	for step: int in steps + 1:
		var t: float = float(step) / float(steps)
		points.append(a.lerp(b, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	return points


static func _garland(rng: RandomNumberGenerator, foliage: G.Growth, blossoms: Blossoms, a: Vector3, b: Vector3,
		sag: float, facing: Vector3, scheme: PackedColorArray, blossom_size: float = 0.17) -> void:
	var points: PackedVector3Array = _catenary(a, b, sag, 18)
	G.add_strand(foliage, rng, points, facing, 0.07, Vector2(0.14, 0.22), LAUREL_GREENS)
	for index: int in points.size() - 1:
		var from: Vector3 = points[index]
		var to: Vector3 = points[index + 1]
		var count: int = ceili(from.distance_to(to) / 0.08)
		for blossom: int in count:
			var spot: Vector3 = from.lerp(to, rng.randf()) + Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(-0.08, 0.04), rng.randf_range(-0.04, 0.08))
			blossoms.add(rng, spot + facing * 0.05, facing, blossom_size * rng.randf_range(0.8, 1.2), scheme[rng.randi() % scheme.size()])


static func _build_garlands(rng: RandomNumberGenerator, foliage: G.Growth, blossoms: Blossoms) -> void:
	for index: int in L.BAY_COUNT:
		if L.is_gate_bay(index) or L.is_collapsed_bay(index):
			continue
		var t0: float = L.GATE_THETA + float(index) * L.bay_step()
		var t1: float = t0 + L.bay_step()
		var mid: float = (t0 + t1) * 0.5
		var facing: Vector3 = L.inward(mid)
		var scheme: PackedColorArray = GARLAND_SCHEMES[index % GARLAND_SCHEMES.size()]
		_garland(rng, foliage, blossoms, L.point(t0, -0.8, L.PARAPET_TOP - 0.7), L.point(t1, -0.8, L.PARAPET_TOP - 0.7),
			1.15, facing, scheme)
		if index % 2 == 0:
			_garland(rng, foliage, blossoms, L.point(t0, -0.75, L.STOREY1_TOP - 0.5), L.point(t1, -0.75, L.STOREY1_TOP - 0.5),
				0.9, facing, GARLAND_SCHEMES[(index + 1) % GARLAND_SCHEMES.size()], 0.15)


static func _pot_mesh() -> ArrayMesh:
	var buffer: EnvMeshBuffer = EnvMeshBuffer.new()
	buffer.add_cylinder(Transform3D.IDENTITY, 0.3, 0.42, 0.62, 10, true)
	buffer.add_cylinder(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.58, 0.0)), 0.47, 0.47, 0.1, 10, false)
	return buffer.to_mesh()


static func _add_bush(rng: RandomNumberGenerator, foliage: G.Growth, centre: Vector3, radius: Vector3, leaves: int,
		palette: Array[Color], leaf_size: Vector2) -> void:
	for leaf: int in leaves:
		var direction: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.6, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
		var spot: Vector3 = centre + direction * radius * rng.randf_range(0.55, 1.0)
		G.add_leaf(foliage, rng, spot, direction, direction + Vector3.UP * 0.5, rng.randf_range(leaf_size.x, leaf_size.y), palette)


static func _build_planters(rng: RandomNumberGenerator, foliage: G.Growth, blossoms: Blossoms,
		pots: Array[Transform3D], pot_colors: PackedColorArray) -> void:
	for index: int in L.BAY_COUNT + 1:
		var theta: float = L.GATE_THETA + float(index) * L.bay_step()
		if L.is_collapsed(theta) or L.is_gate_bay(index) or L.is_gate_bay(index - 1):
			continue
		var base: Vector3 = L.point(theta, 0.1, L.PARAPET_TOP)
		var scale: float = rng.randf_range(0.9, 1.15)
		pots.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale), base))
		var tone: float = rng.randf_range(0.85, 1.1)
		pot_colors.append(Color(tone, tone * 0.95, tone * 0.9))
		var facing: Vector3 = L.inward(theta)
		if index % 2 == 0:
			_add_bush(rng, foliage, base + Vector3.UP * 1.25, Vector3(0.65, 0.8, 0.65), 90, LAUREL_GREENS, Vector2(0.16, 0.26))
		else:
			_add_bush(rng, foliage, base + Vector3.UP * 0.95, Vector3(0.6, 0.45, 0.6), 50, G.IVY_GREENS, Vector2(0.14, 0.22))
			for bract: int in 70:
				var direction: Vector3 = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.4, 1.0), rng.randf_range(-1.0, 1.0)).normalized()
				blossoms.add(rng, base + Vector3.UP * 0.95 + direction * Vector3(0.65, 0.5, 0.65), direction, rng.randf_range(0.14, 0.22),
					BOUGAINVILLEA[rng.randi() % BOUGAINVILLEA.size()])
			for cascade: int in rng.randi_range(2, 4):
				var anchor: Vector3 = base + facing * 0.55 + L.tangent(theta) * rng.randf_range(-0.6, 0.6) + Vector3.UP * 0.5
				var points: PackedVector3Array = G.hanging_points(rng, anchor, facing, rng.randf_range(1.5, 4.5), L.tangent(theta))
				G.add_strand(foliage, rng, points, facing, 0.18, Vector2(0.14, 0.22))
				for point: Vector3 in points:
					for bract: int in 3:
						blossoms.add(rng, point + Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.15, 0.15)) + facing * 0.08,
							facing, rng.randf_range(0.13, 0.2), BOUGAINVILLEA[rng.randi() % BOUGAINVILLEA.size()])


## Swags across the gate facade and laurel tubs on its cornice ledge (gate frame: see CurtainGate).
static func _build_gate_festoons(rng: RandomNumberGenerator, foliage: G.Growth, blossoms: Blossoms,
		pots: Array[Transform3D], pot_colors: PackedColorArray) -> void:
	var origin: Vector3 = Vector3(0.0, L.WATER_Y, L.gate_front_z())
	var facing: Vector3 = Vector3.BACK
	var swag_y: float = CurtainGate.SPRING_Y + CurtainGate.OPENING_HALF_WIDTH + 2.4
	var anchors: Array[float] = [-15.6, -11.7, 0.0, 11.7, 15.6]
	for index: int in anchors.size() - 1:
		var a: Vector3 = origin + Vector3(anchors[index], swag_y, 1.6)
		var b: Vector3 = origin + Vector3(anchors[index + 1], swag_y, 1.6)
		var sag: float = 2.2 if absf(anchors[index] - anchors[index + 1]) > 6.0 else 1.0
		_garland(rng, foliage, blossoms, a, b, sag, facing, GARLAND_SCHEMES[0], 0.24)
	for x: float in [-15.6, -11.7, 11.7, 15.6]:
		var top: Vector3 = origin + Vector3(x, swag_y, 1.6)
		_garland(rng, foliage, blossoms, top, top + Vector3(0.0, -5.0, 0.0), 0.0, facing, GARLAND_SCHEMES[1], 0.22)
	var ledge_y: float = swag_y + 1.0 + 1.5
	for x: float in [-14.0, -7.0, 7.0, 14.0]:
		var base: Vector3 = origin + Vector3(x, ledge_y, 1.0)
		pots.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1.6, 1.4, 1.6)), base))
		pot_colors.append(Color(1.0, 0.95, 0.9))
		_add_bush(rng, foliage, base + Vector3.UP * 2.1, Vector3(1.0, 1.3, 1.0), 220, LAUREL_GREENS, Vector2(0.2, 0.32))
