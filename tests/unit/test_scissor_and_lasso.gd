extends GutTest
## The scissor catches the hero's chain in his blade (the ball stalls and hangs there, no spin)
## and a yank pulls him toward her and can tear it loose. The laquearius throws a lasso from
## range; a catch ties a rope that hauls her toward him, until the ball hits him or it runs out.

const DELTA := 1.0 / 60.0

var _hero_raft: RaftFrame
var _hero: RaftWalker
var _events: Array = []


func before_each() -> void:
	_events.clear()
	for type in [ChainCaught, ChainFreed, LassoCaught, LassoDropped, WoundTaken]:
		EventBus.subscribe(type, _record)
	_hero_raft = RaftFrame.new()
	_hero_raft.radius = 6.0
	add_child_autofree(_hero_raft)
	_hero_raft.set_physics_process(false)
	_hero = RaftWalker.new()
	add_child_autofree(_hero)
	_hero.set_physics_process(false)
	_hero.place_on(_hero_raft, Vector3.UP, Vector3.FORWARD)


func after_each() -> void:
	for type in [ChainCaught, ChainFreed, LassoCaught, LassoDropped, WoundTaken]:
		EventBus.unsubscribe(type, _record)


func _record(event: Object) -> void:
	_events.append(event)


func _of(type: Variant) -> Array:
	return _events.filter(func is_type(event: Object) -> bool: return is_instance_of(event, type))


func _enemy(id: StringName, direction: Vector3, skill: float = -1.0) -> RaftEnemy:
	var enemy := RaftEnemy.new()
	var archetype := EnemyArchetypes.by_id(id).duplicate() as EnemyArchetype
	if skill >= 0.0:
		archetype.catch_skill = skill
	enemy.setup(archetype, _hero_raft, _hero, 3)
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	enemy.place_on(_hero_raft, direction, _hero.global_position - enemy.global_position)
	return enemy


func _rig() -> WreckingRig:
	var rig := WreckingRig.new()
	add_child_autofree(rig)
	rig.set_physics_process(false)
	rig.attach(_hero)
	return rig


func _hits(rig: WreckingRig) -> BallHits:
	var hits := BallHits.new()
	add_child_autofree(hits)
	hits.set_physics_process(false)
	hits.watch(rig, _hero, _hero_raft)
	return hits


## Swings the ball into `enemy`'s chest from in front of him.
func _swing_into(rig: WreckingRig, enemy: RaftEnemy) -> void:
	var chest := enemy.global_position + enemy.up() * 1.0
	rig.sim.ball_position = chest + enemy.facing() * 0.6
	rig.sim.ball_velocity = -enemy.facing() * 12.0


func _catch_node(enemy: RaftEnemy) -> ChainCatch:
	for child in enemy.get_children():
		if child is ChainCatch:
			return child
	return null


func test_the_scissor_catches_a_ball_from_the_front_instead_of_taking_the_hit() -> void:
	var scissor := _enemy(&"scissor", Vector3(0.0, 1.0, -0.6), 1.0)
	var rig := _rig()
	_swing_into(rig, scissor)
	_hits(rig).check(DELTA)
	assert_eq(_of(ChainCaught).size(), 1, "caught")
	assert_eq(_of(WoundTaken).size(), 0, "and it didn't hurt him")
	assert_true(rig.sim.is_bound())
	assert_true(scissor.is_holding_chain())
	var holding := _catch_node(scissor)
	for step in 30:
		holding.tick(DELTA)
		rig.sim.step(DELTA, rig.hand_position(), _hero_raft.center(), _hero.facing())
	assert_lt(rig.sim.ball_position.distance_to(scissor.off_hand_position()), SwingSim.BOUND_HANG + 0.1, "the ball hangs from his blade")
	assert_lt(rig.sim.ball_speed(), 1.0, "stalled")
	rig.sim.press()
	rig.sim.step(DELTA, rig.hand_position(), _hero_raft.center(), _hero.facing())
	assert_false(rig.sim.is_spinning(), "she can't spin it while he holds it")


func test_a_ball_from_behind_is_not_caught() -> void:
	var scissor := _enemy(&"scissor", Vector3(0.0, 1.0, -0.6), 1.0)
	var rig := _rig()
	var chest := scissor.global_position + scissor.up() * 1.0
	rig.sim.ball_position = chest - scissor.facing() * 0.6
	rig.sim.ball_velocity = scissor.facing() * 12.0
	_hits(rig).check(DELTA)
	assert_eq(_of(ChainCaught).size(), 0)
	assert_eq(_of(WoundTaken).size(), 1, "it hit him")


func test_others_never_catch_the_chain() -> void:
	var thug := _enemy(&"thug", Vector3(0.0, 1.0, -0.6))
	var rig := _rig()
	_swing_into(rig, thug)
	_hits(rig).check(DELTA)
	assert_eq(_of(ChainCaught).size(), 0)


func test_a_yank_pulls_him_toward_her_and_tears_the_chain_loose() -> void:
	var scissor := _enemy(&"scissor", Vector3(0.0, 1.0, -0.6), 1.0)
	var rig := _rig()
	_swing_into(rig, scissor)
	_hits(rig).check(DELTA)
	var holding := _catch_node(scissor)
	var start := scissor.global_position
	var away := RaftFrame.tangent(_hero.global_position - scissor.global_position, _hero.up())
	for step in 20:
		_hero.global_position = _hero_raft.surface_point(_hero.global_position + away * 0.15)
		holding.tick(DELTA)
		scissor.walk(Vector3.ZERO, DELTA)
		if not is_instance_valid(holding) or holding.is_queued_for_deletion():
			break
	assert_gt((scissor.global_position - start).dot(away), 0.05, "pulled toward her")
	var freed := _of(ChainFreed)
	assert_eq(freed.size(), 1, "the chain came free")
	assert_true((freed[0] as ChainFreed).yanked, "torn loose")
	assert_false(rig.sim.is_bound())


func test_he_lets_go_in_time() -> void:
	var scissor := _enemy(&"scissor", Vector3(0.0, 1.0, -0.6), 1.0)
	var rig := _rig()
	_swing_into(rig, scissor)
	_hits(rig).check(DELTA)
	var holding := _catch_node(scissor)
	for step in int((scissor.archetype.catch_seconds + 0.1) / DELTA):
		holding.tick(DELTA)
	assert_false(rig.sim.is_bound(), "let go")
	assert_false((_of(ChainFreed)[0] as ChainFreed).yanked)


func _laquearius() -> RaftEnemy:
	var away := RaftFrame.new()
	away.radius = 1.0
	add_child_autofree(away)
	away.set_physics_process(false)
	away.float_at(Vector3(0.0, 0.0, -11.0))
	var thrower := RaftEnemy.new()
	thrower.setup(EnemyArchetypes.laquearius(), away, _hero, 4)
	add_child_autofree(thrower)
	thrower.set_physics_process(false)
	thrower.place_on(away, Vector3.UP, _hero.global_position - away.center())
	return thrower


func test_a_thrown_lasso_ropes_her_and_hauls_her_toward_him() -> void:
	var thrower := _laquearius()
	var lasso := ThrownLasso.new()
	add_child_autofree(lasso)
	lasso.set_physics_process(false)
	lasso.launch(thrower, _hero, RaftEnemy.LASSO_SPEED)
	for step in 90:
		lasso.tick(DELTA)
		if lasso.is_queued_for_deletion():
			break
	assert_eq(_of(LassoCaught).size(), 1, "caught her")
	assert_true(thrower.is_hauling())
	var rope := thrower._rope
	rope.set_physics_process(false)
	var toward := RaftFrame.tangent(thrower.global_position - _hero.global_position, _hero.up())
	var start := _hero.global_position
	for step in int(1.5 / DELTA):
		rope.tick(DELTA)
		_hero.walk(Vector3.ZERO, DELTA)
	assert_gt(rope.hauls, 1, "hauled")
	assert_gt((_hero.global_position - start).dot(toward), 0.2, "and she was dragged toward him")


func test_hitting_the_thrower_makes_him_drop_the_rope() -> void:
	var thrower := _laquearius()
	var rope := LassoRope.tie(thrower, _hero)
	rope.set_physics_process(false)
	thrower.hold_rope(rope)
	EventBus.emit(BallHitFighter.new(thrower, Vector3.RIGHT, false, false))
	assert_eq(_of(LassoDropped).size(), 1)
	assert_false(thrower.is_hauling())


func test_the_rope_runs_out() -> void:
	var thrower := _laquearius()
	var rope := LassoRope.tie(thrower, _hero)
	rope.set_physics_process(false)
	for step in int((thrower.archetype.lasso_seconds + 0.1) / DELTA):
		rope.tick(DELTA)
	assert_eq(_of(LassoDropped).size(), 1)


func test_he_throws_from_range_and_not_up_close() -> void:
	var thrower := _laquearius()
	assert_true(thrower._can_throw_lasso(6.0), "in range")
	assert_false(thrower._can_throw_lasso(thrower.archetype.lasso_range + 1.0), "too far")
	assert_false(thrower._can_throw_lasso(thrower.archetype.reach * 0.5), "close enough to stab instead")
