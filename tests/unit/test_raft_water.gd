extends GutTest
## Rafts on the water: floating 51% under, drifting with drag, rolling and carrying their riders,
## and bumping each other (which shoves the riders).

const DELTA := 1.0 / 60.0


func _raft(at: Vector3, radius: float) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = radius
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func _rider(raft: RaftFrame) -> RaftWalker:
	var walker := RaftWalker.new()
	add_child_autofree(walker)
	walker.place_on(raft, Vector3.UP, Vector3.FORWARD)
	return walker


func test_a_raft_floats_a_touch_over_half_under() -> void:
	var raft := _raft(Vector3(4.0, 10.0, 2.0), 6.0)
	var under := (RaftFrame.WATER_LEVEL - (raft.center().y - raft.radius)) / (raft.radius * 2.0)
	assert_almost_eq(under, 0.51, 1e-4)
	assert_eq(Vector2(raft.center().x, raft.center().z), Vector2(4.0, 2.0))


func test_drift_slows_and_carries_and_rolls_the_rider() -> void:
	var raft := _raft(Vector3.ZERO, 3.0)
	var rider := _rider(raft)
	rider.balance = 0.0
	raft.push(Vector3(2.0, 5.0, 0.0))
	assert_eq(raft.velocity, Vector3(2.0, 0.0, 0.0), "only the water plane counts")
	for step in 120:
		raft.drift(DELTA)
	assert_lt(raft.velocity.length(), 2.0 * exp(-raft.water_drag * 1.9), "drag")
	assert_gt(raft.center().x, 1.5, "drifted")
	assert_almost_eq(raft.height_at(rider.global_position), 0.0, 1e-3, "rider stays on the shell")
	assert_gt(rider.global_position.x - raft.center().x, 0.5, "the roll carried her forward over the top")


func test_rafts_that_touch_bump_apart_and_shove_their_riders() -> void:
	var hero_raft := _raft(Vector3.ZERO, 6.0)
	var enemy_raft := _raft(Vector3(9.2, 0.0, 0.0), 3.0)
	var hero := _rider(hero_raft)
	enemy_raft.push(Vector3(-4.0, 0.0, 0.0))
	for step in 30:
		hero_raft.drift(DELTA)
		enemy_raft.drift(DELTA)
	var gap := Vector2(enemy_raft.center().x, enemy_raft.center().z).distance_to(Vector2(hero_raft.center().x, hero_raft.center().z)) - 9.0
	assert_gte(gap, -0.01, "no overlap")
	assert_gt(enemy_raft.velocity.x, -1.0, "the light raft bounced off")
	assert_lt(hero_raft.velocity.x, 0.0, "and knocked the heavy one back a little")
	assert_gt(hero.stagger(), 0.0, "the bump shoved her")
