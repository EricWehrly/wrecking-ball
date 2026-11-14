extends GutTest
## A landing sinks a ball and buoyancy springs it back; heavier landers sink it further, heavier
## riders ride the jolt out better. Home advantage is +25%. Striking while jogging is lighter and
## pushes back on the striker more.

const DELTA := 1.0 / 60.0
const RADIUS := 1.5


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
	walker.place_on(raft, direction, Vector3.FORWARD)
	return walker


func _lowest_bob_after_landing(raft: RaftFrame, lander_mass_scale: float) -> float:
	var lander := RaftEnemy.new()
	var archetype := EnemyArchetypes.thug().duplicate()
	archetype.mass *= lander_mass_scale
	lander.setup(archetype, raft, null, 1)
	add_child_autofree(lander)
	lander.set_physics_process(false)
	raft.take_landing(lander, lander.mass() * 5.0, raft.center() + Vector3.UP * RADIUS)
	var lowest := 0.0
	for step in 60:
		raft.drift(DELTA)
		lowest = minf(lowest, raft.bob)
	return lowest


func test_a_landing_sinks_the_ball_and_it_springs_back() -> void:
	var raft := _raft()
	var rest := raft.center().y
	var lowest := _lowest_bob_after_landing(raft, 1.0)
	assert_lt(lowest, -0.03, "it went down")
	for step in 120:
		raft.drift(DELTA)
	assert_almost_eq(raft.center().y, rest, 0.01, "and floated back up")


func test_a_heavier_lander_sinks_it_further() -> void:
	var light := _lowest_bob_after_landing(_raft(), 1.0)
	var heavy := _lowest_bob_after_landing(_raft(), 3.0)
	assert_lt(heavy, light * 2.0, "three times the mass, well over twice the sink")


func test_a_heavier_rider_rides_out_a_landing_better() -> void:
	var raft := _raft()
	var light := _walker(raft, Vector3(0.3, 1.0, 0.0))
	var heavy := RaftEnemy.new()
	heavy.setup(EnemyArchetypes.brute(), raft, null, 2)
	add_child_autofree(heavy)
	heavy.set_physics_process(false)
	heavy.place_on(raft, Vector3(-0.3, 1.0, 0.0), Vector3.FORWARD)
	raft.take_landing(null, 12.0, raft.center() + Vector3(0.0, RADIUS, 0.4))
	assert_gt(light.stagger() * light.walk_speed, heavy.stagger() * heavy.walk_speed * 1.5, "the light rider is thrown about more (slide speed)")


func test_home_advantage_is_a_quarter() -> void:
	assert_almost_eq(RaftWalker.HOME_ADVANTAGE, 1.25, 1e-4)
	var raft := _raft()
	var away := _raft()
	var owner := _walker(raft, Vector3.UP)
	owner.home_raft = raft
	var guest := _walker(away, Vector3.UP)
	guest.home_raft = raft
	owner.drive_raft(Vector3.RIGHT, 2.0, DELTA)
	guest.drive_raft(Vector3.RIGHT, 2.0, DELTA)
	assert_almost_eq(raft.spin.length(), away.spin.length() * 1.25, 1e-4, "his own ball turns a quarter harder for him")
	var defender := RaftEnemy.new()
	defender.setup(EnemyArchetypes.shieldman(), raft, owner, 3)
	add_child_autofree(defender)
	defender.set_physics_process(false)
	var normal := defender.windup_seconds()
	defender._home_boost_left = 1.0
	assert_almost_eq(defender.windup_seconds(), normal / 1.25, 1e-4, "boarded, a quarter quicker to swing")


func test_jogging_strikes_are_light_jabs_that_push_back() -> void:
	assert_eq(EnemyPoses.jogging_swing(EnemyArchetype.Weapon.SWORD_AND_SHIELD), EnemyPoses.Swing.THRUST, "no big swings while rolling the ball")
	assert_eq(EnemyPoses.jogging_swing(EnemyArchetype.Weapon.GREAT_AXE), EnemyPoses.Swing.SIDE)
	assert_lt(RaftEnemy.JOGGING_STRIKE_SHARE, 1.0)
	assert_gt(RaftEnemy.RECOIL_UNBRACED, RaftEnemy.RECOIL_BRACED * 3.0, "unbraced, a blow comes back on you")
	var raft := _raft()
	var jogger := _walker(raft, Vector3.UP)
	jogger.drive_raft(Vector3.RIGHT, 2.0, DELTA)
	assert_true(jogger.is_jogging())
	assert_false(jogger.is_braced(), "rolling the ball isn't braced")


func test_even_a_hard_landing_sinks_it_only_so_far() -> void:
	var raft := _raft()
	raft.take_landing(null, 500.0, raft.center() + Vector3.UP * RADIUS)
	var lowest := 0.0
	for step in 60:
		raft.drift(DELTA)
		lowest = minf(lowest, raft.bob)
	assert_gte(lowest, -RaftFrame.MAX_SINK_SHARE * RADIUS - 1e-4, "buoyancy stops it a fifth of its radius down")
