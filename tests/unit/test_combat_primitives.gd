extends GutTest
## The pure pieces under the controller: beat clock, socket cone, projectile field, bond field, drop rule.


func _any_socket(_index: int) -> bool:
	return true


# --- BeatClock ---

func test_a_beat_is_eight_ticks() -> void:
	var clock := BeatClock.new()
	clock.beat_seconds = 2.0
	assert_almost_eq(clock.tick_seconds(), 0.25, 1e-6)
	var ticks := 0
	for _frame in 128:
		ticks += clock.advance(1.0 / 64.0)
	assert_eq(ticks, 8, "two seconds of 60 Hz frames is one 2 s beat")
	assert_eq(clock.beat_number(), 1)


func test_cadences_group_into_whole_half_quarter_eighth_of_the_beat() -> void:
	var fired := {}
	for cadence in BeatClock.Cadence.values():
		fired[cadence] = []
		for tick in range(1, BeatClock.TICKS_PER_BEAT + 1):
			if BeatClock.is_due(cadence, tick):
				fired[cadence].append(tick)
	assert_eq(fired[BeatClock.Cadence.WHOLE], [8])
	assert_eq(fired[BeatClock.Cadence.HALF], [4, 8])
	assert_eq(fired[BeatClock.Cadence.QUARTER], [2, 4, 6, 8])
	assert_eq(fired[BeatClock.Cadence.EIGHTH], [1, 2, 3, 4, 5, 6, 7, 8])


func test_every_gun_of_one_cadence_is_due_on_the_same_ticks() -> void:
	for tick in range(1, 33):
		assert_eq(BeatClock.is_due(BeatClock.Cadence.QUARTER, tick), tick % 2 == 0)


func test_changing_the_beat_rescales_the_tick() -> void:
	var clock := BeatClock.new()
	clock.beat_seconds = 1.0
	assert_almost_eq(clock.tick_seconds(), 0.125, 1e-6)
	assert_eq(clock.advance(0.125), 1)


func test_the_beat_cannot_shrink_below_a_floor() -> void:
	var clock := BeatClock.new()
	clock.beat_seconds = 0.0
	assert_eq(clock.beat_seconds, BeatClock.MIN_BEAT_SECONDS)


func test_a_long_hitch_replays_a_bounded_number_of_ticks_but_keeps_phase() -> void:
	var clock := BeatClock.new()
	var processed := clock.advance(60.0)
	assert_eq(processed, BeatClock.MAX_TICKS_PER_ADVANCE)
	assert_eq(clock.tick_index, 240, "60 s at 0.25 s per tick: skipped ticks still count")


func test_beat_phase_runs_zero_to_one() -> void:
	var clock := BeatClock.new()
	clock.advance(1.0)
	assert_almost_eq(clock.beat_phase(), 0.5, 1e-4)


# --- SocketCone ---

func _sockets_outside_band(lattice: GunSocketLattice, direction: Vector3, half_angle: float) -> int:
	var band := SocketCone.index_band(lattice, direction, half_angle)
	var missed := 0
	for index in lattice.size():
		if lattice.directions[index].dot(direction) >= cos(half_angle) and (index < band.x or index > band.y):
			missed += 1
	return missed


func test_cone_band_holds_every_socket_inside_the_cone() -> void:
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var missed := 0
	for _case in 40:
		var direction := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized()
		missed += _sockets_outside_band(lattice, direction, rng.randf_range(0.1, 1.4))
	assert_eq(missed, 0, "no socket inside a cone may fall outside its index band")


func test_cone_band_at_a_pole_still_covers_the_cone() -> void:
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	assert_eq(_sockets_outside_band(lattice, Vector3.UP, 0.5) + _sockets_outside_band(lattice, Vector3.DOWN, 0.5), 0)


func test_a_cone_near_a_pole_scans_few_sockets_but_one_at_the_equator_scans_many() -> void:
	var lattice := GunSocketLattice.for_capacity(GunRig.SOCKET_CAPACITY)
	var polar := SocketCone.index_band(lattice, Vector3.UP, deg_to_rad(30.0))
	assert_lt(polar.y - polar.x + 1, lattice.size() / 4)
	var equatorial := SocketCone.index_band(lattice, Vector3.RIGHT, deg_to_rad(30.0))
	assert_lt(equatorial.y - equatorial.x + 1, lattice.size(), "never more than the lattice")
	assert_gt(equatorial.y - equatorial.x + 1, lattice.size() / 3, "the height band is wide at the equator: documented in FIRST_FIGHT.md")


# --- ProjectileField ---

func test_a_projectile_lands_on_its_destination_after_its_flight_time() -> void:
	var field := ProjectileField.new()
	field.launch(Vector3.ZERO, Vector3(10, 0, 0), 2.0, Vector3.ZERO, 5.0, ProjectileField.Side.PLAYER, null)
	assert_eq(field.advance(1.9).size(), 0)
	assert_eq(field.count(), 1)
	var landed := field.advance(0.2)
	assert_eq(landed.size(), 1)
	assert_eq(field.count(), 0)
	assert_almost_eq(landed[0].position.x, 10.0, 0.05)
	assert_eq(landed[0].damage, 5.0)


func test_an_arcing_projectile_rises_above_the_straight_line_and_still_lands() -> void:
	var field := ProjectileField.new()
	var gravity := Vector3(0, -9.8, 0)
	field.launch(Vector3.ZERO, Vector3(10, 0, 0), 2.0, gravity, 1.0, ProjectileField.Side.ENEMY, null)
	field.advance(1.0)
	assert_gt(field.position_of(0).y, 1.0, "mid-flight it is well above the line between the ends")
	var landed := field.advance(1.05)
	assert_almost_eq(landed[0].position.distance_to(Vector3(10, 0, 0)), 0.0, 0.05)


func test_removing_a_landed_projectile_keeps_the_others_on_course() -> void:
	var field := ProjectileField.new()
	field.launch(Vector3.ZERO, Vector3(1, 0, 0), 0.1, Vector3.ZERO, 1.0, ProjectileField.Side.PLAYER, null)
	field.launch(Vector3.ZERO, Vector3(0, 0, 20), 2.0, Vector3.ZERO, 2.0, ProjectileField.Side.PLAYER, null)
	field.launch(Vector3.ZERO, Vector3(0, 30, 0), 3.0, Vector3.ZERO, 3.0, ProjectileField.Side.PLAYER, null)
	var landed := field.advance(0.5)
	assert_eq(landed.size(), 1)
	assert_eq(field.count(), 2)
	var landed_later := field.advance(1.6)
	assert_eq(landed_later.size(), 1)
	assert_eq(landed_later[0].damage, 2.0)
	assert_almost_eq(field.position_of(0).y, 0.5 / 3.0 * 30.0 + 1.6 / 3.0 * 30.0, 0.1)


func test_a_full_field_refuses_more_projectiles() -> void:
	var field := ProjectileField.new()
	field.max_count = 2
	assert_true(field.launch(Vector3.ZERO, Vector3.ONE, 1.0, Vector3.ZERO, 1.0, ProjectileField.Side.PLAYER, null))
	assert_true(field.launch(Vector3.ZERO, Vector3.ONE, 1.0, Vector3.ZERO, 1.0, ProjectileField.Side.PLAYER, null))
	assert_false(field.launch(Vector3.ZERO, Vector3.ONE, 1.0, Vector3.ZERO, 1.0, ProjectileField.Side.PLAYER, null))


func test_a_freed_target_lands_as_null() -> void:
	var field := ProjectileField.new()
	var target := Node3D.new()
	field.launch(Vector3.ZERO, Vector3.ONE, 0.1, Vector3.ZERO, 1.0, ProjectileField.Side.PLAYER, target)
	target.free()
	assert_null(field.advance(1.0)[0].target)


# --- BondField ---

func test_bond_field_tracks_totals() -> void:
	var field := BondField.new()
	var first := autofree(Gun.new()) as Gun
	var second := autofree(Gun.new()) as Gun
	field.register(first, 30.0)
	field.register(second, 20.0)
	assert_eq(field.total, 50.0)
	assert_eq(field.maximum_total, 50.0)
	assert_eq(field.weaken(first, 12.0), 18.0)
	assert_eq(field.total, 38.0)
	assert_almost_eq(field.ratio_of(first), 0.6, 1e-5)
	field.forget(second)
	assert_eq(field.total, 18.0)
	assert_eq(field.maximum_total, 30.0)


func test_a_bond_cannot_go_below_zero_and_total_stays_consistent() -> void:
	var field := BondField.new()
	var gun := autofree(Gun.new()) as Gun
	field.register(gun, 10.0)
	assert_eq(field.weaken(gun, 99.0), 0.0)
	assert_eq(field.total, 0.0)


func test_restore_all_brings_every_bond_back() -> void:
	var field := BondField.new()
	var gun := autofree(Gun.new()) as Gun
	field.register(gun, 10.0)
	field.weaken(gun, 7.0)
	field.restore_all()
	assert_eq(field.strength_of(gun), 10.0)
	assert_eq(field.total, 10.0)


func test_registering_twice_does_not_double_count() -> void:
	var field := BondField.new()
	var gun := autofree(Gun.new()) as Gun
	field.register(gun, 10.0)
	field.register(gun, 10.0)
	assert_eq(field.total, 10.0)
	assert_eq(field.count(), 1)


# --- DropRule ---

func _rule(chance: float, weights: PackedFloat32Array) -> DropRule:
	var rule := DropRule.new()
	rule.chance = chance
	rule.guns = [CombatFixtures.spec(CombatFixtures.PISTOL), CombatFixtures.spec(CombatFixtures.RIFLE)]
	rule.weights = weights
	return rule


func test_a_zero_chance_rule_never_drops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var rule := _rule(0.0, PackedFloat32Array())
	for _draw in 50:
		assert_null(rule.pick(rng))


func test_a_certain_rule_always_drops_one_of_its_guns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var rule := _rule(1.0, PackedFloat32Array())
	for _draw in 50:
		assert_true(rule.guns.has(rule.pick(rng)))


func test_weights_decide_which_gun() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rule := _rule(1.0, PackedFloat32Array([3.0, 1.0]))
	var pistols := 0
	for _draw in 2000:
		if rule.pick(rng) == rule.guns[0]:
			pistols += 1
	assert_almost_eq(pistols / 2000.0, 0.75, 0.05)


func test_a_zero_weight_gun_never_drops() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var rule := _rule(1.0, PackedFloat32Array([0.0, 1.0]))
	for _draw in 200:
		assert_eq(rule.pick(rng), rule.guns[1])


func test_the_same_seed_gives_the_same_drops() -> void:
	var rule := _rule(0.6, PackedFloat32Array([1.0, 1.0]))
	var first := RandomNumberGenerator.new()
	var second := RandomNumberGenerator.new()
	first.seed = 99
	second.seed = 99
	for _draw in 30:
		assert_eq(rule.pick(first), rule.pick(second))
