class_name RaftLinks
extends Node3D
## The raft's body: a ball of chain links, two loose layers on a Fibonacci sphere over a dark core.
## Links are MultiMesh instances; `strike()` knocks out the outer links a sphere passes through
## and returns where they were, so the caller can spray them. Mass is the count of links left.

static var HIDDEN := Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)

@export var outer_count := 2200
@export var inner_count := 1300
@export var random_seed := 7
## Below this height (world y) links read as wet and grown over.
@export var waterline := -2.6

var radius := 6.0

var _outer: MultiMeshInstance3D
var _inner: MultiMeshInstance3D
var _outer_positions := PackedVector3Array()
var _outer_alive := PackedByteArray()
var _alive_count := 0


func build(raft_radius: float) -> void:
	radius = raft_radius
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	_outer = _make_layer("OuterLinks", outer_count, radius - 0.06, 1.0, rng, true)
	_inner = _make_layer("InnerLinks", inner_count, radius - 0.3, 0.8, rng, false)
	var core := MeshInstance3D.new()
	core.name = "Core"
	var sphere := SphereMesh.new()
	sphere.radius = radius - 0.42
	sphere.height = (radius - 0.42) * 2.0
	core.mesh = sphere
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.035, 0.03, 0.03)
	dark.roughness = 1.0
	core.material_override = dark
	add_child(core)


func mass_fraction() -> float:
	return float(_alive_count) / float(maxi(outer_count, 1))


## Removes the outer links within `strike_radius` of `point` (world space) and returns their
## world positions.
func strike(point: Vector3, strike_radius: float) -> PackedVector3Array:
	var removed := PackedVector3Array()
	var local := to_local(point)
	var reach := strike_radius * strike_radius
	for index in _outer_positions.size():
		if _outer_alive[index] == 0:
			continue
		if _outer_positions[index].distance_squared_to(local) > reach:
			continue
		_outer_alive[index] = 0
		_alive_count -= 1
		_outer.multimesh.set_instance_transform(index, HIDDEN)
		removed.append(to_global(_outer_positions[index]))
	return removed


func _make_layer(layer_name: String, count: int, layer_radius: float, size: float, rng: RandomNumberGenerator, is_outer: bool) -> MultiMeshInstance3D:
	var link := TorusMesh.new()
	link.inner_radius = 0.1 * size
	link.outer_radius = 0.2 * size
	link.rings = 12
	link.ring_segments = 6
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = link
	multimesh.instance_count = count
	var golden_angle := PI * (3.0 - sqrt(5.0))
	for index in count:
		var y := 1.0 - (float(index) + 0.5) / float(count) * 2.0
		var ring := sqrt(maxf(1.0 - y * y, 0.0))
		var theta := golden_angle * float(index) + (0.0 if is_outer else 1.3)
		var direction := Vector3(cos(theta) * ring, y, sin(theta) * ring)
		var jitter := rng.randf_range(-0.05, 0.05)
		var position := direction * (layer_radius + jitter)
		var random_forward := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
		var basis := RaftFrame.upright_basis(direction, random_forward)
		basis = basis * Basis(Vector3.RIGHT, rng.randf_range(-0.9, 0.9)) * Basis(Vector3.BACK, rng.randf_range(-0.4, 0.4))
		var scale := rng.randf_range(0.85, 1.15)
		basis = basis * Basis.from_scale(Vector3(1.5 * scale, scale, scale))
		multimesh.set_instance_transform(index, Transform3D(basis, position))
		multimesh.set_instance_color(index, _link_color(position, rng, is_outer))
		if is_outer:
			_outer_positions.append(position)
			_outer_alive.append(1)
	if is_outer:
		_alive_count = count
	var layer := MultiMeshInstance3D.new()
	layer.name = layer_name
	layer.multimesh = multimesh
	layer.material_override = _link_material()
	add_child(layer)
	return layer


func _link_color(position: Vector3, rng: RandomNumberGenerator, is_outer: bool) -> Color:
	var steel := Color(0.55, 0.55, 0.57)
	var rust := Color(0.42, 0.22, 0.11)
	var algae := Color(0.17, 0.26, 0.12)
	var color := steel.lerp(rust, pow(rng.randf(), 2.2))
	var world_y := global_position.y + position.y
	if world_y < waterline + 1.2:
		var wet := clampf((waterline + 1.2 - world_y) / 1.6, 0.0, 1.0)
		color = color.lerp(algae, wet * rng.randf_range(0.5, 1.0))
	if not is_outer:
		color = color.darkened(0.45)
	return color


static func _link_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.metallic = 0.8
	material.roughness = 0.45
	return material
