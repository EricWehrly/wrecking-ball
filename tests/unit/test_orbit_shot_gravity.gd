extends GutTest
## The orbit shot follows the target's gravity frame: it stays above the target along up, never
## rolls, and hands the target a drive basis that agrees with what the player sees. Also the
## camera half of the "dimension slide": gravity (and so the world) turns 90 degrees and the view
## re-orients without a pop.

const RIG_SCENE := "res://scenes/camera/player_camera_rig.tscn"
const GRAVITY_STRENGTH := 20.0
const TICK := 1.0 / 60.0

var _world: Node3D


func before_each() -> void:
	Gravity.reset()
	_world = Node3D.new()
	add_child_autofree(_world)


func after_each() -> void:
	Gravity.reset()


func _orientations() -> Array[Vector3]:
	return [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, Vector3(1, -1, 0.5).normalized()]


func _setup(down: Vector3) -> Dictionary:
	var body := OrbitTestTarget.new()
	_world.add_child(body)
	body.global_position = Vector3(3, 2, -4)
	body.set_gravity_override(GravityFrame.new(down, GRAVITY_STRENGTH), 0.0)
	body.gravity_state.snap(body.global_position)
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	rig.orbit.drive_from_game_input = false
	rig.set_target(body)
	return {"body": body, "rig": rig, "orbit": rig.orbit, "shot": rig.orbit_shot}


func _settle(orbit: OrbitShotDriver, frames: int = 60) -> void:
	for i in range(frames):
		orbit.step(TICK)


func test_the_shot_sits_above_the_target_along_up_at_the_orbit_distance() -> void:
	for down in _orientations():
		var s := _setup(down)
		var orbit: OrbitShotDriver = s.orbit
		var shot: PhantomCamera3D = s.shot
		_settle(orbit)
		var up := -down
		var offset := shot.global_position - ((s.body as OrbitTestTarget).global_position + up * orbit.orbit_height)
		assert_almost_eq(offset.length(), orbit.follow_distance, 0.05, "distance for down=%s" % str(down))
		assert_almost_eq(offset.dot(up), orbit.follow_distance * sin(orbit.pitch), 0.05, "height along up for down=%s" % str(down))
		assert_gt(shot.global_basis.y.dot(up), 0.5, "not rolled for down=%s" % str(down))
		(s.body as OrbitTestTarget).queue_free()
		(s.rig as Node).queue_free()


func test_yaw_keeps_the_height_along_up() -> void:
	for down in _orientations():
		var s := _setup(down)
		var orbit: OrbitShotDriver = s.orbit
		var up := -down
		var heights: Array[float] = []
		for degrees in [0, 90, 180, 270]:
			orbit.yaw = deg_to_rad(float(degrees))
			_settle(orbit)
			heights.append(((s.shot as PhantomCamera3D).global_position - (s.body as OrbitTestTarget).global_position).dot(up))
		for height in heights:
			assert_almost_eq(height, heights[0], 0.02, "height along up for down=%s" % str(down))
		(s.body as OrbitTestTarget).queue_free()
		(s.rig as Node).queue_free()


func test_forward_drive_points_away_from_the_camera() -> void:
	for down in _orientations():
		var s := _setup(down)
		var orbit: OrbitShotDriver = s.orbit
		var body: OrbitTestTarget = s.body
		for degrees in [0, 90, 200]:
			orbit.yaw = deg_to_rad(float(degrees))
			_settle(orbit)
			var away := body.gravity_frame().horizontal(body.global_position - (s.shot as PhantomCamera3D).global_position).normalized()
			var forward := body.camera_relative_input(Vector3(0, 0, -1))
			assert_gt(forward.dot(away), 0.99, "forward is away from the camera for down=%s yaw=%d" % [str(down), degrees])
			var right := body.camera_relative_input(Vector3(1, 0, 0))
			assert_almost_eq(right.dot(away), 0.0, 0.02, "right is sideways for down=%s yaw=%d" % [str(down), degrees])
		body.queue_free()
		(s.rig as Node).queue_free()


func test_a_target_without_a_gravity_frame_keeps_world_up() -> void:
	var target := Node3D.new()
	_world.add_child(target)
	var rig: PlayerCameraRig = load(RIG_SCENE).instantiate()
	_world.add_child(rig)
	rig.orbit.drive_from_game_input = false
	rig.set_target(target)
	_settle(rig.orbit)
	assert_gt(rig.orbit_shot.global_position.y, target.global_position.y)
	assert_gt(rig.orbit_shot.global_basis.y.dot(Vector3.UP), 0.5, "stays upright")


func test_a_gravity_flip_turns_the_view_smoothly() -> void:
	var s := _setup(Vector3.DOWN)
	var body: OrbitTestTarget = s.body
	var shot: PhantomCamera3D = s.shot
	_settle(s.orbit)
	body.set_gravity_override(GravityFrame.new(Vector3.UP, GRAVITY_STRENGTH), 1.0)
	var previous_look := -shot.global_basis.z
	var worst_step := 0.0
	for i in range(90):
		await get_tree().physics_frame
		var look := -shot.global_basis.z
		worst_step = maxf(worst_step, rad_to_deg(previous_look.angle_to(look)))
		previous_look = look
	assert_lt(worst_step, 10.0, "no frame of the flip turns the view by more than 10 degrees")
	assert_gt(shot.global_basis.y.dot(Vector3.DOWN), 0.5, "ends upright relative to the new gravity")


func test_a_dimension_slide_turns_the_view_ninety_degrees_without_a_pop() -> void:
	var s := _setup(Vector3.DOWN)
	var body: OrbitTestTarget = s.body
	var shot: PhantomCamera3D = s.shot
	var orbit: OrbitShotDriver = s.orbit
	_settle(orbit)
	var start_up := shot.global_basis.y
	body.set_gravity_override(GravityFrame.new(Vector3.RIGHT, GRAVITY_STRENGTH), 0.8)
	var previous_basis := shot.global_basis
	var worst_step := 0.0
	var worst_distance_error := 0.0
	for i in range(90):
		await get_tree().physics_frame
		worst_step = maxf(worst_step, rad_to_deg(Quaternion(previous_basis).angle_to(Quaternion(shot.global_basis))))
		previous_basis = shot.global_basis
		worst_distance_error = maxf(worst_distance_error, absf(shot.global_position.distance_to(orbit.orbit_center()) - orbit.follow_distance))
	assert_lt(worst_step, 6.0, "the shot never turns more than 6 degrees in a tick")
	assert_almost_eq(rad_to_deg(start_up.angle_to(shot.global_basis.y)), 90.0, 15.0, "the shot's up turned with gravity")
	assert_gt(shot.global_basis.y.dot(Vector3.LEFT), 0.5, "up is now away from the new down")
	assert_lt(worst_distance_error, 0.05, "the orbit radius holds through the slide")
	var away := body.gravity_frame().horizontal(body.global_position - shot.global_position).normalized()
	assert_gt(body.camera_relative_input(Vector3(0, 0, -1)).dot(away), 0.99, "forward still points away from the camera")
