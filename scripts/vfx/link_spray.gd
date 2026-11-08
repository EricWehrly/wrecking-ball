class_name LinkSpray
extends VfxOneShot
## Chain links bursting off the raft: steel links tumble out in a cone, slow under drag, drift
## away from the raft centre (no world gravity) and shrink away, with a few sparks and glints.

const SCENE_PATH := "res://scenes/vfx/link_spray.tscn"
const MAX_LINKS := 96
const GLINTS := 6

@export var cone_degrees := 38.0
@export var speed_min := 4.0
@export var speed_max := 11.0
@export var drag := 1.8
@export var outward_drift := 1.4
@export var life_min := 1.5
@export var life_max := 2.5

static var _link_mesh: ArrayMesh
static var _steel: StandardMaterial3D
static var _glint_quad: QuadMesh

var _direction := Vector3.UP
var _raft_center := Vector3.ZERO
var _count := 16

var _positions := PackedVector3Array()
var _velocities := PackedVector3Array()
var _spin_axes := PackedVector3Array()
var _spin_rates := PackedFloat32Array()
var _angles := PackedFloat32Array()
var _lives := PackedFloat32Array()
var _sizes := PackedFloat32Array()
var _rest_bases: Array[Basis] = []
var _glint_links := PackedInt32Array()
var _glint_phases := PackedFloat32Array()

@onready var _links: MultiMeshInstance3D = $Links
@onready var _glints: MultiMeshInstance3D = $Glints


static func spawn(parent: Node, position: Vector3, direction: Vector3, raft_center: Vector3, count: int) -> Node3D:
	var spray: LinkSpray = (load(SCENE_PATH) as PackedScene).instantiate()
	spray._direction = direction.normalized() if direction.length_squared() > 1e-8 else (position - raft_center).normalized()
	spray._raft_center = raft_center
	spray._count = clampi(count, 1, MAX_LINKS)
	spray.place(parent, position)
	spray._launch()
	return spray


func _launch() -> void:
	_links.multimesh = _build_multimesh(link_mesh(), _count, false)
	_links.material_override = steel_material()
	_links.custom_aabb = AABB(Vector3(-15, -15, -15), Vector3(30, 30, 30))
	var glint_count := mini(GLINTS, _count)
	_glints.multimesh = _build_multimesh(glint_quad(), glint_count, true)
	_glints.custom_aabb = _links.custom_aabb

	var origin := global_position
	var outward := (origin - _raft_center).normalized()
	var longest := 0.0
	for index in _count:
		var dir := VfxKit.random_in_cone(_direction, deg_to_rad(cone_degrees))
		_positions.append(origin + VfxKit.random_in_cone(dir, PI) * randf() * 0.3)
		_velocities.append(dir * randf_range(speed_min, speed_max) + outward * randf() * 1.5)
		_spin_axes.append(VfxKit.random_in_cone(Vector3.UP, PI))
		_spin_rates.append(randf_range(6.0, 16.0) * (1.0 if randf() < 0.5 else -1.0))
		_angles.append(randf() * TAU)
		_lives.append(randf_range(life_min, life_max))
		_sizes.append(randf_range(0.8, 1.15))
		_rest_bases.append(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)))
		longest = maxf(longest, _lives[index])
	for glint in glint_count:
		_glint_links.append(randi() % _count)
		_glint_phases.append(randf_range(0.05, 0.9))
	lifetime = longest
	var sparks := VfxKit.spark_emitter(clampi(_count * 2, 8, 48), cone_degrees + 15.0, 7.0, 18.0, 0.5, 0.04)
	sparks.name = "Sparks"
	add_child(sparks)
	sparks.basis = VfxKit.basis_from_normal(_direction)
	_animate(0.0, 0.0)


func link_positions() -> PackedVector3Array:
	return _positions


func _animate(delta: float, _progress: float) -> void:
	var origin := global_position
	var damping := exp(-drag * delta)
	var links := _links.multimesh
	for index in _count:
		var position := _positions[index]
		var away := position - _raft_center
		var outward := away.normalized() if away.length_squared() > 1e-6 else _direction
		var velocity := (_velocities[index] + outward * outward_drift * delta) * damping
		_velocities[index] = velocity
		position += velocity * delta
		_positions[index] = position
		_spin_rates[index] *= exp(-0.6 * delta)
		_angles[index] += _spin_rates[index] * delta
		var shrink := _shrink(age / _lives[index]) * _sizes[index]
		var spin := Basis(_spin_axes[index], _angles[index]) * _rest_bases[index]
		links.set_instance_transform(index, Transform3D(spin.scaled(Vector3.ONE * shrink), position - origin))

	var glints := _glints.multimesh
	for glint in _glint_links.size():
		var link := _glint_links[glint]
		var flash := _glint_flash(age - _glint_phases[glint] * _lives[link])
		var size := flash * _shrink(age / _lives[link])
		glints.set_instance_transform(glint, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * maxf(size, 0.001)), _positions[link] - origin))
		glints.set_instance_color(glint, Color(1.0, 0.95, 0.85, flash))


static func _shrink(life_fraction: float) -> float:
	if life_fraction >= 1.0:
		return 0.0
	var tail := clampf((life_fraction - 0.6) / 0.4, 0.0, 1.0)
	return 1.0 - tail * tail


static func _glint_flash(since_peak: float) -> float:
	return exp(-since_peak * since_peak / 0.006)


static func _build_multimesh(mesh: Mesh, count: int, colored: bool) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = colored
	multimesh.mesh = mesh
	multimesh.instance_count = count
	return multimesh


static func glint_quad() -> QuadMesh:
	if _glint_quad == null:
		var material := VfxKit.billboard_material(VfxKit.star_texture(), true)
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.albedo_color = Color(3.0, 2.8, 2.4)
		_glint_quad = VfxKit.quad_mesh(0.8, material)
	return _glint_quad


static func steel_material() -> StandardMaterial3D:
	if _steel == null:
		_steel = StandardMaterial3D.new()
		_steel.albedo_color = Color(0.56, 0.57, 0.6)
		_steel.metallic = 1.0
		_steel.roughness = 0.32
		_steel.metallic_specular = 0.7
	return _steel


## An elongated chain link (stadium-shaped torus) about 0.33 m long, long axis on local Y.
static func link_mesh() -> ArrayMesh:
	if _link_mesh != null:
		return _link_mesh
	var straight := 0.12
	var bend := 0.07
	var wire := 0.034
	var bend_steps := 8
	var tube_steps := 8
	var centres := PackedVector3Array()
	var outwards := PackedVector3Array()
	for half in 2:
		var cap_y := straight * 0.5 if half == 0 else -straight * 0.5
		for step in bend_steps + 1:
			var angle := PI * (half + float(step) / bend_steps)
			var out := Vector3(cos(angle), sin(angle), 0.0)
			centres.append(Vector3(0.0, cap_y, 0.0) + out * bend)
			outwards.append(out)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for ring in centres.size():
		for step in tube_steps:
			var theta := TAU * step / tube_steps
			var normal := outwards[ring] * cos(theta) + Vector3(0, 0, 1) * sin(theta)
			vertices.append(centres[ring] + normal * wire)
			normals.append(normal)
	var indices := PackedInt32Array()
	var rings := centres.size()
	for ring in rings:
		var next_ring := (ring + 1) % rings
		for step in tube_steps:
			var next_step := (step + 1) % tube_steps
			var a := ring * tube_steps + step
			var b := next_ring * tube_steps + step
			var c := next_ring * tube_steps + next_step
			var d := ring * tube_steps + next_step
			_add_clockwise(indices, vertices, normals, a, b, c)
			_add_clockwise(indices, vertices, normals, a, c, d)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	_link_mesh = ArrayMesh.new()
	_link_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _link_mesh


## Godot treats clockwise triangles as front faces; orient each against its vertex normals.
static func _add_clockwise(indices: PackedInt32Array, vertices: PackedVector3Array,
		normals: PackedVector3Array, a: int, b: int, c: int) -> void:
	var face := (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a])
	if face.dot(normals[a] + normals[b] + normals[c]) > 0.0:
		indices.append_array([a, c, b])
	else:
		indices.append_array([a, b, c])
