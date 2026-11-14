extends GutTest
## Enemies fighting each other on their own rafts (`Duel`, stepped by hand), and what each pairing
## should show. Every pairing: both keep facing each other, nobody goes in the water without being
## hit, blows land only within reach, and both fighters act. Then by type: closers paddle in,
## keepers back off when crowded, two keepers hold a wide gap, two closers fight up close, the
## spear lands first against a short weapon, the shield turns the spear, and raft speed decides
## who sets the distance (a faster closer catches a keeper, a faster keeper holds a slow closer off).
##
## Watch any of these: `etk godot --path . res://scenes/dev/duel.tscn -- --duel=shieldman,spearman`.

const SECONDS := 20.0
const KINDS: Array[StringName] = [&"shieldman", &"spearman", &"thug", &"netter", &"brute"]
const CLOSERS: Array[StringName] = [&"shieldman", &"thug", &"brute"]


## Runs a duel and frees it at once, so its rafts and fighters can't bump into the next one.
func _duel(left: StringName, right: StringName, seconds: float = SECONDS) -> DuelLog:
	var duel := Duel.between(left, right)
	add_child(duel)
	duel.run(seconds)
	var log := duel.log
	remove_child(duel)
	duel.free()
	return log


func _name(log: DuelLog, side: int) -> String:
	return String(log.ids[side])


func test_every_pairing_fights_properly() -> void:
	for i in KINDS.size():
		for j in range(i + 1, KINDS.size()):
			var log := _duel(KINDS[i], KINDS[j])
			var pairing := "%s vs %s" % [KINDS[i], KINDS[j]]
			for side in 2:
				assert_gt(log.facing_share(side), 0.8, "%s: %s faced the other %.0f%%" % [pairing, _name(log, side), log.facing_share(side) * 100.0])
				if log.out_at[side] >= 0.0:
					assert_true(log.hit_before_out[side], "%s: %s went in the water unprovoked" % [pairing, _name(log, side)])

			assert_gt(log.thrown[0] + log.thrown[1] + log.nets[0] + log.nets[1], 0, "%s: a stalemate, nobody struck or cast" % pairing)
			for blow in log.blow_distances.size():
				assert_lt(log.blow_distances[blow], log.blow_reaches[blow] * 1.25, "%s: a blow landed from %.2f m with a %.1f m reach" % [pairing, log.blow_distances[blow], log.blow_reaches[blow]])
	

func test_closers_keep_pressing_and_keepers_back_off() -> void:
	for closer in CLOSERS:
		var log := _duel(closer, &"spearman")
		assert_gt(log.closing_share(0), 0.8, "%s paddled in when far (%.0f%%)" % [closer, log.closing_share(0) * 100.0])
		if log.crowded_ticks[1] > 30:
			assert_gt(log.backing_share(1), 0.8, "the spearman backed off when %s crowded him (%.0f%%)" % [closer, log.backing_share(1) * 100.0])


func test_raft_speed_decides_who_sets_the_distance() -> void:
	var pressed := _duel(&"shieldman", &"spearman")
	assert_gt(pressed.closing_share(0), 0.8, "the faster shieldman presses the spear (%.0f%%)" % (pressed.closing_share(0) * 100.0))
	assert_gt(pressed.median_gap(), EnemyArchetypes.shieldman().engage_gap, "but the spear's thrusts shove his raft back off (median gap %.2f m)" % pressed.median_gap())
	var held_off := _duel(&"netter", &"brute")
	assert_gt(held_off.median_gap(), EnemyArchetypes.brute().engage_gap + 1.0, "the faster netter keeps the slow brute off (median gap %.2f m)" % held_off.median_gap())
	assert_gt(held_off.closing_share(1), 0.8, "though the brute keeps pressing (%.0f%%)" % (held_off.closing_share(1) * 100.0))
	assert_gt(held_off.nets[0], 0, "and the netter nets him from range")


func test_two_keepers_hold_a_wide_gap_and_two_closers_fight_close() -> void:
	var keepers := _duel(&"spearman", &"spearman")
	assert_gt(keepers.median_gap(), 0.9, "two spears stay apart (median gap %.2f m)" % keepers.median_gap())
	var closers := _duel(&"thug", &"brute")
	assert_lt(closers.median_gap(), keepers.median_gap() * 0.6, "axes meet, well inside the spears' gap (median gap %.2f m against %.2f m)" % [closers.median_gap(), keepers.median_gap()])


func test_the_spear_lands_first_against_a_closer_that_wont_board() -> void:
	var log := _duel(&"spearman", &"brute")
	assert_gt(log.first_blow[0], 0.0, "the spear landed against the brute")
	if log.first_blow[1] >= 0.0:
		assert_lt(log.first_blow[0], log.first_blow[1], "before the brute did")


func test_reach_comes_in_three_bands_with_the_spear_longest() -> void:
	var bands := {}
	for archetype in EnemyArchetypes.all():
		bands[archetype.id] = archetype.reach_band()
	assert_eq(bands[&"thug"], EnemyArchetype.ReachBand.SHORT)
	assert_eq(bands[&"shieldman"], EnemyArchetype.ReachBand.MEDIUM, "one band short of the spear")
	assert_eq(bands[&"spearman"], EnemyArchetype.ReachBand.LONG)
	for archetype in EnemyArchetypes.all():
		assert_lte(archetype.reach, EnemyArchetypes.spearman().reach, "nobody outreaches the spear")
	assert_gt(EnemyArchetypes.netter().net_range, EnemyArchetypes.spearman().reach, "but a thrown net does")


## The spear punishes the sword, but a spear that keeps missing gets put in the water.
## The sword gets inside the spear's guard by boarding his ball.
func test_a_sword_beats_a_spear_that_keeps_missing() -> void:
	var duel := Duel.between(&"shieldman", &"spearman")
	add_child(duel)
	duel.fighters[1].archetype = duel.fighters[1].archetype.duplicate()
	duel.fighters[1].archetype.accuracy = 0.0
	duel.run(SECONDS * 2.0)
	var log := duel.log
	log.stop()
	remove_child(duel)
	duel.free()
	assert_eq(log.landed[1], 0, "the spear never landed")
	assert_gt(log.boardings[0], 0, "the sword boarded his ball")
	assert_gt(log.out_at[1], 0.0, "and put him in the water")


## Boarded, the spear doesn't give up: he rolls his ball out from under the sword.
func test_a_boarded_spear_fights_for_his_ball() -> void:
	var log := _duel(&"shieldman", &"spearman")
	assert_gt(log.boardings[0], 0, "the sword boarded")
	assert_gt(log.repel_ticks[1], 10, "and the spear rolled his ball to throw him off")
	assert_gt(log.facing_share(1), 0.8, "facing him all the while")


func test_the_sword_boards_the_spear_and_lands_inside_his_guard() -> void:
	var log := _duel(&"shieldman", &"spearman")
	assert_gt(log.boardings[0], 0, "boarded the spear's ball")
	assert_gt(log.landed[0], 0, "and landed blows on him there")
	assert_eq(log.boardings[1], 0, "the spear doesn't board: he keeps his range")


## A shieldman who holds his ground (doesn't board) turns the spear on his shield.
func test_the_shield_turns_the_spear() -> void:
	var duel := Duel.between(&"shieldman", &"spearman")
	add_child(duel)
	duel.fighters[0].archetype = duel.fighters[0].archetype.duplicate()
	duel.fighters[0].archetype.boards = false
	duel.run(SECONDS)
	var log := duel.log
	log.stop()
	remove_child(duel)
	duel.free()
	assert_gt(log.blocked[0], 0, "the shield turned the spear (%d times)" % log.blocked[0])
	assert_gt(log.blocked[0], log.landed[1], "more often than the spear got through")