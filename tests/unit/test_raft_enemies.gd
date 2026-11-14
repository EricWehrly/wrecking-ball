extends GutTest
## Enemies on their own rafts: the archetypes, the brain (steer the raft in, wind up, strike, net),
## the wrecking ball's hits and shields, and the bout (out in the water, won, lost, fouls).

const DELTA := 1.0 / 60.0

var _hero_raft: RaftFrame
var _hero: RaftWalker
var _events: Array = []


func before_each() -> void:
	_events.clear()
	for type in [FighterStruck, WeaponHitRaft, NetTangled, EnemyOut, BallHitFighter, BoutEnded]:
		EventBus.subscribe(type, _record)
	_hero_raft = _raft(Vector3.ZERO, RaftSandbox.RAFT_RADIUS)
	_hero = RaftWalker.new()
	add_child_autofree(_hero)
	_hero.place_on(_hero_raft, Vector3.UP, Vector3.FORWARD)


func after_each() -> void:
	for type in [FighterStruck, WeaponHitRaft, NetTangled, EnemyOut, BallHitFighter, BoutEnded]:
		EventBus.unsubscribe(type, _record)


func _record(event: Object) -> void:
	_events.append(event)


func _of(type: Variant) -> Array:
	return _events.filter(func is_type(event: Object) -> bool: return is_instance_of(event, type))


func _raft(at: Vector3, radius: float) -> RaftFrame:
	var raft := RaftFrame.new()
	raft.radius = radius
	add_child_autofree(raft)
	raft.global_position = at
	return raft


func _enemy(id: StringName, raft: RaftFrame, direction: Vector3) -> RaftEnemy:
	var enemy := RaftEnemy.new()
	enemy.setup(EnemyArchetypes.by_id(id), raft, _hero, 7)
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	enemy.place_on(raft, direction, _hero.global_position - raft.center())
	return enemy


func _think(enemy: RaftEnemy, seconds: float) -> void:
	for step in int(round(seconds / DELTA)):
		enemy.think(DELTA)
		_hero.walk(Vector3.ZERO, DELTA)


func test_eleven_archetypes_with_their_models() -> void:
	var ids := EnemyArchetypes.all().map(func archetype_id(a: EnemyArchetype) -> StringName: return a.id)
	assert_eq(ids, [&"shieldman", &"spearman", &"thug", &"netter", &"brute", &"scissor", &"laquearius", &"basher", &"veles", &"poleman", &"boxer"])
	var weapons := EnemyArchetypes.all().map(func weapon_of(a: EnemyArchetype) -> int: return a.weapon)
	for weapon in weapons:
		assert_eq(weapons.count(weapon), 1, "no two fighters share a weapon")
	for archetype in EnemyArchetypes.all():
		assert_true(ResourceLoader.exists(archetype.model_path), "%s has a model" % archetype.id)
		assert_not_null(EnemyProps.for_weapon(archetype.weapon)[0], "%s holds a weapon" % archetype.id)
	assert_gt(EnemyArchetypes.brute().mass, EnemyArchetypes.thug().mass * 2.0, "the brute is heavy")


func test_an_enemy_on_your_raft_closes_in_and_shoves_you() -> void:
	var enemy := _enemy(&"shieldman", _hero_raft, Vector3(0.0, 1.0, -0.6))
	_think(enemy, 4.0)
	assert_gt(_of(FighterStruck).size(), 0, "struck")
	assert_eq((_of(FighterStruck)[0] as FighterStruck).target, _hero)


func _think_until_winding_up(enemy: RaftEnemy) -> void:
	for step in 240:
		if enemy.state == RaftEnemy.State.WINDUP:
			return
		enemy.think(DELTA)


func test_a_shove_interrupts_a_wind_up() -> void:
	var enemy := _enemy(&"brute", _hero_raft, Vector3(0.0, 1.0, -0.25))
	_think_until_winding_up(enemy)
	assert_eq(enemy.state, RaftEnemy.State.WINDUP)
	enemy.push(Vector3(8.0, 0.0, 0.0))
	assert_eq(enemy.state, RaftEnemy.State.RECOVER, "a heavy shove breaks even the brute's wind-up")
	_think(enemy, 0.3)
	assert_eq(_of(FighterStruck).size(), 0, "the blow never landed")


func test_a_thug_steers_his_raft_in_and_stays_on_it() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -13.0), 2.8)
	var enemy := _enemy(&"thug", enemy_raft, Vector3(0.0, 1.0, 0.0))
	var closest_gap := INF
	for step in 600:
		enemy.think(DELTA)
		enemy_raft.drift(DELTA)
		_hero_raft.drift(DELTA)
		var gap := Vector2(enemy_raft.center().x, enemy_raft.center().z).distance_to(Vector2(_hero_raft.center().x, _hero_raft.center().z)) - enemy_raft.radius - _hero_raft.radius
		closest_gap = minf(closest_gap, gap)
	assert_lt(closest_gap, enemy.archetype.engage_gap + 0.3, "closed the gap")
	assert_eq(enemy.raft, enemy_raft, "fights from his own raft")
	assert_false(enemy.airborne)


func test_a_spear_reaches_across_the_gap() -> void:
	var spear_radius := EnemyArchetypes.spearman().raft_radius()
	var enemy_raft := _raft(Vector3(0.0, 0.0, -(_hero_raft.radius + spear_radius + 1.0)), spear_radius)
	_hero.place_on(_hero_raft, Vector3(0.0, 0.6, -0.8), Vector3.FORWARD)
	var enemy := _enemy(&"spearman", enemy_raft, Vector3.UP)
	_think(enemy, 3.0)
	assert_gt(_of(FighterStruck).size(), 0, "poked her on her near shoulder from his own raft, a metre of water between them")


## Out of reach of her but not of her raft: he hacks the raft. It shrinks, it's dragged toward
## him, and she's shaken.
func test_out_of_reach_he_hacks_her_raft_and_drags_it_in() -> void:
	var brute_radius := EnemyArchetypes.brute().raft_radius()
	var enemy_raft := _raft(Vector3(0.0, 0.0, -(_hero_raft.radius + brute_radius + 0.6)), brute_radius)
	_hero.place_on(_hero_raft, Vector3(0.0, 0.6, 0.8), Vector3.FORWARD)
	var enemy := _enemy(&"brute", enemy_raft, Vector3.UP)
	var start_radius := _hero_raft.radius
	for step in 240:
		enemy.think(DELTA)
		_hero.walk(Vector3.ZERO, DELTA)
		if not _of(WeaponHitRaft).is_empty():
			break
	var hits := _of(WeaponHitRaft)
	assert_eq(hits.size(), 1, "he hacked the raft")
	assert_eq((hits[0] as WeaponHitRaft).raft, _hero_raft)
	assert_eq(_of(FighterStruck).size(), 0, "not her: she was out of reach")
	assert_lt(_hero_raft.radius, start_radius, "a chip came off")
	assert_lt(_hero_raft.velocity.z, -0.05, "and the raft was dragged toward him")
	assert_gt(_hero.stagger(), 0.0, "she was shaken")


func test_a_netter_tangles_you_from_range() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -10.0), 3.2)
	var enemy := _enemy(&"netter", enemy_raft, Vector3(0.0, 0.6, 1.0))
	for step in 240:
		enemy.think(DELTA)
		for net in get_children().filter(func is_net(node: Node) -> bool: return node is ThrownNet):
			(net as ThrownNet)._physics_process(DELTA)
		if not _of(NetTangled).is_empty():
			break
	assert_eq(_of(NetTangled).size(), 1)
	assert_true(_hero.is_tangled())


func test_a_shield_turns_frontal_hits_only() -> void:
	var enemy := _enemy(&"shieldman", _hero_raft, Vector3(0.0, 1.0, -0.6))
	var front := enemy.global_position + enemy.facing() * 1.0 + enemy.up()
	var behind := enemy.global_position - enemy.facing() * 1.0 + enemy.up()
	assert_true(BallHits.is_blocked(enemy, front))
	assert_false(BallHits.is_blocked(enemy, behind))
	var thug := _enemy(&"thug", _hero_raft, Vector3(0.6, 1.0, 0.0))
	assert_false(BallHits.is_blocked(thug, thug.global_position + thug.facing() + thug.up()), "no shield")


func test_the_wrecking_ball_shoves_an_enemy() -> void:
	var enemy := _enemy(&"thug", _hero_raft, Vector3(0.0, 1.0, -0.8))
	var rig := WreckingRig.new()
	add_child_autofree(rig)
	var hits := BallHits.new()
	add_child_autofree(hits)
	hits.set_physics_process(false)
	hits.watch(rig, _hero, _hero_raft)
	rig.sim.ball_position = enemy.global_position + enemy.up() * 1.0 - Vector3.RIGHT * 0.3
	rig.sim.ball_velocity = Vector3(12.0, 0.0, 0.0)
	hits.check(DELTA)
	var events := _of(BallHitFighter)
	assert_eq(events.size(), 1)
	assert_true(enemy.airborne, "knocked off its feet")
	assert_false((events[0] as BallHitFighter).flourish, "she was standing on her raft")
	hits.check(DELTA)
	assert_eq(_of(BallHitFighter).size(), 1, "one hit per pass")


func test_enemies_in_the_water_are_out_and_the_bout_is_won() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -12.0), 3.0)
	var enemy := _enemy(&"thug", enemy_raft, Vector3(0.0, -0.6, 1.0))
	var bout := Bout.new()
	add_child_autofree(bout)
	bout.start(_hero, [enemy] as Array[RaftEnemy])
	enemy.push(Vector3(0.0, -8.0, 3.0))
	for step in 180:
		enemy.think(DELTA)
		if enemy.is_out():
			break
	assert_true(enemy.is_out())
	assert_eq(_of(EnemyOut).size(), 1)
	assert_eq(_of(BoutEnded).size(), 1)
	assert_true((_of(BoutEnded)[0] as BoutEnded).won)


func test_touching_the_water_loses_the_bout() -> void:
	var bout := Bout.new()
	add_child_autofree(bout)
	bout.start(_hero, [] as Array[RaftEnemy])
	_hero.place_on(_hero_raft, Vector3(1.0, -0.4, 0.0), Vector3.FORWARD)
	_hero.velocity = Vector3(6.0, -5.0, 0.0)
	_hero.jump()
	for step in 180:
		_hero.walk(Vector3.ZERO, DELTA)
	assert_eq(_of(BoutEnded).size(), 1, "once")
	assert_false((_of(BoutEnded)[0] as BoutEnded).won)


## Boarding is allowed now; it sharpens the fighter whose ball it is (home advantage).
func test_boarding_a_live_enemys_raft_sharpens_him() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -11.0), 3.0)
	var enemy := _enemy(&"shieldman", enemy_raft, Vector3.UP)
	var bout := Bout.new()
	add_child_autofree(bout)
	bout.start(_hero, [enemy] as Array[RaftEnemy])
	_hero.place_on(_hero_raft, Vector3.FORWARD, Vector3.UP)
	_hero.velocity = Vector3(0.0, 0.0, -9.0)
	_hero.jump()
	for step in 240:
		_hero.walk(Vector3.ZERO, DELTA)
		if not _hero.airborne:
			break
	assert_eq(_hero.raft, enemy_raft)
	assert_true(enemy.is_defending_home(), "his ball was boarded: he's sharper for a moment")
	assert_lt(enemy.windup_seconds(), enemy.archetype.windup_seconds, "quicker to swing")


func test_bodies_on_one_raft_keep_apart() -> void:
	var enemy := _enemy(&"thug", _hero_raft, Vector3(0.0, 1.0, -0.05))
	for step in 10:
		enemy.think(DELTA)
	assert_gte(enemy.global_position.distance_to(_hero.global_position), enemy.body_radius() + _hero.body_radius() - 0.02)


func test_a_slow_ball_still_pushes_on_contact() -> void:
	var enemy := _enemy(&"shieldman", _hero_raft, Vector3(0.3, 1.0, -0.8))
	var rig := WreckingRig.new()
	add_child_autofree(rig)
	var hits := BallHits.new()
	add_child_autofree(hits)
	hits.set_physics_process(false)
	hits.watch(rig, _hero, _hero_raft)
	var start := enemy.global_position
	rig.sim.ball_position = enemy.global_position + enemy.up() * 1.0 - enemy.right() * 0.6
	rig.sim.ball_velocity = enemy.right() * 1.0
	hits.check(DELTA)
	assert_eq(_of(BallHitFighter).size(), 0, "too slow to count as a hit")
	assert_gt((enemy.global_position - start).dot(enemy.right()), 0.05, "pushed out of the ball")
	assert_gt(enemy.stagger(), 0.0, "and given the ball's push")


func test_the_ball_shoves_an_enemy_raft() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -12.0), EnemyArchetypes.thug().raft_radius())
	var rig := WreckingRig.new()
	add_child_autofree(rig)
	var hits := BallHits.new()
	add_child_autofree(hits)
	hits.set_physics_process(false)
	hits.watch(rig, _hero, _hero_raft)
	rig.sim.ball_position = enemy_raft.center() + Vector3(0.0, 0.0, enemy_raft.radius + 0.5)
	rig.sim.ball_velocity = Vector3(0.0, 0.0, -15.0)
	hits.check(DELTA)
	assert_lt(enemy_raft.velocity.z, -1.0, "knocked away")
	assert_gte(rig.sim.ball_position.distance_to(enemy_raft.center()), enemy_raft.radius + rig.contact_radius() - 1e-3, "the ball doesn't sink in")


func test_the_wrecking_ball_is_spiked() -> void:
	var rig := WreckingRig.new()
	add_child_autofree(rig)
	var spikes := rig.find_children("Spike*", "MeshInstance3D", true, false)
	assert_gt(spikes.size(), 12)
	assert_gt(rig.contact_radius(), rig.ball_radius)


func _footing_on_rolling_raft(id: StringName, drift_speed: float) -> float:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -16.0), EnemyArchetypes.by_id(id).raft_radius())
	enemy_raft.float_at(enemy_raft.center())
	var enemy := _enemy(id, enemy_raft, Vector3.UP)
	enemy_raft.push(Vector3(drift_speed, 0.0, 0.0))
	var lowest := INF
	for step in 300:
		enemy_raft.velocity = Vector3(drift_speed, 0.0, 0.0)
		enemy_raft.drift(DELTA)
		enemy.think(DELTA)
		lowest = minf(lowest, enemy.global_position.y - RaftFrame.WATER_LEVEL)
		if enemy.is_out():
			break
	assert_false(enemy.is_out(), "%s walked into the water" % id)
	return lowest


func test_every_enemy_walks_against_its_rolling_raft() -> void:
	for archetype in EnemyArchetypes.all():
		_footing_on_rolling_raft(archetype.id, archetype.raft_speed * 1.5)


func test_an_enemy_never_aims_for_the_waterline() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -12.0), 3.2)
	enemy_raft.float_at(enemy_raft.center())
	var enemy := _enemy(&"shieldman", enemy_raft, Vector3.UP)
	var lowest_up := INF
	for step in 360:
		enemy.think(DELTA)
		lowest_up = minf(lowest_up, enemy.up().y)
	assert_gt(lowest_up, enemy.archetype.hold_up - 0.1, "holds the upper shoulder of his raft (lowest up.y %.2f)" % lowest_up)


func test_an_enemy_knocked_low_climbs_back_up() -> void:
	var enemy_raft := _raft(Vector3(0.0, 0.0, -12.0), 3.2)
	enemy_raft.float_at(enemy_raft.center())
	var enemy := _enemy(&"brute", enemy_raft, Vector3(1.0, 0.25, 0.0))
	assert_lt(enemy.up().y, enemy.footing_up())
	for step in 240:
		enemy.think(DELTA)
	assert_false(enemy.is_out())
	assert_gt(enemy.up().y, enemy.footing_up(), "back up out of danger")


func test_poise_lets_a_heavy_wind_up_ride_out_a_light_jab() -> void:
	var brute := _enemy(&"brute", _hero_raft, Vector3(0.0, 1.0, -0.25))
	var thug := _enemy(&"thug", _hero_raft, Vector3(0.25, 1.0, 0.0))
	_think_until_winding_up(brute)
	_think_until_winding_up(thug)
	assert_eq(brute.state, RaftEnemy.State.WINDUP)
	assert_eq(thug.state, RaftEnemy.State.WINDUP)
	var jab := Vector3.RIGHT * 3.0
	brute.push(jab)
	thug.push(jab)
	assert_eq(brute.state, RaftEnemy.State.WINDUP, "the brute's poise holds")
	assert_eq(thug.state, RaftEnemy.State.RECOVER, "the thug's wind-up breaks")


## A spear can't strike properly at someone inside its guard: he backs off on his own ball first,
## and a thrust that does land in there hits with a fraction of the force.
func test_a_spear_is_clumsy_inside_his_guard() -> void:
	var spear := _enemy(&"spearman", _hero_raft, Vector3(0.0, 1.0, -0.3))
	var start := spear.global_position.distance_to(_hero.global_position)
	for step in 30:
		spear.think(DELTA)
		_hero.walk(Vector3.ZERO, DELTA)
	assert_gt(spear.global_position.distance_to(_hero.global_position), start, "he backed away to get his range")
	assert_lt(EnemyArchetypes.spearman().reach * RaftEnemy.INSIDE_GUARD_SHARE, EnemyArchetypes.shieldman().reach, "a sword is inside his guard well within its own reach")
