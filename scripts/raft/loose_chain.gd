class_name LooseChain
extends Node3D
## A piece of chain that has come off the raft, as a kinematic rope: Verlet particles with fixed
## spacing, no engine physics. Free pieces whip, then fall into the water and burst into a
## `LinkSpray`. A pinned piece hangs from an anchor on the raft and lies on the water (a trailing
## loose end) until `release()` lets it go.

const GROUP := &"loose_chains"
const WHIP_SECONDS := 0.9
const MAX_SECONDS := 4.0
const CONSTRAINT_PASSES := 6
const FALL_PULL := 16.0
const FLOAT_PULL := 5.0

var water_level := -3.0
var raft_center := Vector3.ZERO
var pinned := false
var finished := false

var _positions := PackedVector3Array()
var _previous := PackedVector3Array()
var _spacing := 0.4
var _reference_up := Vector3.UP
var _whip_axis := Vector3.RIGHT
var _age := 0.0
var _anchor: Node3D
var _anchor_local := Vector3.ZERO
var _swim := false
var _multimesh: MultiMesh
var _wire_phase := 0.0


## Free piece: `link_origins` are world positions along the cut-off tail, `kick` the velocity the
## hit gave its first link (it fades along the piece).
static func spawn_free(parent: Node, mesh: Mesh, link_origins: PackedVector3Array, tints: PackedColorArray, kick: Vector3, centre: Vector3, up: Vector3) -> LooseChain:
	var chain := _create(parent, mesh, link_origins, tints, centre, up)
	var along := link_origins.size()
	for index in along:
		var fade := 1.0 - 0.7 * float(index) / maxf(along - 1, 1.0)
		chain._previous[index] = chain._positions[index] - kick * fade / 60.0
	chain._whip_axis = kick.cross(up).normalized() if kick.cross(up).length_squared() > 1e-6 else up.cross(Vector3.RIGHT).normalized()
	return chain


## Trailing end hanging from `anchor` (at `anchor_local`) and floating on the water. It starts
## already lying on the surface, trailing away from the raft (starting it hanging straight down
## left it metres under water for its first frame).
static func spawn_trailing(parent: Node, mesh: Mesh, anchor: Node3D, anchor_local: Vector3, link_count: int, spacing: float, centre: Vector3, surface: float = -3.0) -> LooseChain:
	var root := anchor.to_global(anchor_local)
	var outward := (root - centre)
	var sideways := Vector3(outward.x, 0.0, outward.z).normalized()
	var origins := PackedVector3Array()
	var at := root
	for index in link_count:
		origins.append(at)
		var step := (sideways * 0.6 + Vector3.DOWN).normalized() if at.y > surface + 0.04 else sideways
		at += step * spacing
		at.y = maxf(at.y, surface + 0.04)
	var tints := PackedColorArray()
	tints.resize(link_count)
	tints.fill(Color(0.36, 0.26, 0.17))
	var chain := _create(parent, mesh, origins, tints, centre, outward.normalized())
	chain.pinned = true
	chain._anchor = anchor
	chain._anchor_local = anchor_local
	chain._swim = true
	chain._whip_axis = sideways.cross(Vector3.UP).normalized()
	return chain


static func _create(parent: Node, mesh: Mesh, origins: PackedVector3Array, tints: PackedColorArray, centre: Vector3, up: Vector3) -> LooseChain:
	var chain := LooseChain.new()
	chain.name = "LooseChain"
	chain.add_to_group(GROUP)
	chain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	chain._positions = origins.duplicate()
	chain._previous = origins.duplicate()
	chain.raft_center = centre
	chain._reference_up = up
	chain._spacing = origins[0].distance_to(origins[1]) if origins.size() > 1 else 0.4
	chain._wire_phase = randf() * TAU
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = origins.size()
	for index in origins.size():
		multimesh.set_instance_color(index, tints[index])
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = multimesh
	visual.material_override = RaftLinkMesh.material()
	visual.custom_aabb = AABB(Vector3(-60, -30, -60), Vector3(120, 60, 120))
	chain.add_child(visual)
	chain._multimesh = multimesh
	chain.top_level = true
	parent.add_child(chain)
	chain.global_transform = Transform3D.IDENTITY
	chain._write_instances()
	return chain


func link_count() -> int:
	return _positions.size()


func link_positions() -> PackedVector3Array:
	return _positions


func release() -> void:
	pinned = false
	_swim = false
	_age = 0.0


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if finished:
		return
	_age += delta
	_integrate(delta)
	for pass_index in CONSTRAINT_PASSES:
		_satisfy_spacing()
	_write_instances()
	if not pinned and _should_finish():
		_finish()


func _integrate(delta: float) -> void:
	if pinned and _anchor != null and is_instance_valid(_anchor):
		_positions[0] = _anchor.to_global(_anchor_local)
	var whip := maxf(1.0 - _age / WHIP_SECONDS, 0.0)
	var pull := FLOAT_PULL if _swim else lerpf(2.0, FALL_PULL, smoothstep(WHIP_SECONDS * 0.4, WHIP_SECONDS * 1.2, _age))
	var damping := 0.985 if _swim else 0.992
	for index in _positions.size():
		if pinned and index == 0:
			continue
		var position := _positions[index]
		var velocity := (position - _previous[index]) * damping
		var acceleration := Vector3.DOWN * pull
		if _swim:
			acceleration += _whip_axis * sin(_age * 1.6 + _wire_phase + index * 0.5) * 1.4
		else:
			acceleration += _whip_axis * sin(_age * 16.0 - index * 0.45) * 30.0 * whip
			acceleration += (position - raft_center).normalized() * 3.0 * whip
		_previous[index] = position
		var next := position + velocity + acceleration * delta * delta
		if _swim:
			next.y = maxf(next.y, water_level + WaterWaves.height_at_point(next) + 0.04)
		_positions[index] = next


func _satisfy_spacing() -> void:
	for index in _positions.size() - 1:
		var offset := _positions[index + 1] - _positions[index]
		var length := offset.length()
		if length < 1e-6:
			continue
		var correction := offset * ((length - _spacing) / length)
		if pinned and index == 0:
			_positions[index + 1] -= correction
		else:
			_positions[index] += correction * 0.5
			_positions[index + 1] -= correction * 0.5
	if _swim:
		for index in _positions.size():
			_positions[index].y = maxf(_positions[index].y, water_level + WaterWaves.height_at_point(_positions[index]) + 0.04)


func _should_finish() -> bool:
	if _age >= MAX_SECONDS:
		return true
	var below := 0
	for position in _positions:
		if position.y < water_level:
			below += 1
	return below * 10 >= _positions.size() * 7


func _finish() -> void:
	finished = true
	var centroid := Vector3.ZERO
	for position in _positions:
		centroid += position
	centroid /= float(maxi(_positions.size(), 1))
	var landing := Vector3(centroid.x, water_level, centroid.z)
	var parent := get_parent()
	if parent != null and is_inside_tree():
		WaterSplash.spawn(parent, landing, clampf(_positions.size() / 40.0, 0.25, 0.8))
		LinkSpray.spawn(parent, landing + Vector3.UP * 0.3, Vector3.UP, raft_center, mini(_positions.size(), LinkSpray.MAX_LINKS))
	queue_free()


func _write_instances() -> void:
	var count := _positions.size()
	for index in count:
		var toward := _positions[mini(index + 1, count - 1)] - _positions[maxi(index - 1, 0)]
		var long_axis := toward.normalized() if toward.length_squared() > 1e-8 else Vector3.UP
		var side := long_axis.cross(_reference_up)
		if side.length_squared() < 1e-6:
			side = long_axis.cross(Vector3.RIGHT)
		side = side.normalized()
		var flat := Basis(side, long_axis, side.cross(long_axis))
		var turned := Basis(long_axis, PI * 0.5 * (index % 2)) * flat
		_multimesh.set_instance_transform(index, Transform3D(turned, _positions[index]))
