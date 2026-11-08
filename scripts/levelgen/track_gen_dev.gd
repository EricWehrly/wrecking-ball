extends Node3D
## Throwaway playground for the track generator: builds a preset from a seed, drops the real ball on it and chases it
## with a plain Camera3D. The ball is driven by its normal input actions (WASD), so nothing in the ball or the control
## code is touched; this script only polls raw keys for its own shortcuts.

const BALL_SCENE := preload("res://scenes/ball/ball.tscn")
const CHASE_DISTANCE := 9.0
const CHASE_HEIGHT := 4.5
const CHASE_TURN_RATE := 2.5
const MANUAL_TURN_RATE := 1.8
const MIN_CHASE_SPEED := 2.0
const FALL_LIMIT := 60.0
const BALL_SCALE_STEP := 1.25
const MIN_BALL_SCALE := 0.4
const MAX_BALL_SCALE := 4.0
const PRESET_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]

var spec: TrackSpec
var assembly: TrackAssembly
var ball: Ball

var _preset: StringName = TrackGenerator.GENTLE_ROAD
var _rng_seed: int = 1
var _ball_scale: float = 1.0
var _spawn_layer: int = 0
var _size_ball_to_layer: bool = true
var _chase_yaw: float = 0.0
var _manual_yaw: float = 0.0
var _lowest_point: float = 0.0
var _ball_diameter: float = 1.0

@onready var _holder: Node3D = $TrackHolder
@onready var _camera: Camera3D = $Camera
@onready var _info: DevReadout = $Hud/Info


func _ready() -> void:
	$Sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	ball = BALL_SCENE.instantiate()
	add_child(ball)
	build_track()


func build_track() -> void:
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	spec = TrackGenerator.preset(_preset, _rng_seed, _ball_scale)
	_mount_assembly()


func add_layer() -> void:
	TrackGenerator.add_next_layer(spec)
	_spawn_layer = spec.layers.size() - 1
	for child in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	_mount_assembly()


func respawn_ball() -> void:
	_spawn_layer = clampi(_spawn_layer, 0, assembly.layer_count() - 1)
	var spawn := assembly.spawn_transform(_spawn_layer)
	_fit_ball(spec.layers[_spawn_layer].scale if _size_ball_to_layer else 1.0)
	ball.global_transform = Transform3D(Basis.IDENTITY, spawn.origin)
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.sleeping = false
	GameManager.set_spawn_position(spawn.origin)
	GameManager.set_checkpoint(spawn.origin)
	var heading := -spawn.basis.z
	_chase_yaw = atan2(heading.x, -heading.z)
	_manual_yaw = 0.0


func _mount_assembly() -> void:
	assembly = TrackAssembly.build(spec)
	_holder.add_child(assembly.root)
	_lowest_point = 0.0
	for path in assembly.paths:
		for position in path.positions:
			_lowest_point = minf(_lowest_point, position.y)
	respawn_ball()


## The sphere shape is the only thing resized: Jolt ignores node scale on bodies.
func _fit_ball(diameter_scale: float) -> void:
	_ball_diameter = diameter_scale
	var sphere := SphereShape3D.new()
	sphere.radius = 0.5 * diameter_scale
	(ball.get_node("CollisionShape3D") as CollisionShape3D).shape = sphere
	(ball.get_node("MeshInstance3D") as MeshInstance3D).scale = Vector3.ONE * diameter_scale
	ball.ground_ray.target_position = Vector3(0.0, -0.6 * diameter_scale, 0.0)


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var preset_slot := PRESET_KEYS.find(key_event.physical_keycode)
	if preset_slot >= 0:
		_preset = TrackGenerator.PRESETS[preset_slot]
		_spawn_layer = 0
		build_track()
		return
	match key_event.physical_keycode:
		KEY_N:
			_rng_seed = randi_range(1, 99999)
			_spawn_layer = 0
			build_track()
		KEY_L:
			add_layer()
		KEY_B:
			respawn_ball()
		KEY_BRACKETLEFT:
			_spawn_layer = maxi(_spawn_layer - 1, 0)
			respawn_ball()
		KEY_BRACKETRIGHT:
			_spawn_layer = mini(_spawn_layer + 1, assembly.layer_count() - 1)
			respawn_ball()
		KEY_BACKSLASH:
			_size_ball_to_layer = not _size_ball_to_layer
			respawn_ball()
		KEY_MINUS:
			_set_ball_scale(_ball_scale / BALL_SCALE_STEP)
		KEY_EQUAL:
			_set_ball_scale(_ball_scale * BALL_SCALE_STEP)


func _set_ball_scale(value: float) -> void:
	_ball_scale = clampf(value, MIN_BALL_SCALE, MAX_BALL_SCALE)
	_spawn_layer = 0
	build_track()


func _physics_process(delta: float) -> void:
	if ball.global_position.y < _lowest_point - FALL_LIMIT:
		respawn_ball()
	_manual_yaw += _manual_turn_input() * MANUAL_TURN_RATE * delta
	_follow_ball(delta)
	ball.set_camera_basis(_camera.global_basis)
	_update_info()


func _manual_turn_input() -> float:
	var turn := 0.0
	if Input.is_physical_key_pressed(KEY_E):
		turn += 1.0
	if Input.is_physical_key_pressed(KEY_Q):
		turn -= 1.0
	return turn


func _follow_ball(delta: float) -> void:
	var horizontal := Vector3(ball.linear_velocity.x, 0.0, ball.linear_velocity.z)
	if horizontal.length() > MIN_CHASE_SPEED:
		var wanted := atan2(horizontal.x, -horizontal.z)
		_chase_yaw = lerp_angle(_chase_yaw, wanted, 1.0 - exp(-CHASE_TURN_RATE * delta))
	var yaw := _chase_yaw + _manual_yaw
	var behind := Vector3(-sin(yaw), 0.0, cos(yaw))
	var target := ball.global_position
	var wanted_position := target + behind * CHASE_DISTANCE * _ball_diameter + Vector3.UP * CHASE_HEIGHT * _ball_diameter
	_camera.global_position = _camera.global_position.lerp(wanted_position, 1.0 - exp(-6.0 * delta))
	_camera.look_at(target + Vector3.UP * _ball_diameter, Vector3.UP)


func _update_info() -> void:
	var layer_scale := spec.layers[_spawn_layer].scale
	_info.text = "\n".join([
		"preset %s   seed %d   layers %d   ball_scale %.2f   spawn layer %d (x%.2f)" % [_preset, _rng_seed, spec.layers.size(), _ball_scale, _spawn_layer, layer_scale],
		"speed %.1f   triangles %d   ball sized to layer: %s" % [ball.linear_velocity.length(), assembly.total_triangle_count(), _size_ball_to_layer],
		"WASD roll  Shift brake  R reset  Q/E turn camera  Home hub",
		"1-5 presets  N new seed  L add layer  B respawn  [ ] spawn layer  - = ball scale  \\ size ball to layer",
	])
