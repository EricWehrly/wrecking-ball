extends GutTest
## Just above the waterline a fighter feels it and digs their heels in: a creep back uphill, a slower
## walk and a shorter slide downward, and a panicked lean. Water is still reachable.

const DELTA := 1.0 / 60.0
const RADIUS := 2.4
const NEAR_EDGE_UP := 0.12
const HIGH_UP := 0.8

var _raft: RaftFrame


func before_each() -> void:
	_raft = RaftFrame.new()
	_raft.radius = RADIUS
	add_child_autofree(_raft)
	_raft.set_physics_process(false)
	_raft.float_at(Vector3.ZERO)


func _walker(up_y: float) -> RaftWalker:
	var walker := RaftWalker.new()
	walker.home_raft = _raft
	add_child_autofree(walker)
	walker.place_on(_raft, Vector3(sqrt(1.0 - up_y * up_y), up_y, 0.0), Vector3.FORWARD)
	return walker


func _stand(walker: RaftWalker, seconds: float) -> void:
	for step in int(round(seconds / DELTA)):
		walker.walk(Vector3.ZERO, DELTA)


func _walk_down(walker: RaftWalker, seconds: float) -> void:
	for step in int(round(seconds / DELTA)):
		walker.walk_toward(_raft.center() + Vector3(RADIUS, -RADIUS, 0.0), 1.0, DELTA)


func _angle_dropped_by_shove(up_y: float, speed: float) -> float:
	var walker := _walker(up_y)
	var before := walker.up()
	walker.push(RaftFrame.tangent(Vector3.DOWN, before) * speed)
	_stand(walker, 0.1)
	return before.angle_to(walker.up())


func test_panic_rises_toward_the_water_and_is_nil_up_high_or_airborne() -> void:
	assert_eq(_walker(HIGH_UP).edge_panic(), 0.0)
	var low := _walker(NEAR_EDGE_UP)
	assert_gt(low.edge_panic(), 0.5)
	low.jump()
	assert_eq(low.edge_panic(), 0.0)


func test_standing_near_the_water_creeps_back_up() -> void:
	var walker := _walker(NEAR_EDGE_UP)
	_stand(walker, 0.5)
	assert_gt(walker.up().y, NEAR_EDGE_UP + 0.02)
	var high := _walker(HIGH_UP)
	_stand(high, 0.5)
	assert_almost_eq(high.up().y, HIGH_UP, 0.001, "no creep where there's no danger")


func test_nobody_already_under_water_is_hauled_back_out() -> void:
	var walker := _walker(-0.3)
	_stand(walker, 0.5)
	assert_almost_eq(walker.up().y, -0.3, 0.001)


func test_a_shove_toward_the_water_is_dug_in_against() -> void:
	var near_edge := _angle_dropped_by_shove(NEAR_EDGE_UP, 3.0)
	var high := _angle_dropped_by_shove(HIGH_UP, 3.0)
	assert_lt(near_edge, high * 0.85)


func test_you_can_still_walk_into_the_water() -> void:
	var walker := _walker(HIGH_UP)
	_walk_down(walker, 2.0)
	assert_true(walker.is_in_water())


func test_a_hard_shove_near_the_edge_still_puts_you_in() -> void:
	var walker := _walker(NEAR_EDGE_UP)
	walker.push(RaftFrame.tangent(Vector3.DOWN, walker.up()) * 8.0)
	for step in 60:
		walker.walk(Vector3.ZERO, DELTA)
		if walker.is_in_water():
			break
	assert_true(walker.is_in_water())


func test_the_body_leans_back_from_the_water_in_a_panic() -> void:
	var low := _walker(NEAR_EDGE_UP)
	_stand(low, 0.1)
	var tipped_up := low.global_basis * (low.panic_tip() * Vector3.UP)
	assert_gt(tipped_up.dot(Vector3.UP), low.up().y, "tipped back uphill")
	var high := _walker(HIGH_UP)
	assert_eq(high.panic_tip(), Basis.IDENTITY)
