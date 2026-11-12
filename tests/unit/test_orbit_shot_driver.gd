extends GutTest
## The orbit shot's invariants (distance constant, yaw does not change height, pitch does not
## change yaw), driven through `OrbitShotDriver.step()` and read off the pcam it writes.

const RIG_SCENE := "res://scenes/camera/player_camera_rig.tscn"
const TICK := 1.0 / 60.0

var _world: Node3D


func before_each() -> void:
	Gravity.reset()
	_world = Node3D.new()
	add_child_autofree(_world)


func after_each() -> void:
	Gravity.reset()


func _setup() -> Dictionary:
	var body := OrbitTestTarget.new()
	_world.add_child(body)
	body.global_position = Vector3(0, 1, 0)
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	rig.orbit.drive_from_game_input = false
	rig.set_target(body)
	return {"body": body, "rig": rig, "orbit": rig.orbit, "shot": rig.orbit_shot}


func _settle(orbit: OrbitShotDriver, frames: int = 60) -> void:
	for i in range(frames):
		orbit.step(TICK)


func test_yaw_change_preserves_height() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var shot: PhantomCamera3D = s.shot
	_settle(orbit)
	var center := (s.body as OrbitTestTarget).global_position + Vector3(0, orbit.orbit_height, 0)
	var initial := shot.global_position.y - center.y
	for quarter in range(4):
		orbit.rotate_view(deg_to_rad(90), 0.0)
		_settle(orbit)
		assert_almost_eq(shot.global_position.y - center.y, initial, 0.01, "after %d quarter turns" % (quarter + 1))


func test_yaw_leaves_pitch_alone_and_pitch_leaves_yaw_alone() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var pitch := orbit.pitch
	orbit.rotate_view(deg_to_rad(90), 0.0)
	assert_almost_eq(orbit.pitch, pitch, 0.0001)
	var yaw := orbit.yaw
	orbit.rotate_view(0.0, deg_to_rad(20))
	assert_almost_eq(orbit.yaw, yaw, 0.0001)


func test_distance_to_the_orbit_center_is_constant_at_every_yaw() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var shot: PhantomCamera3D = s.shot
	_settle(orbit)
	var center := (s.body as OrbitTestTarget).global_position + Vector3(0, orbit.orbit_height, 0)
	for degrees in range(0, 360, 45):
		orbit.yaw = deg_to_rad(float(degrees))
		_settle(orbit)
		assert_almost_eq(shot.global_position.distance_to(center), orbit.follow_distance, 0.05, "yaw %d" % degrees)


func test_the_shot_looks_at_the_orbit_center() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var shot: PhantomCamera3D = s.shot
	orbit.yaw = deg_to_rad(33)
	_settle(orbit)
	var toward := (orbit.orbit_center() - shot.global_position).normalized()
	assert_gt((-shot.global_basis.z).dot(toward), 0.999)


func test_the_orbit_follows_a_moving_target() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var shot: PhantomCamera3D = s.shot
	_settle(orbit)
	var before := shot.global_position
	(s.body as OrbitTestTarget).global_position = Vector3(10, 1, 10)
	_settle(orbit, 120)
	assert_false(before.is_equal_approx(shot.global_position))
	assert_lt(shot.global_position.distance_to((s.body as OrbitTestTarget).global_position), orbit.follow_distance + orbit.orbit_height + 1.0)


func test_pitch_is_clamped_to_its_range() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	orbit.rotate_view(0.0, deg_to_rad(-500))
	assert_almost_eq(orbit.pitch, deg_to_rad(orbit.min_pitch_degrees), 0.0001)
	orbit.rotate_view(0.0, deg_to_rad(500))
	assert_almost_eq(orbit.pitch, deg_to_rad(orbit.max_pitch_degrees), 0.0001)


func test_default_position_is_behind_the_target_and_yaw_90_is_to_its_right() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var shot: PhantomCamera3D = s.shot
	var body: OrbitTestTarget = s.body
	_settle(orbit)
	var behind := shot.global_position - body.global_position
	assert_gt(behind.z, 0.0, "yaw 0 is behind (+Z)")
	assert_almost_eq(behind.x, 0.0, 0.5)
	orbit.yaw = deg_to_rad(90)
	_settle(orbit)
	var beside := shot.global_position - body.global_position
	assert_gt(beside.x, 0.0, "yaw 90 is to the right (+X)")
	assert_almost_eq(beside.z, 0.0, 0.5)


func test_mouse_right_turns_clockwise_and_mouse_down_looks_down() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	orbit.mouse_look_needs_capture = false
	var yaw := orbit.yaw
	var pitch := orbit.pitch
	orbit.apply_input(Vector2(10, 0), Vector2.ZERO, TICK)
	assert_lt(orbit.yaw, yaw)
	orbit.apply_input(Vector2(0, 10), Vector2.ZERO, TICK)
	assert_gt(orbit.pitch, pitch)
	assert_almost_eq(orbit.yaw - yaw, -deg_to_rad(10 * orbit.mouse_degrees_per_pixel), 0.0001)


func test_stick_deflection_turns_at_a_rate_not_a_distance() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var yaw := orbit.yaw
	orbit.apply_input(Vector2.ZERO, Vector2(1, 0), 0.5)
	assert_almost_eq(yaw - orbit.yaw, deg_to_rad(orbit.yaw_rate_degrees) * 0.5, 0.0001)


func test_a_free_mouse_does_not_turn_the_camera() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	orbit.mouse_look_needs_capture = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var yaw := orbit.yaw
	orbit.apply_input(Vector2(50, 50), Vector2.ZERO, TICK)
	assert_eq(orbit.yaw, yaw)


func test_the_target_is_handed_the_drive_basis_each_step() -> void:
	var s := _setup()
	var orbit: OrbitShotDriver = s.orbit
	var body: OrbitTestTarget = s.body
	orbit.yaw = deg_to_rad(90)
	_settle(orbit)
	var forward := body.camera_relative_input(Vector3(0, 0, -1))
	var away := (body.global_position - (s.shot as PhantomCamera3D).global_position)
	away.y = 0.0
	assert_gt(forward.dot(away.normalized()), 0.99, "forward is away from the camera")
