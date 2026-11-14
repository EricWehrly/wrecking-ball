extends GutTest
## A spiked section on a ball turns with it and hurts what it sweeps into while moving: another
## ball (chipped, shaken, shoved away) or any fighter, its own rider included. Still spikes are
## safe to stand on. Enemies get armed balls when the spawner says so; an armed enemy near its
## opponent's ball turns its spikes toward it.

const DELTA := 1.0 / 60.0
const RADIUS := 1.9

var _hits: Array[ArmedSectionHit] = []


func before_each() -> void:
	_hits.clear()
	EventBus.subscribe(ArmedSectionHit, _on_hit)


func after_each() -> void:
	EventBus.unsubscribe(ArmedSectionHit, _on_hit)


func _on_hit(event: ArmedSectionHit) -> void:
	_hits.append(event)


func _raft(at: Vector3) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = RADIUS
	add_child_autofree(raft)
	raft.set_physics_process(false)
	raft.float_at(at)
	return raft


func _section(raft: RaftFrame, direction: Vector3) -> ArmedSection:
	var section := ArmedSection.arm(raft, direction)
	section.set_physics_process(false)
	return section


func _walker(raft: RaftFrame, direction: Vector3) -> RaftWalker:
	var walker := RaftWalker.new()
	add_child_autofree(walker)
	walker.set_physics_process(false)
	walker.place_on(raft, direction, Vector3.FORWARD)
	return walker


func test_the_section_turns_with_the_ball() -> void:
	var raft := _raft(Vector3.ZERO)
	var section := _section(raft, Vector3.RIGHT)
	assert_eq(raft.armed, section)
	raft.spin = Vector3(0.0, 0.0, -PI / 2.0)
	raft.spin_drag = 0.0
	for step in 60:
		raft.spin = Vector3(0.0, 0.0, -PI / 2.0)
		raft.drift(DELTA)
	assert_almost_eq(section.world_direction().y, -1.0, 0.1, "a quarter turn took the spikes from the side to underneath")


func test_ramming_spikes_chip_shake_and_shove_the_other_ball() -> void:
	var armed := _raft(Vector3.ZERO)
	var section := _section(armed, Vector3.RIGHT)
	var other := _raft(Vector3(RADIUS * 2.0 + 0.1, 0.0, 0.0))
	var rider := _walker(other, Vector3.UP)
	var radius_before := other.radius
	armed.velocity = Vector3(3.0, 0.0, 0.0)
	section.check(DELTA)
	assert_eq(_hits.size(), 1, "the spikes struck")
	assert_eq(_hits[0].target, other)
	assert_lt(other.radius, radius_before, "chipped")
	assert_gt(other.velocity.x, 0.2, "shoved away")
	assert_gt(rider.stagger(), 0.0, "its rider was shaken")
	section.check(DELTA)
	assert_eq(_hits.size(), 1, "not again on the very next tick")


func test_a_gentle_touch_does_nothing() -> void:
	var armed := _raft(Vector3.ZERO)
	var section := _section(armed, Vector3.RIGHT)
	_raft(Vector3(RADIUS * 2.0 + 0.1, 0.0, 0.0))
	armed.velocity = Vector3(0.3, 0.0, 0.0)
	section.check(DELTA)
	assert_eq(_hits.size(), 0)


func test_still_spikes_are_safe_to_stand_on_but_turning_ones_are_not() -> void:
	var raft := _raft(Vector3.ZERO)
	var section := _section(raft, Vector3.UP)
	var rider := _walker(raft, Vector3.UP)
	rider.home_raft = raft
	section.check(DELTA)
	assert_eq(_hits.size(), 0, "standing on still spikes")
	raft.spin = Vector3(0.0, 0.0, -1.5)
	section.check(DELTA)
	assert_eq(_hits.size(), 1, "rolled through his own feet")
	assert_eq(_hits[0].target, rider)
	assert_false(rider.wounds.is_unhurt(), "and it hurt")


func test_spikes_sweep_into_a_fighter_on_the_next_ball() -> void:
	var armed := _raft(Vector3.ZERO)
	var section := _section(armed, Vector3.RIGHT)
	var other := _raft(Vector3(RADIUS * 2.0 + 0.6, 0.0, 0.0))
	var fighter := _walker(other, Vector3(-1.0, 0.25, 0.0))
	armed.spin = Vector3(0.0, 2.0, 0.0)
	section.check(DELTA)
	var struck_fighter := false
	for hit in _hits:
		struck_fighter = struck_fighter or hit.target == fighter
	assert_true(struck_fighter, "the turning spikes caught him at the edge of his ball")


func test_enemies_are_armed_only_when_the_spawner_says_so() -> void:
	var hero_raft := _raft(Vector3.ZERO)
	var hero := _walker(hero_raft, Vector3.UP)
	var world := Node3D.new()
	add_child_autofree(world)
	var plain := EnemyRafts.spawn(world, EnemyArchetypes.thug(), Vector3(8.0, 0.0, 0.0), hero, null, 1)
	var armed := EnemyRafts.spawn(world, EnemyArchetypes.brute(), Vector3(-8.0, 0.0, 0.0), hero, null, 2, true)
	assert_null(plain.home_raft.armed)
	assert_not_null(armed.home_raft.armed)


func test_an_armed_enemy_turns_its_spikes_toward_the_hero_ball() -> void:
	var hero_raft := _raft(Vector3.ZERO)
	var hero := _walker(hero_raft, Vector3.UP)
	var world := Node3D.new()
	add_child_autofree(world)
	var brute := EnemyRafts.spawn(world, EnemyArchetypes.brute(), Vector3(-(RADIUS + EnemyArchetypes.brute().raft_radius() + 0.8), 0.0, 0.0), hero, null, 2, true)
	var ball := brute.home_raft
	ball.set_physics_process(false)
	brute.set_physics_process(false)
	ball.armed.set_physics_process(false)
	ball.armed.local_direction = Vector3(-1.0, 0.0, 0.3).normalized()
	var aimed := false
	for step in int(5.0 / DELTA):
		brute._steer_raft(DELTA)
		ball.drift(DELTA)
		var toward := hero_raft.center() - ball.center()
		toward.y = 0.0
		if ball.armed.world_direction().dot(toward.normalized()) > 0.85:
			aimed = true
			break
	assert_true(aimed, "spikes brought round to face the hero's ball")
