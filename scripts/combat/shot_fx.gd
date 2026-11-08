class_name ShotFx
extends Node3D
## One shared line batch for a ball's tracers, hit sparks and in-flight projectiles: a single draw call however many
## guns fire. Guns hand their `GunPresentation` the shot; the presentation hands it here. Greybox lines only.

const MAX_TRACERS := 160
const MAX_SPARKS := 80
const TRACER_SECONDS := 0.08
const SPARK_SECONDS := 0.15
const SPARK_SIZE := 0.25
const PROJECTILE_TAIL := 0.06
const PLAYER_PROJECTILE_COLOR := Color(1.0, 0.7, 0.2)
const ENEMY_PROJECTILE_COLOR := Color(1.0, 0.25, 0.25)

var projectiles: ProjectileField

var _tracer_from := PackedVector3Array()
var _tracer_to := PackedVector3Array()
var _tracer_color := PackedColorArray()
var _tracer_left := PackedFloat32Array()
var _spark_at := PackedVector3Array()
var _spark_color := PackedColorArray()
var _spark_left := PackedFloat32Array()
var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()
var _drew_last_frame: bool = false


func _ready() -> void:
	top_level = true
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	var instance := MeshInstance3D.new()
	instance.mesh = _mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 4096.0
	add_child(instance)


func _process(delta: float) -> void:
	_age_tracers(delta)
	_age_sparks(delta)
	var projectile_count := projectiles.count() if projectiles != null else 0
	var has_content := not _tracer_from.is_empty() or not _spark_at.is_empty() or projectile_count > 0
	if not has_content and not _drew_last_frame:
		return
	_redraw(projectile_count)
	_drew_last_frame = has_content


func tracer_count() -> int:
	return _tracer_from.size()


func spark_count() -> int:
	return _spark_at.size()


func add_tracer(from: Vector3, to: Vector3, color: Color) -> void:
	if _tracer_from.size() >= MAX_TRACERS:
		return
	_tracer_from.append(from)
	_tracer_to.append(to)
	_tracer_color.append(color)
	_tracer_left.append(TRACER_SECONDS)


func add_spark(point: Vector3, color: Color) -> void:
	if _spark_at.size() >= MAX_SPARKS:
		return
	_spark_at.append(point)
	_spark_color.append(color)
	_spark_left.append(SPARK_SECONDS)


func _age_tracers(delta: float) -> void:
	var index := _tracer_left.size() - 1
	while index >= 0:
		_tracer_left[index] -= delta
		if _tracer_left[index] <= 0.0:
			var last := _tracer_left.size() - 1
			_tracer_from[index] = _tracer_from[last]
			_tracer_to[index] = _tracer_to[last]
			_tracer_color[index] = _tracer_color[last]
			_tracer_left[index] = _tracer_left[last]
			_tracer_from.resize(last)
			_tracer_to.resize(last)
			_tracer_color.resize(last)
			_tracer_left.resize(last)
		index -= 1


func _age_sparks(delta: float) -> void:
	var index := _spark_left.size() - 1
	while index >= 0:
		_spark_left[index] -= delta
		if _spark_left[index] <= 0.0:
			var last := _spark_left.size() - 1
			_spark_at[index] = _spark_at[last]
			_spark_color[index] = _spark_color[last]
			_spark_left[index] = _spark_left[last]
			_spark_at.resize(last)
			_spark_color.resize(last)
			_spark_left.resize(last)
		index -= 1


func _redraw(projectile_count: int) -> void:
	_mesh.clear_surfaces()
	var vertex_total := (_tracer_from.size() + projectile_count) * 2 + _spark_at.size() * 6
	if vertex_total == 0:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES, _material)
	for index in _tracer_from.size():
		_line(_tracer_from[index], _tracer_to[index], _tracer_color[index])
	for index in _spark_at.size():
		_cross(_spark_at[index], _spark_color[index])
	for index in projectile_count:
		var head := projectiles.position_of(index)
		var tail := head - projectiles.heading_of(index) * PROJECTILE_TAIL
		var color := PLAYER_PROJECTILE_COLOR if projectiles.side_of(index) == ProjectileField.Side.PLAYER else ENEMY_PROJECTILE_COLOR
		_line(tail, head, color)
	_mesh.surface_end()


func _line(from: Vector3, to: Vector3, color: Color) -> void:
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(from)
	_mesh.surface_set_color(color)
	_mesh.surface_add_vertex(to)


func _cross(point: Vector3, color: Color) -> void:
	_line(point - Vector3.RIGHT * SPARK_SIZE, point + Vector3.RIGHT * SPARK_SIZE, color)
	_line(point - Vector3.UP * SPARK_SIZE, point + Vector3.UP * SPARK_SIZE, color)
	_line(point - Vector3.BACK * SPARK_SIZE, point + Vector3.BACK * SPARK_SIZE, color)
