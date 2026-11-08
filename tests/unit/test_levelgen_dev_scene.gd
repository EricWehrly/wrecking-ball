extends GutTest
## The dev scene builds a track, drops the real ball on it and reacts to its shortcut keys.

const DEV_SCENE := "res://scenes/dev/track_gen_dev.tscn"

var _dev: Node3D


func before_each() -> void:
	Gravity.reset()
	_dev = load(DEV_SCENE).instantiate()
	add_child_autofree(_dev)
	await get_tree().physics_frame


func after_each() -> void:
	TestInputDriver.release_all()


func _press(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	_dev._unhandled_key_input(event)


func test_scene_starts_with_a_track_and_a_ball_on_it() -> void:
	assert_eq(_dev.spec.layers.size(), 1)
	assert_not_null(_dev.ball)
	assert_true(_dev.ball.is_inside_tree())
	var spawn: Transform3D = _dev.assembly.spawn_transform(0)
	assert_lt(_dev.ball.global_position.distance_to(spawn.origin), 1.5, "ball starts at the spawn point")


func test_preset_keys_switch_the_track() -> void:
	_press(KEY_4)
	assert_eq(_dev.spec.layers[0].segments.back().kind, TrackSegmentSpec.BOWL)
	_press(KEY_5)
	assert_eq(_dev.spec.layers.size(), 2)


func test_new_seed_changes_the_spec() -> void:
	var before: int = _dev.spec.spec_hash()
	_press(KEY_N)
	assert_ne(_dev.spec.spec_hash(), before)


func test_add_layer_grows_the_spec_and_moves_the_ball_to_it() -> void:
	_press(KEY_L)
	assert_eq(_dev.spec.layers.size(), 2)
	var spawn: Transform3D = _dev.assembly.spawn_transform(1)
	assert_lt(_dev.ball.global_position.distance_to(spawn.origin), 1.5)


func test_respawn_stops_the_ball() -> void:
	_dev.ball.linear_velocity = Vector3(5, 0, 5)
	_press(KEY_B)
	assert_eq(_dev.ball.linear_velocity, Vector3.ZERO)


func test_ball_size_follows_the_spawn_layer_scale() -> void:
	_press(KEY_L)
	var shape := (_dev.ball.get_node("CollisionShape3D") as CollisionShape3D).shape as SphereShape3D
	assert_almost_eq(shape.radius, 0.5 * _dev.spec.layers[1].scale, 1e-4)


func test_rolling_input_reaches_the_ball_without_a_driver() -> void:
	_press(KEY_1)
	for i in 30:
		await get_tree().physics_frame
	TestInputDriver.key(KEY_W, true)
	for i in 60:
		await get_tree().physics_frame
	TestInputDriver.key(KEY_W, false)
	assert_gt(_dev.ball.linear_velocity.length(), 1.0)
