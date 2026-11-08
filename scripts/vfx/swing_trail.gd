class_name SwingTrail
extends Node3D
## Motion smear behind the wrecking ball: a camera-facing ribbon through the ball's recent
## interpolated positions, in world space. Width and opacity follow speed: nothing below
## `min_speed`, full at `full_speed`. Add it as a child of the ball.

const SCENE_PATH := "res://scenes/vfx/swing_trail.tscn"
const TELEPORT_DISTANCE := 8.0
const MAX_POINTS := 48

@export var color := Color(0.95, 0.92, 0.86, 0.55)
## Longest the trail gets, in metres of path.
@export var max_length := 6.0
## Oldest point kept, in seconds; the trail also shortens as it ages out.
@export var max_age := 0.22
@export var ball_radius := 0.5
@export var min_speed := 4.0
@export var full_speed := 20.0

var speed := 0.0

var _points := PackedVector3Array()
var _times := PackedFloat64Array()
var _clock := 0.0
var _mesh := ImmediateMesh.new()
var _material := ShaderMaterial.new()

@onready var _ribbon: MeshInstance3D = $Ribbon


static func attach(ball: Node3D) -> SwingTrail:
	var trail: SwingTrail = (load(SCENE_PATH) as PackedScene).instantiate()
	ball.add_child(trail)
	return trail


func _ready() -> void:
	_ribbon.top_level = true
	_ribbon.global_transform = Transform3D.IDENTITY
	_ribbon.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ribbon.mesh = _mesh
	_material.shader = preload("res://shaders/vfx_trail.gdshader")
	_ribbon.material_override = _material
	_ribbon.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))


func _process(delta: float) -> void:
	var source := get_parent() as Node3D
	if source == null or delta <= 0.0:
		return
	_clock += delta
	sample(source.get_global_transform_interpolated().origin, delta)
	_rebuild()


func sample(point: Vector3, delta: float) -> void:
	if not _points.is_empty():
		var step := point.distance_to(_points[_points.size() - 1])
		if step > TELEPORT_DISTANCE:
			clear()
		else:
			speed = lerpf(speed, step / delta, 1.0 - exp(-delta * 18.0))
	_points.append(point)
	_times.append(_clock)
	_trim()


func clear() -> void:
	_points.clear()
	_times.clear()
	speed = 0.0
	_mesh.clear_surfaces()


func strength() -> float:
	return smoothstep(min_speed, full_speed, speed)


func _trim() -> void:
	while _points.size() > MAX_POINTS or (_points.size() > 2 and _clock - _times[0] > max_age):
		_points.remove_at(0)
		_times.remove_at(0)
	var length := 0.0
	for index in range(_points.size() - 1, 0, -1):
		length += _points[index].distance_to(_points[index - 1])
		if length > max_length:
			_points = _points.slice(index - 1)
			_times = _times.slice(index - 1)
			break


func _rebuild() -> void:
	_mesh.clear_surfaces()
	var amount := strength()
	if amount <= 0.001 or _points.size() < 2:
		return
	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera != null else _points[_points.size() - 1] + Vector3.UP * 10.0
	var count := _points.size()
	var head_width := ball_radius * lerpf(1.2, 2.0, amount)
	var tint := Color(color.r, color.g, color.b, color.a * amount)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index in count:
		var point := _points[index]
		var along := float(index) / float(count - 1)
		var ahead := _points[mini(index + 1, count - 1)]
		var behind := _points[maxi(index - 1, 0)]
		var tangent := (ahead - behind).normalized()
		var side := tangent.cross((eye - point).normalized())
		if side.length_squared() < 1e-6:
			side = tangent.cross(Vector3.UP)
		side = side.normalized() * head_width * 0.5 * sqrt(along)
		var vertex_color := Color(tint.r, tint.g, tint.b, tint.a * along * along)
		_mesh.surface_set_color(vertex_color)
		_mesh.surface_set_uv(Vector2(along, 0.0))
		_mesh.surface_add_vertex(point - side)
		_mesh.surface_set_color(vertex_color)
		_mesh.surface_set_uv(Vector2(along, 1.0))
		_mesh.surface_add_vertex(point + side)
	_mesh.surface_end()
