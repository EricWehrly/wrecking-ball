extends GutTest
## Jumping off the shell, the multi-raft pull, pushes (stagger and lift-off) and the water.

const DELTA := 1.0 / 60.0

var _raft: RaftFrame
var _walker: RaftWalker
var _landings: Array[RaftLanded] = []
var _splashes: Array[WaterTouched] = []


func before_each() -> void:
	_landings.clear()
	_splashes.clear()
	EventBus.subscribe(RaftLanded, _on_landed)
	EventBus.subscribe(WaterTouched, _on_water)
	_raft = _add_raft(Vector3.ZERO, 6.0)
	_walker = RaftWalker.new()
	add_child_autofree(_walker)
	_walker.place_on(_raft, Vector3.UP, Vector3.FORWARD)


func after_each() -> void:
	EventBus.unsubscribe(RaftLanded, _on_landed)
	EventBus.unsubscribe(WaterTouched, _on_water)


func _on_landed(event: RaftLanded) -> void:
	_landings.append(event)


func _on_water(event: WaterTouched) -> void:
	_splashes.append(event)


func _add_raft(at: Vector3, radius: float) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = radius
	add_child_autofree(raft)
	raft.global_position = at
	return raft


func _run(intent: Vector3, seconds: float) -> void:
	for step in int(round(seconds / DELTA)):
		_walker.walk(intent, DELTA)


func _run_until_landed(intent: Vector3, max_seconds: float) -> float:
	var elapsed := 0.0
	while _walker.airborne and elapsed < max_seconds:
		_walker.walk(intent, DELTA)
		elapsed += DELTA
	return elapsed


func test_a_standing_jump_lands_back_where_it_left() -> void:
	var start := _walker.global_position
	assert_true(_walker.jump())
	assert_false(_walker.jump(), "no double jump")
	_run(Vector3.ZERO, 0.38)
	assert_gt(_raft.height_at(_walker.global_position), 0.9, "about a metre up")
	var airtime := _run_until_landed(Vector3.ZERO, 3.0)
	assert_false(_walker.airborne, "came back down")
	assert_lt(airtime, 1.5)
	assert_almost_eq(_walker.global_position.distance_to(start), 0.0, 0.05)
	assert_eq(_landings.size(), 1)
	assert_false(_landings[0].boarded, "same raft")


func test_a_running_jump_carries_its_momentum_round_the_sphere() -> void:
	_run(Vector3(0.0, 0.0, -1.0), 0.5)
	var takeoff := _walker.global_position
	_walker.jump()
	_run_until_landed(Vector3.ZERO, 3.0)
	var walked_per_second := _walker.walk_speed
	assert_gt(_walker.global_position.distance_to(takeoff), walked_per_second * 0.6, "travelled while airborne")
	assert_almost_eq(_raft.height_at(_walker.global_position), 0.0, 1e-3, "back on the shell")


func test_air_control_steers_with_reduced_authority() -> void:
	_walker.jump()
	var start := _walker.global_position
	_run(Vector3(1.0, 0.0, 0.0), 0.4)
	var drift := RaftFrame.tangent(_walker.global_position - start, _walker.up()).dot(Vector3.RIGHT)
	assert_gt(drift, 0.0, "steered right")
	assert_lt((_walker.global_position - start).length(), _walker.walk_speed * 0.4, "slower than walking")


func test_a_big_leap_toward_a_closer_raft_boards_it() -> void:
	var enemy_raft := _add_raft(Vector3(0.0, 0.0, -11.0), 3.0)
	_walker.place_on(_raft, Vector3.FORWARD, Vector3.UP)
	_walker.velocity = Vector3(0.0, 0.0, -9.0)
	_walker.jump()
	_run_until_landed(Vector3.ZERO, 4.0)
	assert_false(_walker.airborne)
	assert_eq(_walker.raft, enemy_raft, "pulled onto the raft that attracts it most")
	assert_eq(_landings.size(), 1)
	assert_true(_landings[0].boarded)


func test_a_glancing_push_staggers_and_friction_settles_it() -> void:
	var start := _walker.global_position
	_walker.push(Vector3(6.0, 0.5, 0.0))
	assert_false(_walker.airborne, "too little lift to leave the shell")
	assert_gt(_walker.stagger(), 0.9, "staggered")
	_run(Vector3.ZERO, 2.0)
	assert_eq(_walker.stagger(), 0.0, "recovered")
	assert_almost_eq(_walker.global_position.x - start.x, 1.9, 0.3, "slid about v^2 / 2 friction sideways")


func test_an_upward_blow_lifts_off() -> void:
	_walker.push(Vector3(2.0, 4.0, 0.0))
	assert_true(_walker.airborne)


func test_the_water_bounces_you_back_toward_your_raft() -> void:
	_walker.place_on(_raft, Vector3(1.0, -0.4, 0.0), Vector3.FORWARD)
	_walker.velocity = Vector3(6.0, -5.0, 0.0)
	_walker.jump()
	var elapsed := 0.0
	while _splashes.is_empty() and elapsed < 3.0:
		_walker.walk(Vector3.ZERO, DELTA)
		elapsed += DELTA
	assert_eq(_splashes.size(), 1, "one splash per entry")
	assert_gt(_walker.velocity.y, 0.0, "thrown back up")
	assert_lt(_walker.velocity.x, 0.0, "toward the raft")


func _land_running_jump() -> void:
	_run(Vector3(0.0, 0.0, -1.0), 0.5)
	_walker.jump()
	_run_until_landed(Vector3(0.0, 0.0, -1.0), 3.0)


func test_without_heels_a_landing_skids_on() -> void:
	_land_running_jump()
	assert_false(_walker.heels_locked())
	assert_gt(_walker.stagger(), 0.0, "carries some of the flight as a slide")


func test_heels_lock_on_landing_and_kill_the_momentum() -> void:
	_walker.locks_heels = true
	_land_running_jump()
	assert_true(_walker.heels_locked())
	assert_eq(_walker.stagger(), 0.0, "stopped dead")
	var planted := _walker.global_position
	_run(Vector3.ZERO, 0.5)
	assert_almost_eq(_walker.global_position.distance_to(planted), 0.0, 1e-4, "stays planted")
	_run(Vector3(0.0, 0.0, 1.0), 0.25)
	assert_false(_walker.heels_locked(), "walking frees the heels")
	var backward := RaftFrame.tangent(Vector3.BACK, _raft.up_at(planted))
	assert_almost_eq((_walker.global_position - planted).dot(backward), _walker.walk_speed * 0.25, 0.1, "full speed the other way at once")


func test_a_blow_frees_locked_heels() -> void:
	_walker.locks_heels = true
	_land_running_jump()
	_walker.push(Vector3(6.0, 0.0, 0.0))
	assert_false(_walker.heels_locked())
	assert_gt(_walker.stagger(), 0.9, "shoved like anyone else")


func test_a_walker_turns_right_round_when_asked_to_face_behind() -> void:
	_walker.set_camera_basis(RaftFrame.upright_basis(Vector3.UP, Vector3.BACK))
	_run(Vector3.ZERO, 1.0)
	assert_gt(_walker.facing().dot(Vector3.BACK), 0.99, "a full 180 degree turn")
