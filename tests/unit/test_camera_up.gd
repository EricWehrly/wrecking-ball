extends GutTest
## The camera orbits about the walker's camera up: the ball's radial up near the top, but never
## tilted past `RaftWalker.CAMERA_MAX_TILT` from the sky, and the sky itself while flying or in the
## water. It eases between them, so it never rolls over or pops.

const DELTA := 1.0 / 60.0


func _walker_on(direction: Vector3) -> RaftWalker:
	var raft := RaftFrame.new()
	raft.radius = 1.9
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(Vector3.ZERO)
	var walker := RaftWalker.new()
	add_child_autofree(walker)
	walker.set_physics_process(false)
	walker.place_on(raft, direction, Vector3.FORWARD)
	return walker


func _settle(walker: RaftWalker, seconds: float) -> void:
	for step in int(seconds / DELTA):
		walker.update_camera_up(DELTA)


func test_on_the_top_it_follows_the_ball() -> void:
	var walker := _walker_on(Vector3(0.2, 1.0, 0.0))
	_settle(walker, 2.0)
	assert_almost_eq(walker.gravity_frame().up(), walker.up(), Vector3.ONE * 0.01)


func test_out_on_the_shoulder_it_tilts_only_so_far() -> void:
	var walker := _walker_on(Vector3(1.0, 0.3, 0.0))
	_settle(walker, 2.0)
	var tilt := walker.gravity_frame().up().angle_to(Vector3.UP)
	assert_almost_eq(tilt, RaftWalker.CAMERA_MAX_TILT, 0.02, "leaning with the ball, but not over")
	assert_gt(walker.gravity_frame().up().x, 0.0, "the way the ball leans")


func test_flying_or_in_the_water_it_stays_upright() -> void:
	var walker := _walker_on(Vector3(1.0, 0.3, 0.0))
	_settle(walker, 2.0)
	walker.airborne = true
	walker.global_position = Vector3(1.0, -4.0, 0.0)
	assert_lt(walker.up().y, 0.0, "the ball's up points down under it")
	walker.update_camera_up(DELTA)
	var one_tick := walker.gravity_frame().up()
	assert_lt(one_tick.angle_to(Vector3.UP), RaftWalker.CAMERA_MAX_TILT, "no pop in one tick")
	assert_gt(one_tick.angle_to(Vector3.UP), 0.05, "it eases")
	_settle(walker, 1.0)
	assert_gt(walker.gravity_frame().up().y, 0.99, "sky up while flying")
