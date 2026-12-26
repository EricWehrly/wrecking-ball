extends GutTest
## Wounds instead of health (zones, tiers, what they slow), and the defence that keeps you from
## getting them: the whirl, the parry, the dodge, and enemies' (rare) dodging of the ball.

const DELTA := 1.0 / 60.0

var _hero_raft: RaftFrame
var _hero: RaftWalker
var _events: Array = []


func before_each() -> void:
	_events.clear()
	for type in [WoundTaken, StrikeDeflected, FighterStruck, FighterDodged, BallEvaded]:
		EventBus.subscribe(type, _record)
	_hero_raft = RaftFrame.new()
	_hero_raft.radius = 6.0
	add_child_autofree(_hero_raft)
	_hero_raft.set_physics_process(false)
	_hero = RaftWalker.new()
	_hero.locks_heels = true
	add_child_autofree(_hero)
	_hero.place_on(_hero_raft, Vector3.UP, Vector3.FORWARD)


func after_each() -> void:
	for type in [WoundTaken, StrikeDeflected, FighterStruck, FighterDodged, BallEvaded]:
		EventBus.unsubscribe(type, _record)


func _record(event: Object) -> void:
	_events.append(event)


func _of(type: Variant) -> Array:
	return _events.filter(func is_type(event: Object) -> bool: return is_instance_of(event, type))


func _enemy(id: StringName, direction: Vector3) -> RaftEnemy:
	var enemy := RaftEnemy.new()
	enemy.setup(EnemyArchetypes.by_id(id), _hero_raft, _hero, 3)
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


func test_tiers_come_from_how_hard_the_blow_lands() -> void:
	assert_eq(Wounds.tier_for(2.0), Wounds.Tier.LIGHT)
	assert_eq(Wounds.tier_for(5.0), Wounds.Tier.MEDIUM)
	assert_eq(Wounds.tier_for(11.0), Wounds.Tier.HEAVY)


func test_zones_come_from_where_the_blow_lands() -> void:
	assert_eq(Wounds.zone_for(0.95, 0.0), Wounds.Zone.HEAD)
	assert_eq(Wounds.zone_for(0.7, 0.0), Wounds.Zone.TORSO)
	assert_eq(Wounds.zone_for(0.7, 0.9), Wounds.Zone.CHAIN_ARM)
	assert_eq(Wounds.zone_for(0.7, -0.9), Wounds.Zone.OFF_ARM)
	assert_eq(Wounds.zone_for(0.2, 0.3), Wounds.Zone.RIGHT_LEG)
	assert_eq(Wounds.zone_for(0.2, -0.3), Wounds.Zone.LEFT_LEG)
	var low := _hero.global_position + _hero.up() * 0.4 - _hero.right() * 0.1
	assert_eq(_hero.hit_zone(low), Wounds.Zone.LEFT_LEG, "a low blow on the left")


func test_a_light_hit_barely_registers_and_wears_off() -> void:
	var wounds := Wounds.new()
	wounds.add(Wounds.Zone.LEFT_LEG, Wounds.Tier.LIGHT)
	assert_between(wounds.walk_factor(), 0.94, 0.99, "the least slowing you can notice")
	for step in 200:
		wounds.tick(DELTA)
	assert_true(wounds.is_unhurt(), "gone in a few seconds")


func test_a_heavy_hit_is_a_real_problem_and_partly_stays() -> void:
	var wounds := Wounds.new()
	wounds.add(Wounds.Zone.RIGHT_LEG, Wounds.Tier.HEAVY)
	assert_lt(wounds.walk_factor(), 0.75, "slow on a bad leg")
	assert_gt(wounds.balance_factor(), 1.3, "and easy to shove")
	assert_false(wounds.heels_hold(), "the heel lock doesn't hold on it")
	for step in 60 * 20:
		wounds.tick(DELTA)
	assert_gt(wounds.lasting(Wounds.Zone.RIGHT_LEG), 0.2, "much of it stays")
	assert_almost_eq(wounds.load_of(Wounds.Zone.RIGHT_LEG), wounds.lasting(Wounds.Zone.RIGHT_LEG), 1e-4)
	wounds.heal_all()
	assert_true(wounds.is_unhurt(), "until the start-fresh gate")


func test_a_hurt_torso_slows_everything_and_recovery() -> void:
	var wounds := Wounds.new()
	wounds.add(Wounds.Zone.TORSO, Wounds.Tier.HEAVY)
	assert_lt(wounds.walk_factor(), 0.85)
	assert_lt(wounds.recovery_factor(), 0.85)


func test_take_hit_wounds_and_shoves_harder_on_a_bad_leg() -> void:
	var low := _hero.global_position + _hero.up() * 0.4 + _hero.right() * 0.1
	_hero.take_hit(Vector3(9.0, 0.0, 0.0), low)
	assert_eq(_of(WoundTaken).size(), 1)
	assert_eq((_of(WoundTaken)[0] as WoundTaken).zone, Wounds.Zone.RIGHT_LEG)
	assert_eq((_of(WoundTaken)[0] as WoundTaken).tier, Wounds.Tier.HEAVY)
	var healthy := RaftWalker.new()
	add_child_autofree(healthy)
	healthy.place_on(_hero_raft, Vector3(0.0, 1.0, 0.5), Vector3.FORWARD)
	_hero.walk(Vector3.ZERO, 2.0)
	healthy.take_hit(healthy.right() * 2.0, healthy.global_position + healthy.up() * 1.2)
	_hero.take_hit(_hero.right() * 2.0, _hero.global_position + _hero.up() * 1.2)
	assert_gt(_hero.stagger(), healthy.stagger(), "the same shove staggers the wounded more")


func test_a_parry_turns_a_strike_and_punishes_the_attacker() -> void:
	var rig := _rig()
	var guard := HeroGuard.new(rig, _hero.wounds)
	_hero.guard = guard
	var enemy := _enemy(&"shieldman", Vector3(0.0, 1.0, -0.2))
	while enemy.state != RaftEnemy.State.WINDUP:
		enemy.think(DELTA)
	while enemy._timer > HeroGuard.PARRY_SECONDS * 0.5:
		enemy.think(DELTA)
	assert_true(guard.parry())
	assert_false(guard.parry(), "no mashing")
	for step in 30:
		enemy.think(DELTA)
		_hero.walk(Vector3.ZERO, DELTA)
	assert_eq(_of(FighterStruck).size(), 0, "the blow didn't land")
	assert_eq(_of(StrikeDeflected).size(), 1)
	assert_eq((_of(StrikeDeflected)[0] as StrikeDeflected).defence, StrikeGuard.Defence.PARRY)
	assert_gt(enemy._timer, enemy.archetype.recover_seconds * 1.5, "left open for a long moment")


func test_a_late_parry_takes_the_hit() -> void:
	var rig := _rig()
	_hero.guard = HeroGuard.new(rig, _hero.wounds)
	var enemy := _enemy(&"shieldman", Vector3(0.0, 1.0, -0.2))
	for step in 120:
		enemy.think(DELTA)
		_hero.walk(Vector3.ZERO, DELTA)
		if not _of(FighterStruck).is_empty():
			break
	(_hero.guard as HeroGuard).parry()
	assert_eq(_of(FighterStruck).size(), 1, "struck before the parry")
	assert_eq(_of(WoundTaken).size(), 1, "and wounded")


func test_an_off_arm_wound_shrinks_the_parry_window() -> void:
	var guard := HeroGuard.new(null, _hero.wounds)
	guard.parry()
	var healthy_window := 0
	while guard.is_parrying():
		guard.tick(DELTA)
		healthy_window += 1
	_hero.wounds.add(Wounds.Zone.OFF_ARM, Wounds.Tier.HEAVY)
	for step in 60:
		guard.tick(DELTA)
	guard.parry()
	var wounded_window := 0
	while guard.is_parrying():
		guard.tick(DELTA)
		wounded_window += 1
	assert_lt(wounded_window, healthy_window)


func test_the_whirl_turns_strikes_from_where_the_ball_is() -> void:
	var rig := _rig()
	var guard := HeroGuard.new(rig, _hero.wounds)
	var attacker := _hero.global_position + Vector3(0.0, 0.0, -1.2)
	rig.sim.mode = SwingSim.Mode.SPIN
	rig.sim.spin_rate = rig.sim.spin_rate_max
	var hand := rig.hand_position()
	rig.sim.ball_position = hand + Vector3(0.0, 0.0, -2.0)
	assert_true(guard.whirl_covers(attacker), "the ball is between them")
	rig.sim.ball_position = hand + Vector3(0.0, 0.0, 2.0)
	assert_false(guard.whirl_covers(attacker), "the ball is round the back")
	rig.sim.ball_position = hand + Vector3(0.0, 0.0, -2.0)
	rig.sim.spin_rate = rig.sim.spin_rate_max * 0.3
	assert_false(guard.whirl_covers(attacker), "too slow to shield")


func test_a_dodge_hops_low_along_the_surface_and_plants() -> void:
	var start := _hero.global_position
	assert_true(_hero.dodge(Vector3.RIGHT))
	assert_false(_hero.dodge(Vector3.RIGHT), "airborne")
	var highest := 0.0
	for step in 120:
		_hero.walk(Vector3.ZERO, DELTA)
		highest = maxf(highest, _hero_raft.height_at(_hero.global_position))
		if not _hero.airborne:
			break
	assert_false(_hero.airborne)
	assert_lt(highest, 0.5, "low")
	assert_gt((_hero.global_position - start).dot(Vector3.RIGHT), 1.5, "and quick to cover ground")
	assert_true(_hero.heels_locked(), "lands planted")
	assert_eq(_of(FighterDodged).size(), 1)


func test_a_wounded_chain_arm_slows_and_shortens_the_hand() -> void:
	var rig := _rig()
	rig.set_hand_offset(Vector2(5.0, 0.0))
	var healthy_reach := rig.hand_offset.length()
	_hero.wounds.add(Wounds.Zone.CHAIN_ARM, Wounds.Tier.HEAVY)
	rig.set_hand_offset(Vector2(5.0, 0.0))
	assert_lt(rig.hand_offset.length(), healthy_reach * 0.9)
	rig._physics_process(DELTA)
	assert_gt(rig.sim.spin_spool_seconds, WreckingRig.SPIN_SPOOL_SECONDS, "spins up more slowly")
	assert_gt(rig.sim.aim_wander_degrees, 5.0, "and the launch wanders")


func test_the_ball_wounds_the_enemy_it_hits() -> void:
	var enemy := _enemy(&"thug", Vector3(0.0, 1.0, -0.8))
	var rig := _rig()
	var hits := BallHits.new()
	add_child_autofree(hits)
	hits.set_physics_process(false)
	hits.watch(rig, _hero, _hero_raft)
	rig.sim.ball_position = enemy.global_position + enemy.up() * 1.0 - enemy.right() * 0.6
	rig.sim.ball_velocity = enemy.right() * 12.0
	hits.check(DELTA)
	var wounds := _of(WoundTaken)
	assert_eq(wounds.size(), 1)
	assert_eq((wounds[0] as WoundTaken).walker, enemy)


func test_basic_enemies_rarely_dodge_but_skilled_ones_do() -> void:
	var skilled := _enemy(&"thug", Vector3(0.0, 1.0, -0.8))
	skilled.archetype = skilled.archetype.duplicate()
	skilled.archetype.defence_skill = 1.0
	assert_true(skilled.react_to_ball(skilled.global_position + Vector3(-2.0, 1.0, 0.0)))
	assert_eq(_of(BallEvaded).size(), 1)
	var clumsy := _enemy(&"brute", Vector3(0.6, 1.0, 0.0))
	clumsy.archetype = clumsy.archetype.duplicate()
	clumsy.archetype.defence_skill = 0.0
	assert_false(clumsy.react_to_ball(clumsy.global_position + Vector3(-2.0, 1.0, 0.0)))
	for archetype in EnemyArchetypes.all():
		assert_lt(archetype.defence_skill, 0.35, "%s is a basic fighter" % archetype.id)


func _enemy_winding_up() -> RaftEnemy:
	var enemy := _enemy(&"shieldman", Vector3(0.0, 1.0, -0.2))
	while enemy.state != RaftEnemy.State.WINDUP:
		enemy.think(DELTA)
	return enemy


func test_an_attack_is_imminent_only_near_the_end_of_the_wind_up() -> void:
	var enemy := _enemy_winding_up()
	assert_false(enemy.is_strike_imminent(_hero), "just started")
	while enemy.windup_left() > RaftEnemy.STRIKE_IMMINENT_SECONDS:
		enemy.think(DELTA)
	assert_true(enemy.is_strike_imminent(_hero))
	enemy.hacking_raft = true
	assert_false(enemy.is_strike_imminent(_hero), "aimed at the raft, nothing to parry")


func test_an_attack_that_cannot_reach_is_not_imminent() -> void:
	var enemy := _enemy_winding_up()
	while enemy.windup_left() > RaftEnemy.STRIKE_IMMINENT_SECONDS:
		enemy.think(DELTA)
	enemy.global_position += (enemy.global_position - _hero.global_position).normalized() * enemy.archetype.reach * 2.0
	assert_false(enemy.is_strike_imminent(_hero))
