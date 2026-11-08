class_name BallBolts
extends MeshInstance3D
## The magnetic field between attached guns, drawn as ribbons just under the ball's surface. Each gun is joined to its
## nearest attached neighbours; the ribbons are one `ArrayMesh` rebuilt only when the gun set changes (at most once per
## frame, however many guns changed), and `shaders/ball_bolts.gdshader` bends and animates them. It reads the `GunRig` and
## listens to gun events; combat and the shader's internals stay out of it. Vertex layout is documented in the shader.

const RIG_NODE := "GunRig"
const NEAREST_COUNT := 2
## Up to this many guns every pair is checked directly; beyond it the search covers the lattice neighbours and their
## neighbours, and falls back to every gun for one that finds nothing there.
const SEARCH_ALL_LIMIT := 64
const SEGMENTS := 8
const STRANDS := 2
const BIGGEST_RADIUS := 3.0

var pair_count: int = 0
var rebuild_count: int = 0

var _rig: GunRig
var _ball: Node3D
var _lattice: GunSocketLattice
var _dirty: bool = true
var _template_uv := PackedVector2Array()
var _template_indices := PackedInt32Array()


func _ready() -> void:
	_ball = get_parent() as Node3D
	_rig = _ball.get_node_or_null(RIG_NODE) as GunRig
	_lattice = GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_build_templates()
	if _rig != null:
		set_instance_shader_parameter(&"shell_radius", _rig.shell_radius())
	EventBus.subscribe(GunAttached, _on_gun_set_changed)
	EventBus.subscribe(GunDetached, _on_gun_set_changed)
	EventBus.subscribe(GunLoadChanged, _on_gun_load_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(GunAttached, _on_gun_set_changed)
	EventBus.unsubscribe(GunDetached, _on_gun_set_changed)
	EventBus.unsubscribe(GunLoadChanged, _on_gun_load_changed)


func _process(_delta: float) -> void:
	if _dirty:
		rebuild()


## Socket-index pairs to join, each once, smaller index first.
func collect_pairs() -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	if _rig == null:
		return pairs
	var sockets := PackedInt32Array()
	for gun in _rig.attached_guns():
		sockets.append(gun.socket_index)
	if sockets.size() < 2:
		return pairs
	var search_all := sockets.size() <= SEARCH_ALL_LIMIT
	var seen: Dictionary = {}
	for socket_index in sockets:
		var found := _nearest(socket_index, sockets if search_all else _two_hops(socket_index))
		if found.is_empty() and not search_all:
			found = _nearest(socket_index, sockets)
		for other in found:
			var low := mini(socket_index, other)
			var high := maxi(socket_index, other)
			var key := low * GunRig.SOCKET_CAPACITY + high
			if not seen.has(key):
				seen[key] = true
				pairs.append(Vector2i(low, high))
	return pairs


func rebuild() -> void:
	_dirty = false
	rebuild_count += 1
	var pairs := collect_pairs()
	pair_count = pairs.size()
	if pairs.is_empty():
		mesh = null
		return
	var ring_vertices := (SEGMENTS + 1) * 2
	var positions := PackedVector3Array()
	var ends := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for pair in pairs:
		var from_direction := _lattice.directions[pair.x]
		var to_direction := _lattice.directions[pair.y]
		var seed_value := fposmod(float(pair.x * 37 + pair.y * 101) * 0.6180339, 1.0)
		for strand in STRANDS:
			var base := positions.size()
			_append_filled(positions, from_direction, ring_vertices)
			_append_filled(ends, to_direction, ring_vertices)
			var color := Color(fposmod(seed_value + strand * 0.37, 1.0), float(strand), 0.0, 1.0)
			var color_block := PackedColorArray()
			color_block.resize(ring_vertices)
			color_block.fill(color)
			colors.append_array(color_block)
			uvs.append_array(_template_uv)
			for index in _template_indices:
				indices.append(base + index)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = ends
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var built := ArrayMesh.new()
	built.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	built.custom_aabb = AABB(Vector3.ONE * -BIGGEST_RADIUS, Vector3.ONE * BIGGEST_RADIUS * 2.0)
	mesh = built


func _nearest(socket_index: int, candidates: PackedInt32Array) -> PackedInt32Array:
	var direction := _lattice.directions[socket_index]
	var best := PackedInt32Array()
	var best_alignment := PackedFloat32Array()
	for other in candidates:
		if other == socket_index or _rig.socket_occupant(other) == null:
			continue
		var alignment := direction.dot(_lattice.directions[other])
		var position := best.size()
		while position > 0 and best_alignment[position - 1] < alignment:
			position -= 1
		if position >= NEAREST_COUNT:
			continue
		best.insert(position, other)
		best_alignment.insert(position, alignment)
		if best.size() > NEAREST_COUNT:
			best.resize(NEAREST_COUNT)
			best_alignment.resize(NEAREST_COUNT)
	return best


func _two_hops(socket_index: int) -> PackedInt32Array:
	var reached: Dictionary = {}
	for first in _lattice.neighbours[socket_index]:
		reached[first] = true
		for second in _lattice.neighbours[first]:
			reached[second] = true
	return PackedInt32Array(reached.keys())


func _append_filled(target: PackedVector3Array, value: Vector3, count: int) -> void:
	var block := PackedVector3Array()
	block.resize(count)
	block.fill(value)
	target.append_array(block)


func _build_templates() -> void:
	for step in SEGMENTS + 1:
		var along := float(step) / float(SEGMENTS)
		_template_uv.append(Vector2(along, -1.0))
		_template_uv.append(Vector2(along, 1.0))
	for step in SEGMENTS:
		var first := step * 2
		_template_indices.append_array(PackedInt32Array([
			first, first + 1, first + 2, first + 1, first + 3, first + 2,
		]))


func _on_gun_set_changed(event: Object) -> void:
	if event.ball == _ball:
		_dirty = true


func _on_gun_load_changed(event: GunLoadChanged) -> void:
	if event.ball == _ball:
		set_instance_shader_parameter(&"shell_radius", event.gun_load.radius)
