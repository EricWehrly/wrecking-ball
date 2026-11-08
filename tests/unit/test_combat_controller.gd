extends GutTest
## The aggregate controller: one targeting pass per tick, shots assigned to guns by socket direction and cadence,
## damage resolved by the controller, cost that does not grow with the gun count.

var _arena: CombatFixtures.Arena
var _died: Array[EnemyDied] = []


func before_each() -> void:
	_died.clear()
	_arena = CombatFixtures.arena(self)


func after_each() -> void:
	EventBus.unsubscribe(EnemyDied, _on_enemy_died)


func _lone_enemy_health_after(ticks: int, direction: Vector3, gun_spec: CombatGunSpec, health: float = 1000.0) -> float:
	CombatFixtures.gun_facing(_arena, direction, gun_spec)
	var enemy := CombatFixtures.enemy_at(_arena, direction.normalized() * 5.0, CombatFixtures.still_def(health))
	CombatFixtures.run_ticks(_arena, ticks)
	return enemy.health


# --- who fires: socket direction, range, damage ---

func test_a_gun_facing_the_enemy_fires_and_damages_it() -> void:
	var spec := CombatFixtures.spec(CombatFixtures.PISTOL)
	var remaining := _lone_enemy_health_after(2, Vector3.RIGHT, spec, 100.0)
	assert_eq(remaining, 100.0 - spec.damage, "tick 2 is the first quarter-note tick: one shot of the spec's damage")


func test_a_gun_facing_away_does_not_fire() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.LEFT)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0)
	CombatFixtures.run_ticks(_arena, 8)
	assert_eq(enemy.health, enemy.def.max_health)
	assert_eq(_arena.combat.shots_total, 0)


func test_the_cone_is_the_guns_own_data() -> void:
	var fires_with_cone := {10.0: false, 60.0: true}
	for degrees in fires_with_cone:
		var arena := CombatFixtures.arena(self)
		var spec := CombatFixtures.spec(CombatFixtures.PISTOL)
		spec.cone_degrees = degrees
		CombatFixtures.gun_facing(arena, Vector3(1, 1, 0), spec)
		var enemy := CombatFixtures.enemy_at(arena, Vector3.RIGHT * 5.0)
		CombatFixtures.run_ticks(arena, 2)
		assert_eq(enemy.health < enemy.def.max_health, fires_with_cone[degrees], "a gun about 45 degrees off, cone %s" % degrees)
		CombatFixtures.dispose(arena)


func test_an_enemy_beyond_the_guns_range_is_left_alone() -> void:
	var spec := CombatFixtures.spec(CombatFixtures.PISTOL)
	spec.max_range = 3.0
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT, spec)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0)
	CombatFixtures.run_ticks(_arena, 4)
	assert_eq(enemy.health, enemy.def.max_health)


func test_longer_ranged_guns_reach_what_shorter_ones_cannot() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT, CombatFixtures.spec(CombatFixtures.PISTOL))
	CombatFixtures.gun_facing(_arena, Vector3(1, 0.2, 0.2), CombatFixtures.spec(CombatFixtures.RIFLE))
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 20.0)
	CombatFixtures.run_ticks(_arena, 1)
	assert_eq(_arena.combat.shots_total, 1, "only the rifle (range 22) reaches 20 m; the pistol (14) does not")
	assert_lt(enemy.health, enemy.def.max_health)


func test_a_plain_gun_spec_fires_with_the_controllers_default_numbers() -> void:
	var gun := Gun.new()
	_arena.world.add_child(gun)
	_arena.rig.attach_now(gun, 0, true)
	var direction := _arena.rig.socket_local_position(0).normalized()
	var enemy := CombatFixtures.enemy_at(_arena, direction * 4.0)
	CombatFixtures.run_ticks(_arena, 2)
	assert_lt(enemy.health, enemy.def.max_health)


# --- cadence ---

func test_cadence_decides_which_ticks_a_gun_fires_on() -> void:
	var cases := {
		BeatClock.Cadence.WHOLE: [8],
		BeatClock.Cadence.HALF: [4, 8],
		BeatClock.Cadence.QUARTER: [2, 4, 6, 8],
		BeatClock.Cadence.EIGHTH: [1, 2, 3, 4, 5, 6, 7, 8],
	}
	for cadence in cases:
		var arena := CombatFixtures.arena(self)
		var spec := CombatFixtures.spec(CombatFixtures.PISTOL)
		spec.cadence = cadence
		spec.damage = 1.0
		CombatFixtures.gun_facing(arena, Vector3.RIGHT, spec)
		var enemy := CombatFixtures.enemy_at(arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
		var fired_on: Array[int] = []
		var before := enemy.health
		for tick in range(1, 9):
			CombatFixtures.run_ticks(arena, 1)
			if enemy.health < before:
				fired_on.append(tick)
				before = enemy.health
		assert_eq(fired_on, cases[cadence], "cadence %s" % BeatClock.cadence_name(cadence))
		CombatFixtures.dispose(arena)


func test_guns_of_the_same_cadence_fire_on_the_same_tick() -> void:
	for direction in [Vector3.RIGHT, Vector3(1, 0.3, 0), Vector3(1, 0, 0.3), Vector3(1, -0.3, 0)]:
		CombatFixtures.gun_facing(_arena, direction)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 1)
	assert_eq(_arena.combat.shots_last_tick, 0, "quarter-note guns are silent on an odd tick")
	CombatFixtures.run_ticks(_arena, 1)
	assert_eq(_arena.combat.shots_last_tick, 4, "and all four fire together on the next")


func test_a_slower_beat_slows_every_gun() -> void:
	_arena.combat.beat_seconds = 4.0
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	_arena.combat.advance(0.5)
	assert_eq(enemy.health, 1000.0, "half a second of a 4 s beat is one tick: the quarter-note gun waits for tick 2")
	_arena.combat.advance(0.5)
	assert_lt(enemy.health, 1000.0)


# --- target choice ---

func test_the_nearest_enemy_ranks_first_with_equal_threat() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var far := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 12.0)
	var near := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 4.0)
	_arena.combat._refresh_gun_extents()
	var picks := _arena.combat._select_targets(get_tree().get_nodes_in_group(Enemy.GROUP))
	assert_eq(picks[0].enemy, near)
	assert_eq(picks[1].enemy, far)


func test_a_high_enough_threat_outranks_distance() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 4.0, CombatFixtures.still_def(20.0, 0.0))
	var dangerous := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 12.0, CombatFixtures.still_def(20.0, 5.0))
	_arena.combat._refresh_gun_extents()
	var picks := _arena.combat._select_targets(get_tree().get_nodes_in_group(Enemy.GROUP))
	assert_eq(picks[0].enemy, dangerous)


func test_weights_are_data() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var near := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 4.0, CombatFixtures.still_def(20.0, 0.0))
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 12.0, CombatFixtures.still_def(20.0, 5.0))
	_arena.combat.targeting = _arena.combat.targeting.duplicate()
	_arena.combat.targeting.threat_weight = 0.0
	_arena.combat._refresh_gun_extents()
	var picks := _arena.combat._select_targets(get_tree().get_nodes_in_group(Enemy.GROUP))
	assert_eq(picks[0].enemy, near, "with threat weighted out, distance decides")


func test_enemies_ahead_of_the_ball_are_preferred() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	_arena.ball.freeze = false
	_arena.ball.linear_velocity = Vector3(0, 0, -6)
	var behind := CombatFixtures.enemy_at(_arena, Vector3(0, 0, 8))
	var ahead := CombatFixtures.enemy_at(_arena, Vector3(0, 0, -8))
	_arena.combat.targeting = _arena.combat.targeting.duplicate()
	_arena.combat.targeting.facing_weight = 2.0
	_arena.combat._refresh_gun_extents()
	var picks := _arena.combat._select_targets(get_tree().get_nodes_in_group(Enemy.GROUP))
	assert_eq(picks[0].enemy, ahead)
	assert_eq(picks[1].enemy, behind)


func test_one_pass_keeps_only_max_targets() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	for index in 12:
		CombatFixtures.enemy_at(_arena, Vector3(3.0 + index, 0, 0))
	_arena.combat._refresh_gun_extents()
	var picks := _arena.combat._select_targets(get_tree().get_nodes_in_group(Enemy.GROUP))
	assert_eq(picks.size(), _arena.combat.targeting.max_targets)
	for index in picks.size() - 1:
		assert_gte(picks[index].score, picks[index + 1].score, "best first")


func test_enemies_out_of_every_guns_range_are_not_candidates() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 80.0)
	_arena.combat._refresh_gun_extents()
	assert_eq(_arena.combat._select_targets(get_tree().get_nodes_in_group(Enemy.GROUP)).size(), 0)


# --- shot assignment ---

func test_overkill_leaves_surplus_guns_unassigned() -> void:
	for index in 8:
		CombatFixtures.gun_facing(_arena, Vector3(1, 0.05 * index, 0.03 * index))
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(7.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(_arena.combat.shots_last_tick, 2, "two 4-damage pistol shots kill a 7 hp enemy; the other six hold fire")
	assert_true(enemy.dead)


func test_surplus_guns_are_used_on_the_next_target() -> void:
	for index in 8:
		CombatFixtures.gun_facing(_arena, Vector3(1, 0.05 * index, 0.03 * index))
	var first := CombatFixtures.enemy_at(_arena, Vector3(5, 0, 0.2), CombatFixtures.still_def(7.0))
	var second := CombatFixtures.enemy_at(_arena, Vector3(5, 0, -0.2), CombatFixtures.still_def(7.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_true(first.dead and second.dead)
	assert_eq(_arena.combat.shots_last_tick, 4)


func test_a_gun_is_assigned_at_most_once_per_tick() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	for index in 4:
		CombatFixtures.enemy_at(_arena, Vector3(5, 0, 0.3 * index), CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(_arena.combat.shots_last_tick, 1)


func test_shots_are_assigned_to_exactly_the_guns_facing_the_target() -> void:
	GunLoadout.add_guns(_arena.ball, _arena.rig, 60, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 6.0, CombatFixtures.still_def(100000.0))
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	var cone := CombatFixtures.spec(CombatFixtures.PISTOL).cone_cos()
	var expected := 0
	for socket_index in lattice.size():
		if _arena.rig.socket_occupant(socket_index) != null and lattice.directions[socket_index].dot(Vector3.RIGHT) >= cone:
			expected += 1
	CombatFixtures.run_ticks(_arena, 2)
	assert_gt(expected, 3, "the fixture should have several guns facing the target")
	assert_eq(_arena.combat.shots_last_tick, expected)
	assert_eq(enemy.health, 100000.0 - expected * 4.0)


func test_the_ball_turning_changes_which_guns_fire() -> void:
	var gun_at_right := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var gun_at_left := CombatFixtures.gun_facing(_arena, Vector3.LEFT)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(_arena.combat.shots_last_tick, 1)
	_arena.ball.rotate_y(PI)
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(_arena.combat.shots_last_tick, 1, "still one gun faces the enemy after half a turn, but the other one")
	assert_eq(enemy.health, 1000.0 - 8.0)
	assert_not_null(gun_at_right.get_node_or_null("Presentation"))
	assert_not_null(gun_at_left.get_node_or_null("Presentation"))


func test_no_enemies_or_no_guns_is_a_quiet_tick() -> void:
	CombatFixtures.run_ticks(_arena, 4)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0)
	CombatFixtures.run_ticks(_arena, 4)
	assert_eq(_arena.combat.shots_total, 0)
	assert_eq(_arena.combat.physics_queries_total, 0, "nothing to aim with, so nothing is cast")


# --- cost does not scale per gun ---

func _queries_per_beat_with(gun_count: int) -> int:
	var arena := CombatFixtures.arena(self)
	GunLoadout.add_guns(arena.ball, arena.rig, gun_count, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	for index in 10:
		var angle := TAU * index / 10.0
		CombatFixtures.enemy_at(arena, Vector3(cos(angle), 0, sin(angle)) * 7.0, CombatFixtures.still_def(1000000.0))
	CombatFixtures.run_ticks(arena, BeatClock.TICKS_PER_BEAT)
	var queries := arena.combat.physics_queries_total
	CombatFixtures.dispose(arena)
	return queries


func test_physics_queries_per_beat_do_not_grow_with_the_gun_count() -> void:
	var few := _queries_per_beat_with(5)
	var many := _queries_per_beat_with(100)
	var most := _queries_per_beat_with(300)
	assert_eq(few, many)
	assert_eq(many, most)
	assert_eq(many, _arena.combat.targeting.max_targets * BeatClock.TICKS_PER_BEAT, "max_targets rays on each of the 8 ticks")


func test_queries_are_bounded_by_targets_even_with_a_crowd() -> void:
	GunLoadout.add_guns(_arena.ball, _arena.rig, 50, CombatFixtures.spec_list(CombatFixtures.PISTOL))
	for index in 40:
		CombatFixtures.enemy_at(_arena, Vector3(4.0 + index * 0.2, 0, index % 5), CombatFixtures.still_def(1000000.0))
	CombatFixtures.run_ticks(_arena, 1)
	assert_lte(_arena.combat.physics_queries_last_tick, _arena.combat.targeting.max_targets)


func test_line_of_sight_off_means_no_queries_at_all() -> void:
	_arena.combat.line_of_sight_mask = 0
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(_arena.combat.physics_queries_total, 0)
	assert_lt(enemy.health, 1000.0)


func test_a_wall_between_the_ball_and_the_enemy_blocks_the_shot() -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 4, 6)
	shape.shape = box
	wall.add_child(shape)
	_arena.world.add_child(wall)
	wall.global_position = Vector3(3, 0, 0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var hidden := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 6.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(hidden.health, 1000.0, "the wall is in the way")
	assert_eq(_arena.combat.physics_queries_last_tick, 1)


# --- projectiles ---

func test_a_projectile_gun_hits_only_after_the_travel_time() -> void:
	var cannon := CombatFixtures.spec(CombatFixtures.CANNON)
	cannon.projectile_speed = 10.0
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT, cannon)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 6.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 4)
	assert_eq(_arena.combat.projectiles.count(), 1, "half-note cannon fires on tick 4 and the shell is in the air")
	assert_eq(enemy.health, 1000.0)
	_arena.combat.advance(0.3)
	assert_eq(enemy.health, 1000.0, "still flying: about 0.6 s to cover 6 m")
	_arena.combat.advance(0.5)
	assert_eq(enemy.health, 1000.0 - cannon.damage)
	assert_eq(_arena.combat.projectiles.count(), 0)


func test_a_projectile_leads_a_moving_target() -> void:
	var cannon := CombatFixtures.spec(CombatFixtures.CANNON)
	cannon.projectile_speed = 10.0
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT, cannon)
	var mover := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 6.0, CombatFixtures.still_def(1000.0))
	mover.velocity = Vector3(0, 0, 2.0)
	CombatFixtures.run_ticks(_arena, 4)
	var steps := 40
	for _step in steps:
		mover.global_position += mover.velocity * 0.02
		_arena.combat.advance(0.02)
	assert_eq(mover.health, 1000.0 - cannon.damage, "aimed at where it will be, not where it was")


func test_a_projectile_misses_a_target_that_swerves() -> void:
	var cannon := CombatFixtures.spec(CombatFixtures.CANNON)
	cannon.projectile_speed = 10.0
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT, cannon)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 6.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 4)
	enemy.global_position = Vector3(6, 0, 5)
	_arena.combat.advance(1.0)
	assert_eq(enemy.health, 1000.0)


func test_a_projectile_whose_target_died_does_nothing() -> void:
	var cannon := CombatFixtures.spec(CombatFixtures.CANNON)
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT, cannon)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 6.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 4)
	enemy.take_damage(5000.0)
	_arena.combat.advance(2.0)
	assert_eq(_arena.combat.projectiles.count(), 0)


# --- presentation only on the guns ---

func test_a_fired_gun_plays_a_flash_and_has_no_collision_of_its_own() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	var presentation := gun.get_node("Presentation") as GunPresentation
	assert_true(presentation.is_flashing())
	assert_eq(_arena.combat.fx.tracer_count(), 1)
	for node in gun.find_children("*", "CollisionObject3D", true, false):
		fail_test("a gun must not own a physics object: %s" % node)
	for node in gun.find_children("*", "CollisionShape3D", true, false):
		fail_test("a gun must not own a collision shape: %s" % node)
	assert_null(gun.collision_node, "visual-only mode: nothing physical either")


func test_the_flash_ends() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	var presentation := gun.get_node("Presentation") as GunPresentation
	presentation._process(GunPresentation.FLASH_SECONDS + 0.01)
	assert_false(presentation.is_flashing())


func test_a_hitscan_hit_spawns_one_spark_for_the_whole_volley() -> void:
	for index in 5:
		CombatFixtures.gun_facing(_arena, Vector3(1, 0.04 * index, 0))
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_eq(_arena.combat.shots_last_tick, 5)
	assert_eq(_arena.combat.fx.spark_count(), 1)


func test_shots_per_second_tracks_the_recent_rate() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(100000.0))
	for _frame in 64:
		_arena.combat.advance(1.0 / 64.0)
	assert_almost_eq(_arena.combat.shots_per_second, 2.0, 0.01, "a quarter-note gun on a 2 s beat is 2 shots a second")


# --- damage and death ---

func _on_enemy_died(event: EnemyDied) -> void:
	_died.append(event)


func test_damage_kills_and_announces_once() -> void:
	EventBus.subscribe(EnemyDied, _on_enemy_died)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3(5, 0, 0), CombatFixtures.still_def(10.0))
	assert_false(enemy.take_damage(4.0))
	assert_true(enemy.take_damage(7.0))
	assert_false(enemy.take_damage(7.0), "already dead")
	assert_eq(_died.size(), 1)
	assert_eq(_died[0].enemy, enemy)
	assert_false(enemy.is_in_group(Enemy.GROUP))


func test_a_dead_enemy_is_no_longer_a_target() -> void:
	CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	var enemy := CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_true(enemy.dead)
	var shots := _arena.combat.shots_total
	CombatFixtures.run_ticks(_arena, 8)
	assert_eq(_arena.combat.shots_total, shots)


func test_the_controller_is_the_only_thing_that_aims() -> void:
	var gun := CombatFixtures.gun_facing(_arena, Vector3.RIGHT)
	assert_false(gun.is_processing(), "a gun runs no per-frame code of its own")
	assert_false(gun.is_physics_processing())
	CombatFixtures.enemy_at(_arena, Vector3.RIGHT * 5.0, CombatFixtures.still_def(1000.0))
	CombatFixtures.run_ticks(_arena, 2)
	assert_false(gun.is_physics_processing())
