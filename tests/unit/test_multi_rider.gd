extends GutTest
## Several climbers on one ball: every rider's footwork counts (opposite drives fight, the owner's
## +25% wins a stalemate), a rider's weight off the top tips the ball toward him, and a rider who
## is "off" (walking, not rolling) on a shared ball is carried further and shoved harder.

const DELTA := 1.0 / 60.0
const RADIUS := 1.9


func _raft() -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = RADIUS
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(Vector3.ZERO)
	return raft


func _walker(raft: RaftFrame, direction: Vector3) -> RaftWalker:
	var walker := RaftWalker.new()
	add_child_autofree(walker)
	walker.set_physics_process(false)
	walker.place_on(raft, direction, Vector3.FORWARD)
	return walker


func _brute(raft: RaftFrame, direction: Vector3) -> RaftEnemy:
	var brute := RaftEnemy.new()
	brute.setup(EnemyArchetypes.brute(), null, null, 1)
	add_child_autofree(brute)
	brute.set_physics_process(false)
	brute.place_on(raft, direction, Vector3.FORWARD)
	return brute


func _tug(raft: RaftFrame, east: RaftWalker, west: RaftWalker, seconds: float) -> void:
	for step in int(seconds / DELTA):
		east.drive_raft(Vector3.RIGHT, 2.0, DELTA)
		west.drive_raft(Vector3.LEFT, 2.0, DELTA)
		raft.drift(DELTA)


func test_two_riders_rolling_opposite_ways_cancel_out() -> void:
	var raft := _raft()
	var east := _walker(raft, Vector3(0.1, 1.0, 0.0))
	var west := _walker(raft, Vector3(-0.1, 1.0, 0.0))
	_tug(raft, east, west, 1.5)
	assert_lt(raft.spin.length(), 0.05, "equal footwork both ways: the ball hardly turns")
	assert_lt(absf(raft.center().x), 0.05, "and goes nowhere")


func test_the_order_riders_drive_in_does_not_matter() -> void:
	var first := _raft()
	var second := _raft()
	var a_east := _walker(first, Vector3.UP)
	var a_west := _walker(first, Vector3.UP)
	var b_east := _walker(second, Vector3.UP)
	var b_west := _walker(second, Vector3.UP)
	a_east.drive_raft(Vector3.RIGHT, 2.0, DELTA)
	a_west.drive_raft(Vector3.LEFT, 2.0, DELTA)
	b_west.drive_raft(Vector3.LEFT, 2.0, DELTA)
	b_east.drive_raft(Vector3.RIGHT, 2.0, DELTA)
	assert_almost_eq(first.spin, second.spin, Vector3.ONE * 1e-5)


func test_the_owner_wins_a_stalemate() -> void:
	var raft := _raft()
	var owner := _walker(raft, Vector3(0.1, 1.0, 0.0))
	owner.home_raft = raft
	var boarder := _walker(raft, Vector3(-0.1, 1.0, 0.0))
	_tug(raft, owner, boarder, 3.0)
	assert_gt(raft.center().x, 0.1, "his own ball goes his way")


func test_a_heavy_rider_on_the_shoulder_tips_the_ball_toward_him() -> void:
	var raft := _raft()
	var brute := _brute(raft, Vector3(0.8, 0.8, 0.0))
	for step in int(2.0 / DELTA):
		raft.drift(DELTA)
	assert_gt(raft.top_velocity().x, 0.05, "the top rolls toward his side")
	assert_gt(raft.center().x, 0.05, "and the ball creeps that way")
	var light_raft := _raft()
	light_raft.float_at(Vector3(20.0, 0.0, 0.0))
	_walker(light_raft, Vector3(0.8, 0.8, 0.0))
	for step in int(2.0 / DELTA):
		light_raft.drift(DELTA)
	assert_gt(raft.top_velocity().x, light_raft.top_velocity().x * 1.5, "a heavier rider tips it more (brute %.2f, hero %.2f)" % [raft.top_velocity().x, light_raft.top_velocity().x])
	assert_true(is_instance_valid(brute))


func test_a_rider_on_his_own_ball_barely_tips_it() -> void:
	var home_ball := _raft()
	var owner := _brute(home_ball, Vector3(0.8, 0.8, 0.0))
	owner.home_raft = home_ball
	var boarded := _raft()
	boarded.float_at(Vector3(20.0, 0.0, 0.0))
	_brute(boarded, Vector3(0.8, 0.8, 0.0))
	for step in int(2.0 / DELTA):
		home_ball.drift(DELTA)
		boarded.drift(DELTA)
	assert_lt(home_ball.top_velocity().x, boarded.top_velocity().x * 0.4, "he counter-steps on his own ball; a boarder drags it over")


func test_a_rider_on_top_does_not_tip_it() -> void:
	var raft := _raft()
	_brute(raft, Vector3.UP)
	for step in int(2.0 / DELTA):
		raft.drift(DELTA)
	assert_lt(raft.spin.length(), 0.01)


func test_off_on_a_shared_ball_is_carried_further_and_shoved_harder() -> void:
	var raft := _raft()
	var alone := _walker(raft, Vector3.UP)
	var alone_share := alone.roll_carry_share()
	assert_false(alone.is_off_a_shared_ball(), "alone on a ball is nobody else's ball to be off")
	var other := _walker(raft, Vector3(0.3, 1.0, 0.0))
	assert_true(alone.is_off_a_shared_ball())
	assert_gt(alone.roll_carry_share(), alone_share * 1.5, "walking, not rolling, on a shared ball: the others' roll takes you")
	alone.drive_raft(Vector3.RIGHT, 0.0, DELTA)
	assert_false(alone.is_off_a_shared_ball(), "rolling it, you're on")
	assert_lt(alone.roll_carry_share(), alone_share, "and steadier")
	var off_raft := _raft()
	off_raft.float_at(Vector3(20.0, 0.0, 0.0))
	var off := _walker(off_raft, Vector3.UP)
	_walker(off_raft, Vector3(0.3, 1.0, 0.0))
	var lone_raft := _raft()
	lone_raft.float_at(Vector3(-20.0, 0.0, 0.0))
	var lone := _walker(lone_raft, Vector3.UP)
	off.take_hit(Vector3.RIGHT * 2.0, off.global_position + Vector3.UP)
	lone.take_hit(Vector3.RIGHT * 2.0, lone.global_position + Vector3.UP)
	assert_gt(off.stagger(), lone.stagger() * 1.2, "a blow staggers you more while you're off")
	assert_true(is_instance_valid(other))
