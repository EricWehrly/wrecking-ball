extends GutTest
## Fights read as deliberate rather than chaotic: fighters square up at their ring distance, circle
## each other's ball, wait for (or make) an opening, and back off after an exchange. Measured with
## `DuelLog` over a spread of pairings and two seeds, and held to the targets below. Before the
## pacing work (2026-11-14) the same runs measured: circling 0% of raft travel, 2.20 s per strike,
## 66% of strikes into an opening, 2.6 bumps and 27.3 shakes a minute, bouts of 11.6 s.
##
## Watch one: `etk godot --path . res://scenes/dev/duel.tscn -- --duel=thug,shieldman`.

const SECONDS := 20.0
const SEEDS: Array[int] = [11, 23]
const PAIRINGS: Array[Array] = [
	[&"thug", &"shieldman"], [&"shieldman", &"spearman"], [&"spearman", &"brute"],
	[&"thug", &"brute"], [&"shieldman", &"brute"], [&"thug", &"spearman"],
]
const MIN_CIRCLING_SHARE := 0.4
const MIN_SECONDS_BETWEEN_STRIKES := 2.5
const MIN_OPENING_SHARE := 0.85
const MAX_BUMPS_PER_MINUTE := 2.0
const MAX_SHAKES_PER_MINUTE := 18.0
const MIN_MEAN_BOUT_SECONDS := 12.0

var _logs: Array[DuelLog] = []


func before_all() -> void:
	_logs.clear()
	for pair in PAIRINGS:
		for seed_value in SEEDS:
			var duel := Duel.between(pair[0], pair[1], seed_value)
			add_child(duel)
			duel.run(SECONDS)
			duel.log.stop()
			_logs.append(duel.log)
			remove_child(duel)
			duel.free()
	gut.p(_table())


func _table() -> String:
	var lines: Array[String] = ["pairing                circle  s/strike  opening  bumps/min  shakes/min  bout s"]
	for log in _logs:
		lines.append("%-22s %5.0f%%  %7.2f  %6.0f%%  %9.1f  %10.1f  %6.1f  %s" % [
			"%s v %s" % [log.ids[0], log.ids[1]], log.circling_share() * 100.0, log.seconds_per_strike(),
			log.opening_share() * 100.0, log.bumps_per_minute(), log.shakes_per_minute(), log.bout_seconds(), _out_note(log)])
	lines.append("%-22s %5.0f%%  %7.2f  %6.0f%%  %9.1f  %10.1f  %6.1f" % ["mean", _mean(&"circling_share") * 100.0, _mean(&"seconds_per_strike"),
		_mean(&"opening_share") * 100.0, _mean(&"bumps_per_minute"), _mean(&"shakes_per_minute"), _mean(&"bout_seconds")])
	var kinds := {}
	for log in _logs:
		for kind: int in log.opening_kinds:
			var label: String = EnemyTactics.Opening.keys()[kind]
			kinds[label] = int(kinds.get(label, 0)) + int(log.opening_kinds[kind])
	lines.append("wind-ups by opening: %s" % kinds)
	return "\n".join(lines)


func _out_note(log: DuelLog) -> String:
	for side in 2:
		if log.out_at[side] >= 0.0:
			return "%s in%s" % [log.ids[side], "" if log.hit_before_out[side] else " UNPROVOKED"]
	return ""


func _mean(metric: StringName) -> float:
	var total := 0.0
	for log in _logs:
		total += float(log.call(metric))
	return total / float(_logs.size())


func test_fighters_circle_rather_than_charge_straight_in() -> void:
	assert_gt(_mean(&"circling_share"), MIN_CIRCLING_SHARE, "share of raft travel spent circling\n" + _table())


func test_strikes_are_spaced_out() -> void:
	assert_gt(_mean(&"seconds_per_strike"), MIN_SECONDS_BETWEEN_STRIKES, "seconds between one fighter's strikes\n" + _table())


func test_most_strikes_go_into_an_opening() -> void:
	assert_gt(_mean(&"opening_share"), MIN_OPENING_SHARE, "share of strikes thrown into an opening\n" + _table())


func test_balls_bump_and_shake_less() -> void:
	assert_lt(_mean(&"bumps_per_minute"), MAX_BUMPS_PER_MINUTE, "rider-shoving bumps per minute\n" + _table())
	assert_lt(_mean(&"shakes_per_minute"), MAX_SHAKES_PER_MINUTE, "raft shakes per minute\n" + _table())


func test_bouts_last() -> void:
	assert_gt(_mean(&"bout_seconds"), MIN_MEAN_BOUT_SECONDS, "seconds until someone goes in the water\n" + _table())
