extends GutTest
## Feet on a ball: planted on its surface and carried with it as it rolls, stepping back under the
## hips (one at a time) when they drift too far. Standing still they stay put; walking or jogging
## the ball they step; braced they stand wider; in the air they tuck and plant again on landing.

const DELTA := 1.0 / 60.0
const RADIUS := 1.9

var _raft: RaftFrame
var _walker: RaftWalker
var _feet: FootPlanner


func before_each() -> void:
	_raft = RaftFrame.new()
	_raft.radius = RADIUS
	add_child_autofree(_raft)
	_raft.set_physics_process(false)
	_raft.float_at(Vector3.ZERO)
	_walker = RaftWalker.new()
	add_child_autofree(_walker)
	_walker.set_physics_process(false)
	_walker.home_raft = _raft
	_walker.place_on(_raft, Vector3.UP, Vector3.FORWARD)
	_feet = FootPlanner.new()


func _tick(intent: Vector3 = Vector3.ZERO) -> void:
	_walker.walk(intent, DELTA)
	_raft.drift(DELTA)
	_feet.update(_walker, DELTA)


func _run(seconds: float, intent: Vector3 = Vector3.ZERO) -> void:
	for step in int(seconds / DELTA):
		_tick(intent)


func _never_both_lifted(seconds: float, intent: Vector3) -> bool:
	for step in int(seconds / DELTA):
		_tick(intent)
		if not _feet.is_planted(0) and not _feet.is_planted(1):
			return false
	return true


func test_standing_still_the_feet_stay_planted_on_the_surface_either_side() -> void:
	_run(0.5)
	var steps := _feet.steps_taken()
	_run(2.0)
	assert_eq(_feet.steps_taken(), steps, "no fidgeting")
	for index in 2:
		assert_almost_eq(_feet.foot_position(index).distance_to(_raft.center()), RADIUS, 0.02, "on the ball's surface")
	var across := (_feet.foot_position(1) - _feet.foot_position(0)).dot(_walker.right())
	assert_gt(across, 0.15, "left foot left, right foot right")


func test_walking_steps_one_foot_at_a_time_and_keeps_up() -> void:
	_run(0.3)
	assert_true(_never_both_lifted(0.8, Vector3(0.0, 0.0, -0.5)), "one foot always down")
	assert_gt(_feet.steps_taken(), 3, "it stepped as it walked")
	assert_false(_walker.is_in_water(), "still on the ball")
	for index in 2:
		assert_lt(_feet.foot_position(index).distance_to(_walker.global_position), 0.6, "feet keep up with the body")


func test_jogging_the_ball_the_feet_roll_back_and_step_forward() -> void:
	_walker.jog_mode = true
	_run(0.3)
	var steps := _feet.steps_taken()
	var body_before := _walker.global_position - _raft.center()
	assert_true(_never_both_lifted(2.0, Vector3(0.0, 0.0, -1.0)), "one foot always down")
	assert_gt(_raft.spin.length(), 0.3, "the ball is rolling")
	assert_gt(_feet.steps_taken() - steps, 4, "jogging on the spot")
	assert_lt((_walker.global_position - _raft.center()).angle_to(body_before), 0.3, "while the body stays on top")


func test_heels_locked_it_stands_wider() -> void:
	_run(0.5)
	var relaxed := _feet.stance_width(_walker)
	_walker.locks_heels = true
	_walker.jump()
	for step in int(2.0 / DELTA):
		_tick()
		if not _walker.airborne:
			break
	assert_true(_walker.heels_locked(), "heels locked in on landing")
	assert_gt(_feet.stance_width(_walker), relaxed * 1.3, "a wider stance, braced")


func test_in_the_air_the_feet_tuck_and_plant_again_on_landing() -> void:
	_run(0.3)
	_walker.jump()
	_feet.update(_walker, DELTA)
	assert_false(_feet.is_planted(0))
	var below_hips := (_walker.global_position - _feet.foot_position(0)).dot(_walker.up())
	assert_lt(below_hips, 0.0, "tucked up, not hanging below the body's base")
	for step in int(2.0 / DELTA):
		_tick()
		if not _walker.airborne:
			break
	assert_false(_walker.airborne, "landed")
	_feet.update(_walker, DELTA)
	assert_true(_feet.is_planted(0) and _feet.is_planted(1), "both feet down")
