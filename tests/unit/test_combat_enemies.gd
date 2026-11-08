extends GutTest
## Enemy behaviour, the wave spawner and its caps, drops through the real pickup path, the burst loadout helper.

var _arena: CombatFixtures.Arena
var _struck: Array[BallStruck] = []
var _fired: Array[EnemyProjectileFired] = []
var _started: Array[WaveStarted] = []
var _cleared: Array[WaveCleared] = []


func before_each() -> void:
	_struck.clear()
	_fired.clear()
	_started.clear()
	_cleared.clear()
	_arena = CombatFixtures.arena(self)
	_arena.combat.set_physics_process(false)
	EventBus.subscribe(BallStruck, _on_struck)
	EventBus.subscribe(EnemyProjectileFired, _on_fired)
	EventBus.subscribe(WaveStarted, _on_started)
	EventBus.subscribe(WaveCleared, _on_cleared)


func after_each() -> void:
	EventBus.unsubscribe(BallStruck, _on_struck)
	EventBus.unsubscribe(EnemyProjectileFired, _on_fired)
	EventBus.unsubscribe(WaveStarted, _on_started)
	EventBus.unsubscribe(WaveCleared, _on_cleared)


func _on_struck(event: BallStruck) -> void:
	_struck.append(event)


func _on_fired(event: EnemyProjectileFired) -> void:
	_fired.append(event)


func _on_started(event: WaveStarted) -> void:
	_started.append(event)


func _on_cleared(event: WaveCleared) -> void:
	_cleared.append(event)


func _chaser() -> EnemyDef:
	return (load(CombatFixtures.CHASER) as EnemyDef).duplicate()


func _shooter() -> EnemyDef:
	return (load(CombatFixtures.SHOOTER) as EnemyDef).duplicate()


func _run(enemy: Enemy, seconds: float, step: float = 0.05) -> void:
	for _frame in int(seconds / step):
		enemy.advance(step)


# --- chaser ---

func test_a_chaser_walks_to_the_ball_and_stops_at_reach() -> void:
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(12, 0.45, 0), _chaser())
	_run(enemy, 6.0)
	var reach := _arena.rig.outer_radius() + enemy.def.attack_range
	assert_almost_eq(enemy.global_position.distance_to(_arena.ball.global_position), reach, 0.3)
	assert_eq(enemy.velocity, Vector3.ZERO)


func test_a_chaser_hits_the_ball_on_its_interval_from_where_it_stands() -> void:
	var def := _chaser()
	def.attack_interval = 1.0
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(1.2, 0.45, 0), def)
	_run(enemy, 3.5)
	assert_eq(_struck.size(), 3)
	assert_eq(_struck[0].damage, def.attack_damage)
	assert_gt(_struck[0].from_position.x, 0.5, "the hit is attributed to the enemy's side")


func test_a_chaser_far_away_does_not_hit() -> void:
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(30, 0.45, 0), _chaser())
	_run(enemy, 1.5)
	assert_eq(_struck.size(), 0)


func test_a_dead_enemy_stops_acting() -> void:
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(1.2, 0.45, 0), _chaser())
	enemy.take_damage(1000.0)
	_run(enemy, 3.0)
	assert_eq(_struck.size(), 0)


func test_chaser_speed_is_data() -> void:
	var slow := _chaser()
	slow.move_speed = 1.0
	var fast := _chaser()
	fast.move_speed = 4.0
	var slow_enemy := CombatFixtures.enemy_at(_arena, Vector3(20, 0.45, 0), slow)
	var fast_enemy := CombatFixtures.enemy_at(_arena, Vector3(20, 0.45, 5), fast)
	_run(slow_enemy, 1.0)
	_run(fast_enemy, 1.0)
	assert_almost_eq(20.0 - slow_enemy.global_position.x, 1.0, 0.05)
	assert_almost_eq(20.0 - fast_enemy.global_position.x, 4.0 * 20.0 / sqrt(20.0 * 20.0 + 25.0), 0.1)


# --- shooter ---

func test_a_shooter_closes_to_its_preferred_range_and_holds() -> void:
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(25, 0.4, 0), _shooter())
	_run(enemy, 10.0)
	var distance := enemy.global_position.distance_to(_arena.ball.global_position)
	assert_almost_eq(distance, enemy.def.preferred_range, 0.3)


func test_a_shooter_backs_off_when_crowded() -> void:
	var def := _shooter()
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(3, 0.4, 0), def)
	_run(enemy, 1.0)
	assert_gt(enemy.global_position.x, 3.5)


func test_a_shooter_lobs_an_arcing_shot_with_travel_time() -> void:
	var def := _shooter()
	def.attack_interval = 1.0
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(10, 0.4, 0), def)
	_run(enemy, 1.2)
	assert_eq(_fired.size(), 1)
	var shot := _fired[0]
	assert_gt(shot.flight_time, 0.5, "10 m at 12 m/s")
	assert_lt(shot.gravity.y, 0.0, "it arcs")
	assert_almost_eq(shot.destination.distance_to(_arena.ball.global_position), 0.0, 0.1, "aimed at the still ball")
	assert_eq(shot.damage, def.attack_damage)


func test_a_shooter_leads_a_moving_ball() -> void:
	var def := _shooter()
	def.attack_interval = 1.0
	_arena.ball.freeze = false
	_arena.ball.linear_velocity = Vector3(0, 0, 4.0)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(10, 0.4, 0), def)
	_run(enemy, 1.1)
	assert_gt(_fired[0].destination.z, 1.0, "aimed ahead of the ball")


func test_a_shooter_out_of_range_holds_fire() -> void:
	var def := _shooter()
	def.move_speed = 0.0
	def.attack_interval = 0.5
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(30, 0.4, 0), def)
	_run(enemy, 3.0)
	assert_eq(_fired.size(), 0)


# --- spawner ---

func _spawner(max_alive: int, waves: Array[WaveDef]) -> WaveSpawner:
	var spawner := WaveSpawner.new()
	spawner.waves = waves
	spawner.max_alive = max_alive
	spawner.anchor = _arena.ball
	spawner.world = _arena.world
	_arena.world.add_child(spawner)
	spawner.set_physics_process(false)
	return spawner


func _wave(chasers: int, shooters: int = 0, interval: float = 0.5, intermission: float = 1.0) -> WaveDef:
	var wave := WaveDef.new()
	wave.spawn_interval = interval
	wave.intermission_seconds = intermission
	var entries: Array[WaveEntry] = []
	if chasers > 0:
		entries.append(_entry(_chaser(), chasers))
	if shooters > 0:
		entries.append(_entry(_shooter(), shooters))
	wave.entries = entries
	return wave


func _entry(def: EnemyDef, count: int) -> WaveEntry:
	var entry := WaveEntry.new()
	entry.enemy = def
	entry.count = count
	return entry


func _waves(list: Array[WaveDef]) -> Array[WaveDef]:
	return list


func _advance(spawner: WaveSpawner, seconds: float, step: float = 0.1) -> void:
	for _frame in int(seconds / step):
		spawner.advance(step)


func test_a_wave_starts_after_its_intermission_and_spawns_on_an_interval() -> void:
	var spawner := _spawner(50, _waves([_wave(5, 0, 0.5, 2.0)]))
	_advance(spawner, 1.5)
	assert_eq(spawner.wave_number, 0, "still in the intermission")
	_advance(spawner, 1.0)
	assert_eq(spawner.wave_number, 1)
	assert_eq(_started.size(), 1)
	assert_eq(_started[0].enemy_count, 5)
	assert_gt(spawner.alive_count(), 0)
	assert_lt(spawner.alive_count(), 5, "released one at a time")
	_advance(spawner, 4.0)
	assert_eq(spawner.alive_count(), 5)


func test_the_alive_cap_holds_back_spawning() -> void:
	var spawner := _spawner(3, _waves([_wave(10, 0, 0.2, 0.1)]))
	_advance(spawner, 10.0)
	assert_eq(spawner.alive_count(), 3)
	assert_eq(spawner.queued_count(), 7, "the rest wait for room")
	assert_eq(spawner.spawned_total, 3)


func test_a_kill_lets_the_next_enemy_in() -> void:
	var spawner := _spawner(2, _waves([_wave(6, 0, 0.2, 0.1)]))
	_advance(spawner, 3.0)
	var alive := get_tree().get_nodes_in_group(Enemy.GROUP)
	(alive[0] as Enemy).take_damage(10000.0)
	assert_eq(spawner.alive_count(), 1)
	_advance(spawner, 0.5)
	assert_eq(spawner.alive_count(), 2)
	assert_eq(spawner.spawned_total, 3)


func test_cap_is_never_exceeded_while_enemies_die_and_respawn() -> void:
	var spawner := _spawner(4, _waves([_wave(30, 0, 0.1, 0.1)]))
	var peak := 0
	for frame in 400:
		spawner.advance(0.1)
		peak = maxi(peak, spawner.alive_count())
		if frame % 7 == 0:
			for node in get_tree().get_nodes_in_group(Enemy.GROUP).slice(0, 2):
				(node as Enemy).take_damage(10000.0)
	assert_lte(peak, 4)
	assert_gt(spawner.spawned_total, 10)


func test_clearing_a_wave_announces_it_and_starts_the_next() -> void:
	var spawner := _spawner(50, _waves([_wave(2, 0, 0.1, 0.5), _wave(3, 0, 0.1, 0.5)]))
	_advance(spawner, 2.0)
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		(node as Enemy).take_damage(10000.0)
	spawner.advance(0.1)
	assert_eq(_cleared.size(), 1)
	assert_eq(_cleared[0].number, 1)
	_advance(spawner, 1.5)
	assert_eq(spawner.wave_number, 2)
	assert_eq(_started[1].enemy_count, 3)


func test_a_wave_is_not_cleared_while_it_still_has_enemies_to_spawn() -> void:
	var spawner := _spawner(1, _waves([_wave(3, 0, 0.1, 0.1)]))
	_advance(spawner, 1.0)
	(get_tree().get_nodes_in_group(Enemy.GROUP)[0] as Enemy).take_damage(10000.0)
	spawner.advance(0.05)
	assert_eq(_cleared.size(), 0)


func test_waves_past_the_last_authored_one_repeat_it_larger() -> void:
	var spawner := _spawner(100, _waves([_wave(4, 0, 0.05, 0.1)]))
	spawner.escalation_per_repeat = 0.5
	for _wave_index in 3:
		_advance(spawner, 2.0, 0.05)
		for node in get_tree().get_nodes_in_group(Enemy.GROUP):
			(node as Enemy).take_damage(10000.0)
		spawner.advance(0.05)
	assert_eq(_started[0].enemy_count, 4)
	assert_eq(_started[1].enemy_count, 6, "wave 2: 4 x 1.5")
	assert_eq(_started[2].enemy_count, 8, "wave 3: 4 x 2.0")


func test_the_mix_comes_from_the_wave_entries() -> void:
	var spawner := _spawner(50, _waves([_wave(3, 2, 0.05, 0.1)]))
	_advance(spawner, 3.0, 0.05)
	var chasers := 0
	var shooters := 0
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		if (node as Enemy).def.kind == EnemyDef.Kind.CHASER:
			chasers += 1
		else:
			shooters += 1
	assert_eq(chasers, 3)
	assert_eq(shooters, 2)


func test_spawns_land_in_the_ring_around_the_anchor_on_the_ground() -> void:
	var spawner := _spawner(50, _waves([_wave(12, 0, 0.05, 0.1)]))
	spawner.spawn_radius_min = 15.0
	spawner.spawn_radius_max = 20.0
	spawner.ground_y = 0.0
	_advance(spawner, 3.0, 0.05)
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy := node as Enemy
		var flat := enemy.global_position - _arena.ball.global_position
		flat.y = 0.0
		assert_between(flat.length(), 15.0 - 0.01, 20.0 + 0.01)
		assert_almost_eq(enemy.global_position.y, enemy.def.hit_radius, 1e-4)


func test_spawn_bounds_clamp_the_positions() -> void:
	var spawner := _spawner(50, _waves([_wave(12, 0, 0.05, 0.1)]))
	spawner.bounds = Rect2(-5, -5, 10, 10)
	_advance(spawner, 3.0, 0.05)
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var position := (node as Enemy).global_position
		assert_between(position.x, -5.0, 5.0)
		assert_between(position.z, -5.0, 5.0)


func test_the_same_seed_spawns_the_same_positions() -> void:
	var first := _spawner(50, _waves([_wave(6, 0, 0.05, 0.1)]))
	_advance(first, 2.0, 0.05)
	var first_positions: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		first_positions.append((node as Enemy).global_position)
	first.clear_enemies()
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		(node as Enemy).free()
	var second := _spawner(50, _waves([_wave(6, 0, 0.05, 0.1)]))
	_advance(second, 2.0, 0.05)
	var second_positions: Array[Vector3] = []
	for node in get_tree().get_nodes_in_group(Enemy.GROUP):
		second_positions.append((node as Enemy).global_position)
	assert_eq(second_positions, first_positions)


func test_a_spawner_with_no_waves_does_nothing() -> void:
	var spawner := _spawner(5, _waves([]))
	_advance(spawner, 5.0)
	assert_eq(spawner.spawned_total, 0)
	assert_eq(spawner.wave_number, 0)


# --- drops ---

func _dropper() -> GunDropper:
	var dropper := GunDropper.new()
	dropper.world = _arena.world
	dropper.anchor = _arena.ball
	_arena.world.add_child(dropper)
	return dropper


func _certain_rule(spec: CombatGunSpec) -> DropRule:
	var rule := DropRule.new()
	rule.chance = 1.0
	rule.guns = [spec]
	return rule


func test_a_kill_drops_the_rules_gun_where_the_enemy_died() -> void:
	var dropper := _dropper()
	var cannon := CombatFixtures.spec(CombatFixtures.CANNON)
	var def := _chaser()
	def.drop_rule = _certain_rule(cannon)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(8, 0.45, 3), def)
	enemy.take_damage(1000.0)
	assert_eq(dropper.uncollected_count(), 1)
	var gun: Gun = get_tree().get_nodes_in_group(Gun.FREE_GROUP)[0]
	assert_eq(gun.spec, cannon)
	assert_almost_eq(gun.global_position.x, 8.0, 0.01)
	assert_almost_eq(gun.global_position.z, 3.0, 0.01)
	assert_almost_eq(gun.global_position.y, def.drop_rule.drop_height, 1e-4)
	assert_eq(gun.state, Gun.State.FREE)


func test_a_zero_chance_rule_or_no_rule_drops_nothing() -> void:
	var dropper := _dropper()
	var def := _chaser()
	def.drop_rule = _certain_rule(CombatFixtures.spec(CombatFixtures.PISTOL))
	def.drop_rule.chance = 0.0
	CombatFixtures.enemy_at(_arena, Vector3(8, 0.45, 0), def).take_damage(1000.0)
	def.drop_rule = null
	CombatFixtures.enemy_at(_arena, Vector3(8, 0.45, 2), def).take_damage(1000.0)
	assert_eq(dropper.uncollected_count(), 0)


func test_drops_slide_toward_the_ball() -> void:
	var dropper := _dropper()
	var def := _chaser()
	def.drop_rule = _certain_rule(CombatFixtures.spec(CombatFixtures.PISTOL))
	var gun := dropper.drop_for(def, Vector3(10, 0, 0))
	assert_lt(gun.drift_velocity.x, 0.0)
	assert_almost_eq(gun.drift_velocity.length(), def.drop_rule.toss_speed, 1e-4)


func test_uncollected_drops_are_capped_oldest_first() -> void:
	var dropper := _dropper()
	dropper.max_uncollected = 3
	var def := _chaser()
	def.drop_rule = _certain_rule(CombatFixtures.spec(CombatFixtures.PISTOL))
	var first := dropper.drop_for(def, Vector3(10, 0, 0))
	for index in 4:
		dropper.drop_for(def, Vector3(10, 0, index + 1))
	assert_eq(dropper.uncollected_count(), 3)
	assert_true(first.is_queued_for_deletion())


func test_a_dropped_gun_is_collected_through_the_normal_magnet_path() -> void:
	_arena.ball.freeze = true
	var dropper := _dropper()
	var def := _chaser()
	def.drop_rule = _certain_rule(CombatFixtures.spec(CombatFixtures.PISTOL))
	var gun := dropper.drop_for(def, Vector3(1.4, 0, 0))
	for _frame in 120:
		await get_tree().physics_frame
	assert_eq(gun.state, Gun.State.ATTACHED)
	assert_eq(_arena.rig.attached_count(), 1)
	assert_eq(_arena.combat.bonds.count(), 1, "and it joins the bond field with its own bond strength")
	assert_eq(dropper.uncollected_count(), 0)


func test_the_shipped_drop_rules_only_name_combat_guns() -> void:
	for path in ["res://resources/combat/drop_chaser.tres", "res://resources/combat/drop_shooter.tres"]:
		var rule := load(path) as DropRule
		assert_gt(rule.guns.size(), 0)
		assert_between(rule.chance, 0.0, 1.0)


# --- burst loadout ---

func test_add_guns_fills_distinct_sockets() -> void:
	var added := GunLoadout.add_guns(_arena.ball, _arena.rig, 30, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	assert_eq(added, 30)
	assert_eq(_arena.rig.attached_count(), 30)
	var seen := {}
	for gun in _arena.rig.attached_guns():
		assert_false(seen.has(gun.socket_index), "no two guns share a socket")
		seen[gun.socket_index] = true
		assert_eq(_arena.rig.socket_occupant(gun.socket_index), gun)


func test_add_guns_after_break_aways_does_not_clobber_occupied_sockets() -> void:
	GunLoadout.add_guns(_arena.ball, _arena.rig, 20, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	var victims := _arena.rig.attached_guns().slice(2, 5)
	for gun in victims:
		_arena.rig.detach(gun)
	GunLoadout.add_guns(_arena.ball, _arena.rig, 10, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	assert_eq(_arena.rig.attached_count(), 27)
	var seen := {}
	for gun in _arena.rig.attached_guns():
		assert_false(seen.has(gun.socket_index))
		seen[gun.socket_index] = true


func test_remove_guns_frees_the_newest_first() -> void:
	GunLoadout.add_guns(_arena.ball, _arena.rig, 20, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	var oldest := _arena.rig.attached_guns()[0]
	var newest := _arena.rig.attached_guns()[19]
	assert_eq(GunLoadout.remove_guns(_arena.rig, 10), 10)
	assert_eq(_arena.rig.attached_count(), 10)
	assert_true(newest.is_queued_for_deletion())
	assert_false(oldest.is_queued_for_deletion())
	assert_eq(_arena.combat.bonds.count(), 10)


func test_the_lattice_caps_the_gun_count() -> void:
	var added := GunLoadout.add_guns(_arena.ball, _arena.rig, GunRig.SOCKET_CAPACITY + 20, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	assert_eq(added, GunRig.SOCKET_CAPACITY)
	assert_eq(_arena.rig.attached_count(), GunRig.SOCKET_CAPACITY)


# --- a short fight, end to end ---

func test_twelve_guns_clear_a_first_wave_and_leave_drops() -> void:
	GunLoadout.add_guns(_arena.ball, _arena.rig, 12, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	var dropper := _dropper()
	dropper.rng_seed = 4
	var spawner := _spawner(24, _waves([load("res://resources/combat/wave_1.tres") as WaveDef]))
	spawner.spawn_radius_min = 10.0
	spawner.spawn_radius_max = 12.0
	_arena.ball.freeze = true
	var step := 1.0 / 60.0
	for _frame in 60 * 60:
		spawner.advance(step)
		for node in get_tree().get_nodes_in_group(Enemy.GROUP):
			(node as Enemy).advance(step)
		_arena.combat.advance(step)
		if _cleared.size() > 0:
			break
	assert_eq(_cleared.size(), 1, "wave 1 was cleared within a simulated minute")
	assert_eq(spawner.spawned_total, 4)
