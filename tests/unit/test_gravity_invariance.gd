extends GutTest
## Rotating the whole world and the player's gravity together must not change what happens to the ball.

const BALL_SCENE := "res://scenes/ball/ball.tscn"
const GROUND_SCENE := "res://scenes/environment/ground.tscn"
const GRAVITY_STRENGTH := 20.0
const DRIVE_FRAMES := 300

var _world: Node3D
var _ground: Node
var _original_scheme: ControlScheme


func before_each() -> void:
	_original_scheme = InputManager.current_scheme
	InputManager.current_scheme = _original_scheme.duplicate_scheme()
	Gravity.reset()


func after_each() -> void:
	TestInputDriver.release_all()
	InputManager.current_scheme = _original_scheme
	Gravity.reset()


func _orientations() -> Array[Basis]:
	return [
		Basis.IDENTITY,
		Basis(Vector3.RIGHT, deg_to_rad(90.0)),
		Basis(Vector3.FORWARD, deg_to_rad(90.0)),
		Basis(Vector3.RIGHT, deg_to_rad(180.0)),
		Basis(Vector3(1, 1, 1).normalized(), deg_to_rad(120.0)),
	]


func _build_world(orientation: Basis) -> void:
	_world = Node3D.new()
	_world.transform = Transform3D(orientation, Vector3.ZERO)
	add_child_autofree(_world)
	_ground = load(GROUND_SCENE).instantiate()
	_world.add_child(_ground)


func _add_ball(orientation: Basis, local_position: Vector3) -> Ball:
	var ball: Ball = load(BALL_SCENE).instantiate()
	_world.add_child(ball)
	ball.global_position = _world.to_global(local_position)
	ball.set_camera_basis(orientation)
	var frame := GravityFrame.new(orientation * Vector3.DOWN, GRAVITY_STRENGTH)
	ball.set_gravity_override(frame, 0.0)
	ball.gravity_state.snap(ball.global_position)
	return ball


func _local(ball: Ball) -> Vector3:
	return _world.to_local(ball.global_position)


func _free_world() -> void:
	_world.queue_free()
	await get_tree().physics_frame


func test_ball_rests_on_the_floor_and_sleeps_in_any_orientation() -> void:
	for orientation in _orientations():
		_build_world(orientation)
		var ball := _add_ball(orientation, Vector3(0, 0.6, 0))
		for i in range(120):
			await get_tree().physics_frame
		var resting := _local(ball)
		assert_between(resting.y, 0.45, 0.55, "rests on the floor for %s" % str(orientation))
		assert_lt(Vector2(resting.x, resting.z).length(), 0.05, "does not creep for %s" % str(orientation))
		assert_true(ball.sleeping, "goes to sleep for %s" % str(orientation))
		await _free_world()


func test_driving_forward_goes_the_same_distance_in_any_orientation() -> void:
	var reference := 0.0
	TestInputDriver.key(KEY_W, true)
	await get_tree().process_frame
	await get_tree().process_frame
	for orientation in _orientations():
		_build_world(orientation)
		var ball := _add_ball(orientation, Vector3(0, 0.6, 0))
		for i in range(90):
			await get_tree().physics_frame
		var travelled := -_local(ball).z
		if reference == 0.0:
			reference = travelled
			assert_gt(reference, 1.0, "baseline actually moves")
		assert_almost_eq(travelled, reference, reference * 0.05, "forward distance for %s" % str(orientation))
		assert_lt(absf(_local(ball).x), 0.2, "stays on its line for %s" % str(orientation))
		await _free_world()


func test_changing_gravity_wakes_a_sleeping_ball() -> void:
	for orientation in _orientations():
		_build_world(orientation)
		var ball := _add_ball(orientation, Vector3(0, 0.6, 0))
		for i in range(90):
			await get_tree().physics_frame
		assert_true(ball.sleeping, "asleep before the change for %s" % str(orientation))
		var sideways := GravityFrame.new(orientation * Vector3.RIGHT, GRAVITY_STRENGTH)
		ball.set_gravity_override(sideways, 0.0)
		for i in range(40):
			await get_tree().physics_frame
		assert_gt(_local(ball).x, 0.5, "rolls toward the new down for %s" % str(orientation))
		await _free_world()


func test_removing_the_floor_wakes_a_sleeping_ball() -> void:
	for orientation in _orientations():
		_build_world(orientation)
		var ball := _add_ball(orientation, Vector3(0, 0.6, 0))
		for i in range(90):
			await get_tree().physics_frame
		assert_true(ball.sleeping, "asleep before the floor goes for %s" % str(orientation))
		_ground.queue_free()
		for i in range(30):
			await get_tree().physics_frame
		assert_false(ball.sleeping, "wakes for %s" % str(orientation))
		assert_lt(_local(ball).y, 0.0, "falls for %s" % str(orientation))
		await _free_world()


func test_transition_turns_gravity_gradually() -> void:
	_build_world(Basis.IDENTITY)
	var ball := _add_ball(Basis.IDENTITY, Vector3(0, 3, 0))
	ball.set_gravity_override(GravityFrame.new(Vector3.RIGHT, GRAVITY_STRENGTH), 1.0)
	for i in range(15):
		await get_tree().physics_frame
	var halfway := ball.gravity_frame().down.angle_to(Vector3.DOWN)
	assert_between(rad_to_deg(halfway), 35.0, 55.0, "a 90 degree turn at 1 s per 180 is halfway after a quarter second")
	for i in range(60):
		await get_tree().physics_frame
	assert_true(ball.gravity_frame().is_equal_approx(GravityFrame.new(Vector3.RIGHT, GRAVITY_STRENGTH)))
