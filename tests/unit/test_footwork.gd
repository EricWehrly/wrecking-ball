extends GutTest
## Footwork rolls the ball: a raft's spin is real, the water grips it, riders are carried by it as
## far as their balance allows, and jogging on the spot spins it (as hard as their drive allows).

const DELTA := 1.0 / 60.0
const RADIUS := RaftSandbox.RAFT_RADIUS


func _raft(at: Vector3 = Vector3.ZERO) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = RADIUS
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func _rider(raft: RaftFrame, balance: float) -> RaftWalker:
	var walker := RaftWalker.new()
	walker.balance = balance
	add_child_autofree(walker)
	walker.place_on(raft, Vector3.UP, Vector3.FORWARD)
	return walker


func _run(raft: RaftFrame, walkers: Array, seconds: float, intent: Vector3 = Vector3.ZERO) -> void:
	for step in int(seconds / DELTA):
		raft.drift(DELTA)
		for walker: RaftWalker in walkers:
			walker.walk(intent, DELTA)


func test_a_spinning_ball_creeps_the_way_its_top_moves() -> void:
	var raft := _raft()
	raft.spin = raft.spin_for_travel(Vector3.RIGHT, 2.0)
	assert_gt(raft.top_velocity().dot(Vector3.RIGHT), 0.0, "its top moves right")
	_run(raft, [], 2.0)
	assert_gt(raft.center().x, 0.8, "and it travelled right on the water")


func test_a_shove_sets_the_ball_rolling() -> void:
	var raft := _raft()
	raft.push(Vector3(3.0, 0.0, 0.0))
	assert_gt(raft.top_velocity().dot(Vector3.RIGHT), 0.0, "rolling the way it was shoved")


func test_balance_decides_who_gets_rolled() -> void:
	var raft := _raft()
	var spectator_raft := _raft()
	spectator_raft.float_at(Vector3(20.0, 0.0, 0.0))
	var pro := _rider(raft, 0.9)
	var spectator := _rider(spectator_raft, 0.2)
	spectator.place_on(spectator_raft, Vector3(0.0, 1.0, 0.05), Vector3.FORWARD)
	raft.spin_drag = 0.0
	spectator_raft.spin_drag = 0.0
	for step in int(2.0 / DELTA):
		raft.spin = Vector3(0.0, 0.0, -1.0)
		spectator_raft.spin = Vector3(0.0, 0.0, -1.0)
		raft.drift(DELTA)
		spectator_raft.drift(DELTA)
		pro.walk(Vector3.ZERO, DELTA)
		spectator.walk(Vector3.ZERO, DELTA)
	assert_gt(pro.up().y, 0.97, "the pro jogs in place on top (up.y %.2f)" % pro.up().y)
	assert_lt(spectator.up().y, 0.4, "the spectator is rolled off the top (up.y %.2f)" % spectator.up().y)


func test_jogging_rolls_the_raft_where_the_stick_points_and_keeps_you_on_top() -> void:
	var raft := _raft()
	var hero := _rider(raft, 0.9)
	hero.jog_mode = true
	_run(raft, [hero], 4.0, Vector3(0.0, 0.0, -1.0))
	assert_lt(raft.center().z, -1.5, "the raft rolled forward (z %.2f)" % raft.center().z)
	assert_gt(hero.up().y, 0.85, "and she stayed up on top (up.y %.2f)" % hero.up().y)


func test_walking_moves_you_across_the_ball_instead() -> void:
	var raft := _raft()
	var hero := _rider(raft, 0.9)
	_run(raft, [hero], 1.0, Vector3(0.0, 0.0, -1.0))
	assert_lt(hero.up().y, 0.8, "walked down the front")
	assert_lt(absf(raft.center().z), 0.3, "without rolling the raft much")


func test_drive_sets_how_hard_footwork_spins_the_ball() -> void:
	var strong_raft := _raft()
	var weak_raft := _raft(Vector3(20.0, 0.0, 0.0))
	var strong := _rider(strong_raft, 0.9)
	var weak := _rider(weak_raft, 0.9)
	strong.drive = 0.9
	weak.drive = 0.3
	strong.jog_mode = true
	weak.jog_mode = true
	for step in 20:
		strong_raft.drift(DELTA)
		weak_raft.drift(DELTA)
		strong.walk(Vector3(0.0, 0.0, -1.0), DELTA)
		weak.walk(Vector3(0.0, 0.0, -1.0), DELTA)
	assert_gt(strong_raft.spin.length(), weak_raft.spin.length() * 2.0)


func test_letting_go_of_the_stick_while_jogging_brakes_the_ball() -> void:
	var raft := _raft()
	var hero := _rider(raft, 0.9)
	hero.jog_mode = true
	raft.spin = raft.spin_for_travel(Vector3.RIGHT, 2.0)
	raft.spin_drag = 0.0
	_run(raft, [hero], 1.5)
	assert_lt(raft.spin.length(), 0.05, "stopped jogging, stopped the ball")


func test_a_braced_rider_rides_out_a_blow_on_the_raft() -> void:
	var raft := _raft()
	var braced := _rider(raft, 0.9)
	var stepping := _rider(raft, 0.9)
	stepping.place_on(raft, Vector3(0.2, 1.0, 0.0), Vector3.FORWARD)
	braced.walk(Vector3.ZERO, DELTA)
	stepping.walk(Vector3(0.0, 0.0, -1.0), DELTA)
	assert_true(braced.is_braced())
	assert_false(stepping.is_braced())
	raft.take_blow(60.0, raft.center() + Vector3(0.0, 0.0, raft.radius))
	assert_gt(stepping.stagger(), braced.stagger() * 2.0, "the one on the move is thrown about more")
	assert_gt(braced.stagger(), 0.0, "though even braced you feel it")


func test_blows_chip_a_raft_down_but_not_away() -> void:
	var raft := _raft()
	var start := raft.radius
	raft.take_blow(80.0, raft.center() + Vector3.UP * raft.radius)
	assert_lt(raft.radius, start)
	for blow in 200:
		raft.take_blow(80.0, raft.center() + Vector3.UP * raft.radius)
	assert_eq(raft.radius, raft.min_radius, "never below its minimum")
