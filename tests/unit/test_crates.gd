extends GutTest
## Neutral crates (bridges): they float flat with their top out of the water, lie along a gap and
## span it, anyone can land on and cross them without a foul, walking off an edge drops you, and
## they drift and bump but never roll.

const DELTA := 1.0 / 60.0

var _events: Array = []


func before_each() -> void:
	_events.clear()
	EventBus.subscribe(RaftLanded, _record)
	EventBus.subscribe(RaftFoul, _record)


func after_each() -> void:
	EventBus.unsubscribe(RaftLanded, _record)
	EventBus.unsubscribe(RaftFoul, _record)


func _record(event: Object) -> void:
	_events.append(event)


func _crate(at: Vector3) -> FloatingCrate:
	var crate := FloatingCrate.new()
	add_child_autofree(crate)
	crate.set_physics_process(false)
	crate.float_at(at)
	return crate


func _raft(at: Vector3, radius: float = 3.2) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = radius
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func test_a_crate_floats_flat_with_its_top_out_of_the_water() -> void:
	var crate := _crate(Vector3(2.0, 0.0, 1.0))
	assert_almost_eq(crate.top_y(), RaftFrame.WATER_LEVEL + crate.freeboard, 1e-4)
	assert_eq(crate.up_at(crate.center() + Vector3(0.5, 1.0, 0.3)), Vector3.UP)
	assert_true(crate.holds(crate.center() + Vector3(1.9, 0.0, -0.5)), "long along x")
	assert_false(crate.holds(crate.center() + Vector3(0.0, 0.0, 0.7)), "narrow across")


func test_a_bridge_laid_along_a_gap_spans_it() -> void:
	var crate := _crate(Vector3.ZERO)
	crate.lay_along(Vector3(0.0, 0.0, 1.0))
	assert_true(crate.holds(Vector3(0.0, 0.0, 1.9)), "now long along z")
	assert_false(crate.holds(Vector3(1.9, 0.0, 0.0)))
	var gap := EnemyRafts.GAP
	assert_gt(crate.half_size.x * 2.0, gap, "longer than the gap the sandbox leaves between rafts")


func test_you_can_land_on_a_crate_without_a_foul() -> void:
	var raft := _raft(Vector3.ZERO)
	var crate := _crate(Vector3(5.2, 0.0, 0.0))
	var hero := RaftWalker.new()
	add_child_autofree(hero)
	hero.place_on(raft, Vector3(1.0, 0.3, 0.0), Vector3.RIGHT)
	var bout := Bout.new()
	add_child_autofree(bout)
	bout.start(hero, [] as Array[RaftEnemy])
	hero.jump()
	for step in 240:
		hero.walk(Vector3.ZERO, DELTA)
		if not hero.airborne:
			break
	assert_eq(hero.raft, crate, "landed on the crate")
	assert_almost_eq(crate.height_at(hero.global_position), 0.0, 1e-3, "standing on its top")
	assert_eq(_events.filter(func is_foul(event: Object) -> bool: return event is RaftFoul).size(), 0, "no foul")


func test_walking_off_the_edge_drops_you() -> void:
	var crate := _crate(Vector3.ZERO)
	var hero := RaftWalker.new()
	add_child_autofree(hero)
	hero.place_on(crate, Vector3.UP, Vector3.RIGHT)
	hero.global_position = crate.surface_point(crate.center())
	var dropped := false
	for step in 120:
		hero.walk(Vector3(1.0, 0.0, 0.0), DELTA)
		if hero.airborne:
			dropped = true
			break
	assert_true(dropped, "stepped off the side")


func test_crates_drift_and_bump_but_never_roll() -> void:
	var crate := _crate(Vector3.ZERO)
	var raft := _raft(Vector3(-3.9, 0.0, 0.0))
	raft.push(Vector3(3.0, 0.0, 0.0))
	for step in 120:
		raft.drift(DELTA)
		crate.drift(DELTA)
	assert_gt(crate.center().x, 0.3, "knocked along by the raft")
	assert_eq(crate.spin, Vector3.ZERO, "no roll")
	assert_almost_eq(crate.global_basis.y, Vector3.UP, Vector3.ONE * 1e-4, "still flat on the water")
