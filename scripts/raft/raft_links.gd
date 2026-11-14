class_name RaftLinks
extends Node3D
## The raft's body: a ball of wound chain. Strands of alternating links follow slowly curving great
## circles around the centre, wound in layers like twine (light chain outside, stud-link anchor
## chain in the core). One MultiMesh per layer; each strand owns a contiguous instance range.
##
## `strike()` snaps the strands under a point, outermost layer first. The strand's loose end comes
## away as a `LooseChain`. Radius, density and mass on the owning `RaftFrame` follow the links left,
## and `RaftTooSmall` is raised once the shell can no longer hold a rider.

class Strand extends RefCounted:
	var layer: Layer
	var first := 0
	var lo := 0
	var hi := 0
	var transforms: Array[Transform3D] = []
	var centres := PackedVector3Array()
	var colors := PackedColorArray()

	func alive() -> int:
		return hi - lo

	func total() -> int:
		return transforms.size()

class Layer extends RefCounted:
	var multimesh: MultiMesh
	var mesh: ArrayMesh
	var strands: Array[Strand] = []
	var centre_radius := 0.0
	var studded := false
	var weight := 1.0
	var total_links := 0
	var alive_links := 0

class Dressing extends RefCounted:
	var multimesh: MultiMesh
	var strands: Array[Strand] = []
	var link_indices := PackedInt32Array()

class Trailing extends RefCounted:
	var chain: LooseChain
	var strand: Strand
	var link_index := 0

static var HIDDEN := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)

const LAYER_FRACTIONS := [1.0, 0.8667, 0.7333, 0.6, 0.4667]
const LAYER_WIRES := [0.062, 0.066, 0.07, 0.1, 0.105]
const LAYER_COVERAGE := [0.95, 0.5, 0.45, 0.5, 0.5]
const LAYER_DARKNESS := [0.0, 0.2, 0.38, 0.55, 0.65]
const STUD_FROM_LAYER := 3
const STUD_WEIGHT := 1.8
const STRAND_ARC := Vector2(1.4, 2.6)
const STRAND_DEPTH_STEP := 0.12
const LINK_HALF_EXTENT := 0.3
## An enemy weapon's blow: impulse per link it snaps, and how far around the point it bites (m).
const WEAPON_IMPULSE_PER_LINK := 6.0
const WEAPON_CONTACT_RADIUS := 0.35

@export var random_seed := 7
## Raft-local height of the water surface as a fraction of the radius (rafts float centre 2% of the radius below the water).
@export var waterline_fraction := 0.02
## The raft cannot hold a rider once its radius falls below this fraction of the built radius.
@export_range(0.1, 0.9) var minimum_radius_fraction := 0.5
@export var settle_speed := 2.5
@export var weed_count := 120
@export var barnacle_count := 300
## Loose chain ends hanging off the ball into the water: none by default.
@export var trailing_ends := 0

var radius := 6.0
var base_radius := 6.0
var minimum_radius := 3.0

var _raft: RaftFrame
var _base_density := 1.0
var _layers: Array[Layer] = []
var _dressings: Array[Dressing] = []
var _trailing: Array[Trailing] = []
var _total_weight := 0.0
var _alive_weight := 0.0
var _floor_radius := 0.0
var _layer_gap := 0.0
var _too_small_raised := false


func build(raft_radius: float) -> void:
	base_radius = raft_radius
	radius = raft_radius
	_raft = get_parent() as RaftFrame
	if _raft != null:
		_base_density = _raft.density
		_raft.links_manage_size = true
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	_layer_gap = base_radius * (LAYER_FRACTIONS[0] - LAYER_FRACTIONS[1])
	_floor_radius = base_radius * LAYER_FRACTIONS[-1] - _layer_gap
	minimum_radius = base_radius * minimum_radius_fraction
	for index in LAYER_FRACTIONS.size():
		_layers.append(_build_layer(index, rng))
	_add_core()
	_add_dressing(rng)
	_add_trailing_ends(rng)
	_alive_weight = _total_weight


func mass_fraction() -> float:
	return _alive_weight / maxf(_total_weight, 0.001)


func link_count() -> int:
	var total := 0
	for layer in _layers:
		total += layer.alive_links
	return total


func layer_link_count(layer_index: int) -> int:
	return _layers[layer_index].alive_links


func layer_total(layer_index: int) -> int:
	return _layers[layer_index].total_links


func layer_count() -> int:
	return _layers.size()


func strand_count() -> int:
	var total := 0
	for layer in _layers:
		total += layer.strands.size()
	return total


## Radius the shell is shrinking toward: the core plus a gap for each layer's remaining fraction.
func target_radius() -> float:
	var level := _floor_radius
	for layer in _layers:
		level += _layer_gap * float(layer.alive_links) / float(maxi(layer.total_links, 1))
	return level


func _enter_tree() -> void:
	EventBus.subscribe(WeaponHitRaft, _on_weapon_hit_raft)


func _exit_tree() -> void:
	EventBus.unsubscribe(WeaponHitRaft, _on_weapon_hit_raft)
	_break_reference_cycles()


## Strands point at their layer and layers list their strands; RefCounted can't free that loop by
## itself, so it (and every layer's MultiMesh) would leak.
func _break_reference_cycles() -> void:
	for layer in _layers:
		for strand in layer.strands:
			strand.layer = null
		layer.strands.clear()
	for dressing in _dressings:
		dressing.strands.clear()
	for trailing in _trailing:
		trailing.strand = null
	_layers.clear()
	_dressings.clear()
	_trailing.clear()


## An enemy's weapon came down on this raft: snaps strands in proportion to the blow, kicked away
## from the raft's centre.
func _on_weapon_hit_raft(event: WeaponHitRaft) -> void:
	if _raft == null or event.raft != _raft:
		return
	var budget := clampi(ceili(event.impulse / WEAPON_IMPULSE_PER_LINK), 1, 80)
	var kick := (event.point - _raft.center()).normalized() * 4.0
	strike(event.point, WEAPON_CONTACT_RADIUS, budget, kick)


func can_hold_rider() -> bool:
	return target_radius() >= minimum_radius


func _physics_process(delta: float) -> void:
	settle(delta)
	var water := world_waterline()
	for trailing in _trailing:
		if is_instance_valid(trailing.chain) and trailing.chain.pinned:
			trailing.chain.water_level = water


## Moves the live radius toward the target and writes radius, density and so mass to the raft.
func settle(delta: float) -> void:
	radius = move_toward(radius, target_radius(), settle_speed * delta)
	_apply_to_raft()


func _apply_to_raft() -> void:
	if _raft == null:
		return
	_raft.radius = radius
	var size_ratio := pow(maxf(radius, 0.1) / base_radius, 3.0)
	_raft.density = _base_density * mass_fraction() / size_ratio


## Snaps the strands whose links lie within `contact_radius` of `point` (world space), outermost
## layer first, until about `link_budget` links are lost. Returns the world positions lost.
func strike(point: Vector3, contact_radius: float, link_budget: int = 1, kick: Vector3 = Vector3.ZERO) -> PackedVector3Array:
	var removed := PackedVector3Array()
	var local := to_local(point)
	var reach := contact_radius + LINK_HALF_EXTENT
	var reach_squared := reach * reach
	var distance_from_centre := local.length()
	for layer in _layers:
		if absf(distance_from_centre - layer.centre_radius) > reach:
			continue
		var hits: Array[Array] = []
		for strand in layer.strands:
			var best := _nearest_link(strand, local, reach_squared)
			if best.x >= 0:
				hits.append([best.y, strand, int(best.x)])
		if hits.is_empty():
			continue
		hits.sort_custom(_by_distance)
		var lost := 0
		for hit in hits:
			if lost >= link_budget:
				break
			lost += _snap(hit[1], hit[2], kick, removed)
		break
	if not removed.is_empty():
		_after_loss()
	return removed


static func _by_distance(first: Array, second: Array) -> bool:
	return first[0] < second[0]


## (index, squared distance) of the strand's nearest alive link inside the reach; index -1 if none.
func _nearest_link(strand: Strand, local: Vector3, reach_squared: float) -> Vector2:
	var best_index := -1
	var best_distance := reach_squared
	for index in range(strand.lo, strand.hi):
		var distance := strand.centres[index].distance_squared_to(local)
		if distance <= best_distance:
			best_distance = distance
			best_index = index
	return Vector2(best_index, best_distance)


func _snap(strand: Strand, cut_index: int, kick: Vector3, removed: PackedVector3Array) -> int:
	var peel_head := cut_index - strand.lo < strand.hi - cut_index
	var indices: Array[int] = []
	if peel_head:
		for index in range(cut_index, strand.lo - 1, -1):
			indices.append(index)
	else:
		for index in range(cut_index, strand.hi):
			indices.append(index)
	var layer := strand.layer
	var origins := PackedVector3Array()
	var tints := PackedColorArray()
	for index in indices:
		var world_position := to_global(strand.centres[index])
		origins.append(world_position)
		tints.append(strand.colors[index])
		removed.append(world_position)
		layer.multimesh.set_instance_transform(strand.first + index, HIDDEN)
	var lost := indices.size()
	_hide_dressing(strand, indices)
	_release_trailing(strand, indices)
	if peel_head:
		strand.lo = cut_index + 1
	else:
		strand.hi = cut_index
	layer.alive_links -= lost
	_alive_weight -= layer.weight * lost
	var up := (origins[0] - global_position).normalized()
	var spawn_parent: Node = get_tree().current_scene if is_inside_tree() and get_tree().current_scene != null else get_parent()
	if spawn_parent != null and is_inside_tree():
		var chain := LooseChain.spawn_free(spawn_parent, layer.mesh, origins, tints, kick, global_position, up)
		chain.water_level = world_waterline()
	return lost


func _after_loss() -> void:
	if _too_small_raised or can_hold_rider():
		return
	_too_small_raised = true
	EventBus.emit(RaftTooSmall.new(_raft, target_radius(), minimum_radius))


func _hide_dressing(strand: Strand, lost_indices: Array[int]) -> void:
	for dressing in _dressings:
		for item in dressing.strands.size():
			if dressing.strands[item] == strand and dressing.link_indices[item] in lost_indices:
				dressing.multimesh.set_instance_transform(item, HIDDEN)


func _release_trailing(strand: Strand, lost_indices: Array[int]) -> void:
	for trailing in _trailing:
		if trailing.strand == strand and trailing.link_index in lost_indices and trailing.chain.pinned:
			trailing.chain.release()


func _build_layer(index: int, rng: RandomNumberGenerator) -> Layer:
	var layer := Layer.new()
	var wire: float = LAYER_WIRES[index]
	layer.studded = index >= STUD_FROM_LAYER
	layer.weight = STUD_WEIGHT if layer.studded else 1.0
	layer.centre_radius = base_radius * LAYER_FRACTIONS[index] - RaftLinkMesh.width(wire) * 0.5
	layer.mesh = RaftLinkMesh.link_mesh(wire, layer.studded)
	var pitch := RaftLinkMesh.pitch(wire)
	var area := 4.0 * PI * layer.centre_radius * layer.centre_radius
	var wanted_links: float = LAYER_COVERAGE[index] * area / (pitch * RaftLinkMesh.width(wire))
	var strands_wanted := 0
	var planned: Array[int] = []
	var planned_total := 0
	while planned_total < wanted_links:
		var arc := rng.randf_range(STRAND_ARC.x, STRAND_ARC.y)
		var links := maxi(int(arc * layer.centre_radius / pitch), 4)
		planned.append(links)
		planned_total += links
		strands_wanted += 1
	layer.total_links = planned_total
	layer.alive_links = planned_total
	_total_weight += layer.weight * planned_total

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = layer.mesh
	multimesh.instance_count = planned_total
	layer.multimesh = multimesh
	var cursor := 0
	for strand_index in strands_wanted:
		var strand := _lay_strand(layer, index, strand_index, planned[strand_index], pitch, rng)
		strand.first = cursor
		cursor += strand.total()
		layer.strands.append(strand)
		_write_strand(layer, strand, index, rng)

	var node := MultiMeshInstance3D.new()
	node.name = "Layer%d" % index
	node.multimesh = multimesh
	node.material_override = RaftLinkMesh.material()
	node.custom_aabb = AABB(Vector3.ONE * -(base_radius + 1.0), Vector3.ONE * (base_radius + 1.0) * 2.0)
	add_child(node)
	return layer


## A strand is a path walked along the sphere: step one pitch along the heading, parallel-transport
## the heading, then turn it slightly about the radial so the great circle drifts.
func _lay_strand(layer: Layer, _layer_index: int, strand_index: int, link_total: int, pitch: float, rng: RandomNumberGenerator) -> Strand:
	var strand := Strand.new()
	strand.layer = layer
	strand.hi = link_total
	var depth := layer.centre_radius - float(strand_index % 3) * STRAND_DEPTH_STEP
	var direction := _random_direction(rng)
	var heading := RaftFrame.tangent(_random_direction(rng), direction)
	var curve := rng.randfn(0.0, 0.12)
	var step_angle := pitch / depth
	for link in link_total:
		var flat := Basis(heading.cross(direction), heading, direction)
		var basis := Basis(heading, PI * 0.5 * (link % 2)) * flat
		var position := direction * depth
		strand.transforms.append(Transform3D(basis, position))
		strand.centres.append(position)
		var next_direction := direction * cos(step_angle) + heading * sin(step_angle)
		var next_heading := heading * cos(step_angle) - direction * sin(step_angle)
		direction = next_direction.normalized()
		heading = RaftFrame.tangent(next_heading.rotated(direction, curve * step_angle), direction)
	return strand


func _write_strand(layer: Layer, strand: Strand, layer_index: int, rng: RandomNumberGenerator) -> void:
	var bias := rng.randf()
	for link in strand.total():
		layer.multimesh.set_instance_transform(strand.first + link, strand.transforms[link])
		var color := _link_color(strand.centres[link], layer_index, bias, rng)
		strand.colors.append(color)
		layer.multimesh.set_instance_color(strand.first + link, color)


func _link_color(position: Vector3, layer_index: int, strand_bias: float, rng: RandomNumberGenerator) -> Color:
	var steel := Color(0.55, 0.55, 0.57)
	var rust := Color(0.42, 0.22, 0.11)
	var algae := Color(0.17, 0.26, 0.12)
	var color := steel.lerp(rust, clampf(pow(rng.randf(), 2.2) * 0.7 + strand_bias * 0.3, 0.0, 1.0))
	var local_y := position.y
	var wet_depth := (local_waterline() + 0.9) - local_y
	if wet_depth > 0.0:
		color = color.lerp(algae, clampf(wet_depth / 1.8, 0.0, 1.0) * rng.randf_range(0.5, 1.0))
		color = color.darkened(clampf(wet_depth / 6.0, 0.0, 0.35))
	return color.darkened(LAYER_DARKNESS[layer_index])


func _random_direction(rng: RandomNumberGenerator) -> Vector3:
	var y := rng.randf_range(-1.0, 1.0)
	var theta := rng.randf() * TAU
	var ring := sqrt(1.0 - y * y)
	return Vector3(cos(theta) * ring, y, sin(theta) * ring)


func _add_core() -> void:
	var core := MeshInstance3D.new()
	core.name = "Core"
	var inner_radius: float = _layers[-1].centre_radius - 0.4
	var sphere := SphereMesh.new()
	sphere.radius = inner_radius
	sphere.height = inner_radius * 2.0
	core.mesh = sphere
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.026, 0.024)
	dark.roughness = 1.0
	core.material_override = dark
	add_child(core)


func _add_dressing(rng: RandomNumberGenerator) -> void:
	var outer := _layers[0]
	var band: Array[Array] = []
	for strand in outer.strands:
		for link in strand.total():
			var local_y := strand.centres[link].y
			if local_y > local_waterline() - 0.9 and local_y < local_waterline() + 0.7:
				band.append([strand, link])
	if band.is_empty():
		return
	_dressings.append(_scatter(band, weed_count, _weed_mesh(), _weed_material(), "Weed", rng, true))
	_dressings.append(_scatter(band, barnacle_count, _barnacle_mesh(), _barnacle_material(), "Barnacles", rng, false))


func _scatter(band: Array[Array], count: int, mesh: Mesh, material: Material, node_name: String, rng: RandomNumberGenerator, hanging: bool) -> Dressing:
	var dressing := Dressing.new()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = count
	dressing.multimesh = multimesh
	for item in count:
		var pick: Array = band[rng.randi() % band.size()]
		var strand: Strand = pick[0]
		var link: int = pick[1]
		var centre := strand.centres[link]
		var out := centre.normalized()
		var basis: Basis
		if hanging:
			var down := (Vector3.DOWN + out * 0.25 + Vector3(rng.randf_range(-0.2, 0.2), 0.0, rng.randf_range(-0.2, 0.2))).normalized()
			var side := down.cross(Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1))).normalized()
			basis = Basis(side, down, side.cross(down))
			basis = basis.scaled_local(Vector3.ONE * rng.randf_range(0.6, 1.4))
		else:
			var tilt := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			basis = RaftFrame.upright_basis(out, tilt).scaled_local(Vector3.ONE * rng.randf_range(0.6, 1.6))
		var offset := out * rng.randf_range(0.12, 0.26) + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12), rng.randf_range(-0.12, 0.12))
		multimesh.set_instance_transform(item, Transform3D(basis, centre + offset))
		dressing.strands.append(strand)
		dressing.link_indices.append(link)
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	node.custom_aabb = AABB(Vector3.ONE * -(base_radius + 2.0), Vector3.ONE * (base_radius + 2.0) * 2.0)
	add_child(node)
	return dressing


func _add_trailing_ends(rng: RandomNumberGenerator) -> void:
	var outer := _layers[0]
	var parent: Node = get_parent() if get_parent() != null else self
	for end in trailing_ends:
		var wanted_angle := rng.randf() * TAU
		var best_strand: Strand = null
		var best_link := 0
		var best_score := INF
		for strand in outer.strands:
			for link in strand.total():
				var centre := strand.centres[link]
				var angle_error := absf(wrapf(atan2(centre.z, centre.x) - wanted_angle, -PI, PI))
				var score := absf(centre.y - local_waterline() + 0.4) * 2.0 + angle_error
				if centre.y < local_waterline() + 0.8 and centre.y > local_waterline() - 0.2 and score < best_score:
					best_score = score
					best_strand = strand
					best_link = link
		if best_strand == null:
			continue
		var trailing := Trailing.new()
		trailing.strand = best_strand
		trailing.link_index = best_link
		var chain := LooseChain.spawn_trailing(parent, RaftLinkMesh.link_mesh(LAYER_WIRES[0], false), self, best_strand.centres[best_link], 18, RaftLinkMesh.pitch(LAYER_WIRES[0]), global_position, world_waterline())
		chain.water_level = world_waterline()
		trailing.chain = chain
		_trailing.append(trailing)


static func _weed_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 5
	var length := 0.22
	for step in segments + 1:
		var along := float(step) / segments
		var half_width := lerpf(0.08, 0.05, along)
		var sway := sin(along * 3.0) * 0.03
		surface.set_normal(Vector3(0, 0, 1))
		surface.set_uv(Vector2(0.0, along))
		surface.add_vertex(Vector3(-half_width + sway, along * length, 0.0))
		surface.set_normal(Vector3(0, 0, 1))
		surface.set_uv(Vector2(1.0, along))
		surface.add_vertex(Vector3(half_width + sway, along * length, 0.0))
	for step in segments:
		var a := step * 2
		for offset in [0, 1, 3, 0, 3, 2]:
			surface.add_index(a + offset)
	return surface.commit()


static func _weed_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.1, 0.24, 0.09)
	material.roughness = 0.8
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _barnacle_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.07
	mesh.height = 0.1
	mesh.radial_segments = 6
	mesh.rings = 3
	return mesh


static func _barnacle_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.69, 0.6)
	material.roughness = 0.9
	return material


func local_waterline() -> float:
	return base_radius * waterline_fraction


## The water surface in world space: the raft's own level when it has one, else its centre plus the local waterline.
func world_waterline() -> float:
	if _raft != null and "water_level" in _raft:
		return _raft.water_level
	return global_position.y + local_waterline()
