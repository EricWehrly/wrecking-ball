extends GutTest
## Enemy behaviour and the wave spawner and its caps.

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
	var reach := CombatFixtures.TARGET_RADIUS + enemy.def.attack_range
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
