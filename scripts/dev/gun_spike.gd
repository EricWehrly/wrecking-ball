extends Node3D
## Dev scene for the gun seam (docs/GUN_SPIKE.md). Roll with the normal controls; free guns lying around are pulled in
## when the ball gets close. Keys: 1-4 attach mode, G drop a gun ahead, F add 25 spread guns, I add an interior gun,
## X knock off a random gun, C clear. The camera is a throwaway follow camera, not the game camera.

const SCATTER_COUNT := 24
const SCATTER_RADIUS := 6.0

@onready var _ball: Ball = $GunBall
@onready var _rig: GunRig = $GunBall/GunRig
@onready var _camera: Camera3D = $Camera3D
@onready var _readout: DevReadout = $Hud/Readout

var _attach_events: int = 0
var _detach_events: int = 0


func _ready() -> void:
	EventBus.subscribe(GunAttached, _on_gun_attached)
	EventBus.subscribe(GunDetached, _on_gun_detached)
	_scatter_free_guns()


func _exit_tree() -> void:
	EventBus.unsubscribe(GunAttached, _on_gun_attached)
	EventBus.unsubscribe(GunDetached, _on_gun_detached)


func _process(_delta: float) -> void:
	var radius := _rig.outer_radius()
	var offset := Vector3(0, 2.0 + radius * 2.0, 4.0 + radius * 3.0)
	_camera.global_position = _camera.global_position.lerp(_ball.global_position + offset, 0.1)
	_camera.look_at(_ball.global_position, Vector3.UP)
	_ball.set_camera_basis(_camera.global_basis)
	_readout.text = _status_text()


func _unhandled_key_input(event: InputEvent) -> void:
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	match key_event.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			_rig.set_mode(key_event.keycode - KEY_1)
		KEY_G:
			_drop_gun_ahead()
		KEY_F:
			_rig.fill_evenly(25)
		KEY_I:
			_add_interior_gun()
		KEY_X:
			_knock_off_random_gun()
		KEY_C:
			_rig.clear_guns()


func _status_text() -> String:
	var gun_load := _rig.current_load
	return "mode %s | surface %d interior %d | radius %.2f m mass %.1f kg density %.2f | attach events %d detach events %d | Home hub" % [
		GunRig.Mode.keys()[_rig.mode], gun_load.surface_count, gun_load.interior_count,
		gun_load.radius, gun_load.mass, gun_load.density, _attach_events, _detach_events,
	]


func _scatter_free_guns() -> void:
	for index in SCATTER_COUNT:
		var angle := TAU * index / SCATTER_COUNT
		var gun := Gun.new()
		add_child(gun)
		gun.global_position = Vector3(cos(angle), 0.15, sin(angle)) * SCATTER_RADIUS + Vector3(0, 0, -SCATTER_RADIUS)


func _drop_gun_ahead() -> void:
	var gun := Gun.new()
	add_child(gun)
	var forward := -_camera.global_basis.z
	forward.y = 0.0
	gun.global_position = _ball.global_position + forward.normalized() * (_rig.outer_radius() + 1.0)


func _add_interior_gun() -> void:
	var gun := Gun.new()
	add_child(gun)
	_rig.attach_interior(gun)


func _knock_off_random_gun() -> void:
	var guns := _rig.attached_guns()
	if not guns.is_empty():
		_rig.detach(guns.pick_random())


func _on_gun_attached(_event: GunAttached) -> void:
	_attach_events += 1


func _on_gun_detached(_event: GunDetached) -> void:
	_detach_events += 1
