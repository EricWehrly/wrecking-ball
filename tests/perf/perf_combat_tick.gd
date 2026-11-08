extends GutTest
## Cost of one combat beat tick against gun count, for docs/FIRST_FIGHT.md. Not part of the regular suite (the `perf_`
## prefix keeps GUT from collecting it). Pure CPU time of `CombatController._fire_tick`: no rendering, no ball physics.
## Run: etk test --test-path res://tests/perf/perf_combat_tick.gd -gconfig=
## Environment: COMBAT_PERF_COUNTS (default 0,10,50,100,200,400), COMBAT_PERF_ENEMIES (default 12),
## COMBAT_PERF_SAMPLES (ticks per row, default 160).

const DEFAULT_COUNTS := "0,10,50,100,200,400"
const FULL_VOLLEY_TICK := 8

var _rows: Array[Dictionary] = []


func test_combat_tick_cost() -> void:
	var enemy_count := int(_env("COMBAT_PERF_ENEMIES", "12"))
	var samples := int(_env("COMBAT_PERF_SAMPLES", "160"))
	for count in _int_list(_env("COMBAT_PERF_COUNTS", DEFAULT_COUNTS)):
		var row := _measure(count, enemy_count, samples)
		_rows.append(row)
		print("COMBATPERF ", JSON.stringify(row))
	assert_gt(_rows.size(), 0)


func _measure(gun_count: int, enemy_count: int, samples: int) -> Dictionary:
	var arena := CombatFixtures.arena(self)
	var mix: Array[GunSpec] = [
		CombatFixtures.spec(CombatFixtures.PISTOL), CombatFixtures.spec(CombatFixtures.PISTOL),
		CombatFixtures.spec(CombatFixtures.RIFLE), CombatFixtures.spec(CombatFixtures.CANNON),
	]
	GunLoadout.add_guns(arena.ball, arena.rig, gun_count, mix)
	for index in enemy_count:
		var angle := TAU * index / enemy_count
		var def := CombatFixtures.still_def(1.0e9)
		CombatFixtures.enemy_at(arena, Vector3(cos(angle), 0.0, sin(angle)) * 9.0, def)
	var ordinary: Array[int] = []
	var volley: Array[int] = []
	var tick_seconds := arena.combat.clock.tick_seconds()
	for sample in samples:
		var started := Time.get_ticks_usec()
		arena.combat.advance(tick_seconds)
		var elapsed := Time.get_ticks_usec() - started
		if arena.combat.clock.tick_index % BeatClock.TICKS_PER_BEAT == 0:
			volley.append(elapsed)
		else:
			ordinary.append(elapsed)
	var row := {
		"guns": gun_count, "enemies": enemy_count,
		"tick_us_median": _median(ordinary), "volley_tick_us_median": _median(volley),
		"shots_last_tick": arena.combat.shots_last_tick, "rays_per_tick": arena.combat.physics_queries_last_tick,
	}
	CombatFixtures.dispose(arena)
	return row


func _median(values: Array[int]) -> int:
	if values.is_empty():
		return 0
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


func _int_list(text: String) -> Array[int]:
	var result: Array[int] = []
	for part in text.split(","):
		result.append(int(part))
	return result


func _env(name: String, fallback: String) -> String:
	var value := OS.get_environment(name)
	return value if value != "" else fallback
