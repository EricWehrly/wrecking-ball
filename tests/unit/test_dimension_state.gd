extends GutTest

var catalog: DimensionCatalog
var rules: DimensionRules
var state: DimensionState
var unlocked_events: Array[DimensionUnlocked] = []
var switched_events: Array[DimensionSwitched] = []
var lost_events: Array[DimensionLost] = []
var ended_events: Array[DimensionRunEnded] = []


func before_each() -> void:
	unlocked_events.clear()
	switched_events.clear()
	lost_events.clear()
	ended_events.clear()
	catalog = DimensionCatalog.build_default()
	rules = DimensionRules.new()
	state = DimensionState.new(catalog, rules, 42)
	EventBus.subscribe(DimensionUnlocked, _on_unlocked)
	EventBus.subscribe(DimensionSwitched, _on_switched)
	EventBus.subscribe(DimensionLost, _on_lost)
	EventBus.subscribe(DimensionRunEnded, _on_ended)


func after_each() -> void:
	EventBus.reset()


func _on_unlocked(event: DimensionUnlocked) -> void:
	unlocked_events.append(event)


func _on_switched(event: DimensionSwitched) -> void:
	switched_events.append(event)


func _on_lost(event: DimensionLost) -> void:
	lost_events.append(event)


func _on_ended(event: DimensionRunEnded) -> void:
	ended_events.append(event)


func _unlock_america_then_demon() -> void:
	state.record_boss_kill(&"super_cop")
	state.record_boss_kill(&"blue_devil")
	state.record_boss_kill(&"blue_devil")


func test_default_catalog_is_consistent() -> void:
	assert_eq(catalog.validate().size(), 0)


func test_new_state_is_base_only() -> void:
	assert_eq(state.stack, [&"base"] as Array[StringName])
	assert_eq(state.active_id, &"base")
	assert_eq(state.lives(), 0)
	assert_eq(state.total_complexity(), 0)


func test_single_boss_kill_unlocks_and_enters_dimension() -> void:
	var unlocked := state.record_boss_kill(&"super_cop")
	assert_eq(unlocked, &"america_high_school")
	assert_eq(state.active_id, &"america_high_school")
	assert_eq(state.stack.size(), 2)
	assert_eq(unlocked_events.size(), 1)
	assert_eq(unlocked_events[0].dimension_id, &"america_high_school")
	assert_eq(switched_events.size(), 1)
	assert_eq(switched_events[0].reason, DimensionSwitched.Reason.UNLOCK)


func test_condition_not_met_unlocks_nothing() -> void:
	state.set_world_condition(&"lake_frozen")
	assert_eq(state.stack.size(), 1)
	assert_eq(unlocked_events.size(), 0)


func test_unlocks_stack_additively_with_abilities() -> void:
	_unlock_america_then_demon()
	assert_eq(state.stack, [&"base", &"america_high_school", &"demon"] as Array[StringName])
	assert_eq(state.abilities(), [&"dash", &"slam"] as Array[StringName])
	assert_eq(state.total_complexity(), 3)
	assert_eq(state.lives(), 2)


func test_unlock_resets_boss_kill_attempt_but_keeps_world_flags() -> void:
	state.set_world_condition(&"lake_frozen")
	state.record_boss_kill(&"super_cop")
	assert_eq(state.progress.total_boss_kills(), 0)
	assert_true(state.progress.has_world_flag(&"lake_frozen"))


func test_single_boss_unlock_eliminates_all_other_single_boss_locks() -> void:
	state.record_boss_kill(&"super_cop")
	assert_eq(unlocked_events[0].lock_id, &"ahs_single")
	assert_eq(unlocked_events[0].signature, "kill:1")
	var eliminated := unlocked_events[0].eliminated_lock_ids
	assert_true(eliminated.has(&"demon_single"))
	assert_true(eliminated.has(&"wizard_single"))
	assert_false(state.lock_pool.has(&"demon_single"))
	assert_false(state.lock_pool.has(&"wizard_single"))
	assert_true(state.lock_pool.has(&"demon_double"), "different signature survives")


func test_second_single_boss_kill_no_longer_unlocks_anything() -> void:
	state.record_boss_kill(&"super_cop")
	var second := state.record_boss_kill(&"blue_devil")
	assert_eq(second, &"")
	assert_eq(state.stack.size(), 2)


func test_elimination_applies_to_each_signature_in_turn() -> void:
	state.record_boss_kill(&"a")
	state.record_boss_kill(&"b")
	assert_eq(state.record_boss_kill(&"c"), &"demon")
	assert_false(state.lock_pool.has(&"medieval_double"))
	assert_true(state.lock_pool.has(&"medieval_pair"))


func test_most_complex_satisfied_lock_wins() -> void:
	state.progress.record_boss_kill(&"a")
	state.progress.record_boss_kill(&"b")
	assert_eq(state.try_unlock(), &"demon")
	assert_eq(unlocked_events[0].lock_id, &"demon_double")


func test_ties_resolve_in_pool_order_and_eliminate_the_loser() -> void:
	state.set_world_condition(&"torch_lit")
	assert_eq(unlocked_events[0].dimension_id, &"wizard")
	assert_false(state.lock_pool.has(&"rockwell_torch"))


func test_composite_requires_every_part() -> void:
	var timed := catalog.get_lock(&"ahs_timed")
	var progress := DimensionProgress.new()
	progress.record_boss_kill(&"x")
	assert_false(timed.is_satisfied(progress))
	progress.set_world_flag(&"under_time_limit")
	assert_true(timed.is_satisfied(progress))
	assert_eq(timed.signature(), "all(kill:1,world:under_time_limit)")


func test_signature_ignores_order_and_dimension() -> void:
	var first := LockDef.boss_combination(&"a", &"demon", [&"y", &"x"] as Array[StringName])
	var second := LockDef.boss_combination(&"b", &"wizard", [&"x", &"y"] as Array[StringName])
	assert_eq(first.signature(), second.signature())
	var other := LockDef.boss_combination(&"c", &"wizard", [&"x", &"z"] as Array[StringName])
	assert_ne(first.signature(), other.signature())


func test_free_switching_among_unlocked() -> void:
	_unlock_america_then_demon()
	assert_true(state.switch_to(&"base"))
	assert_eq(state.active_id, &"base")
	assert_false(state.switch_to(&"wizard"), "locked dimensions cannot be entered")
	assert_false(state.switch_to(&"base"), "already active")
	assert_true(state.switch_relative(1))
	assert_eq(state.active_id, &"america_high_school")
	assert_true(state.switch_relative(1))
	assert_false(state.switch_relative(1), "no wrap past the top")
	assert_false(state.switch_relative(-5))


func test_reset_to_base_keeps_the_stack() -> void:
	_unlock_america_then_demon()
	switched_events.clear()
	assert_true(state.reset_to_base())
	assert_eq(state.active_id, &"base")
	assert_eq(state.lives(), 2)
	assert_eq(switched_events[0].reason, DimensionSwitched.Reason.RESET)


func test_lose_plane_most_recent() -> void:
	_unlock_america_then_demon()
	var lost := state.lose_plane()
	assert_eq(lost, &"demon")
	assert_eq(state.stack, [&"base", &"america_high_school"] as Array[StringName])
	assert_eq(state.active_id, &"america_high_school", "active falls to the next lower plane")
	assert_eq(lost_events[0].reason, DimensionLost.Reason.DEATH)
	assert_eq(lost_events[0].lives_remaining, 1)
	assert_eq(switched_events.back().reason, DimensionSwitched.Reason.LOSS)


func test_losing_a_plane_above_the_active_one_keeps_active() -> void:
	_unlock_america_then_demon()
	state.switch_to(&"america_high_school")
	switched_events.clear()
	state.lose_plane()
	assert_eq(state.active_id, &"america_high_school")
	assert_eq(switched_events.size(), 0)


func test_lose_plane_returns_its_lock_to_the_pool() -> void:
	_unlock_america_then_demon()
	state.lose_plane()
	assert_true(state.lock_pool.has(&"demon_double"))
	assert_false(state.active_locks.has(&"demon"))


func test_lose_plane_random_is_seeded() -> void:
	rules.loss_policy = DimensionRules.LossPolicy.RANDOM
	var picks: Array[StringName] = []
	for run in 2:
		var run_state := DimensionState.new(catalog, rules, 7)
		for lock_id: StringName in [&"ahs_single", &"demon_double", &"wizard_torch", &"medieval_pair"]:
			run_state.unlock_with_lock(lock_id)
		picks.append(run_state.lose_plane())
	assert_eq(picks[0], picks[1])
	assert_ne(picks[0], &"")


func test_death_with_no_planes_ends_the_run() -> void:
	assert_eq(state.lose_plane(), &"")
	assert_true(state.is_game_over)
	assert_eq(ended_events.size(), 1)
	assert_eq(state.record_boss_kill(&"x"), &"", "frozen after game over")
	assert_eq(state.lose_plane(), &"")
	assert_eq(ended_events.size(), 1)


func test_cycle_lock_changes_content_tier_and_returns_old_lock() -> void:
	state.record_boss_kill(&"x")
	assert_eq(state.active_lock_of(&"america_high_school").id, &"ahs_single")
	assert_eq(state.content_tier(&"america_high_school"), 1)
	assert_true(state.cycle_lock(&"america_high_school"))
	assert_eq(state.active_lock_of(&"america_high_school").id, &"ahs_timed")
	assert_eq(state.content_tier(&"america_high_school"), 2)
	assert_true(state.lock_pool.has(&"ahs_single"))
	assert_false(state.lock_pool.has(&"ahs_timed"))


func test_cycle_lock_with_explicit_target_and_wraparound() -> void:
	state.record_boss_kill(&"x")
	assert_false(state.cycle_lock(&"america_high_school", &"wizard_torch"), "not this dimension's lock")
	assert_true(state.cycle_lock(&"america_high_school", &"ahs_timed"))
	assert_true(state.cycle_lock(&"america_high_school"), "cycles back to the returned lock")
	assert_eq(state.active_lock_of(&"america_high_school").id, &"ahs_single")
	assert_false(state.cycle_lock(&"wizard"), "locked dimensions cannot be cycled")


func test_cycle_lock_can_require_the_condition() -> void:
	rules.cycle_requires_condition = true
	state.record_boss_kill(&"x")
	assert_false(state.cycle_lock(&"america_high_school"))
	state.progress.record_boss_kill(&"x")
	state.progress.set_world_flag(&"under_time_limit")
	assert_true(state.cycle_lock(&"america_high_school"))


func test_variant_switch_sacrifices_original_and_keeps_complexity() -> void:
	state.record_boss_kill(&"x")
	var before := state.total_complexity()
	assert_false(state.switch_variant(&"america_high_school", &"america_haunted"), "needs the world condition")
	state.set_world_condition(&"spooky_moon")
	assert_true(state.switch_variant(&"america_high_school", &"america_haunted"))
	assert_eq(state.total_complexity(), before)
	assert_eq(state.stack, [&"base", &"america_haunted"] as Array[StringName])
	assert_eq(state.active_id, &"america_haunted")
	assert_true(state.sacrificed.has(&"america_high_school"))
	assert_eq(state.active_lock_of(&"america_haunted").id, &"ahs_single", "slot keeps its lock")
	assert_eq(switched_events.back().reason, DimensionSwitched.Reason.VARIANT)


func test_sacrificed_original_cannot_come_back() -> void:
	state.record_boss_kill(&"x")
	state.set_world_condition(&"spooky_moon")
	state.switch_variant(&"america_high_school", &"america_haunted")
	assert_false(state.switch_variant(&"america_haunted", &"america_high_school"), "originals are not variants")
	state.lose_plane()
	assert_false(state.unlock_with_lock(&"ahs_single"))


func test_variant_must_belong_to_the_slot() -> void:
	state.record_boss_kill(&"x")
	state.set_world_condition(&"dam_broken")
	assert_false(state.switch_variant(&"america_high_school", &"demon_flooded"))
	assert_false(state.switch_variant(&"base", &"america_haunted"))


func test_unreachable_dimensions_are_reported() -> void:
	assert_eq(state.unreachable_dimensions().size(), 0)
	for lock_id in [&"rockwell_garden", &"rockwell_torch"]:
		state.lock_pool.erase(lock_id)
	assert_eq(state.unreachable_dimensions(), [&"norman_rockwell"] as Array[StringName])


func test_serialization_round_trip_preserves_everything() -> void:
	rules.loss_policy = DimensionRules.LossPolicy.RANDOM
	_unlock_america_then_demon()
	state.set_world_condition(&"spooky_moon")
	state.cycle_lock(&"america_high_school")
	state.switch_variant(&"america_high_school", &"america_haunted")
	state.switch_to(&"base")
	state.tick(30.0)
	var data := state.to_dict()

	var restored := DimensionState.from_dict(data, catalog, rules)
	assert_not_null(restored)
	assert_eq(restored.to_dict(), data)
	assert_eq(restored.stack, state.stack)
	assert_eq(restored.active_id, &"base")
	assert_eq(restored.rng.randi(), state.rng.randi(), "rng stream continues identically")
	assert_eq(restored.lose_plane(), state.lose_plane())


func test_serialization_survives_json() -> void:
	_unlock_america_then_demon()
	state.switch_to(&"base")
	state.tick(12.5)
	var through_json: Dictionary = JSON.parse_string(JSON.stringify(state.to_dict()))
	var restored := DimensionState.from_dict(through_json, catalog, rules)
	assert_eq(restored.stack, state.stack)
	assert_eq(restored.lock_pool, state.lock_pool)
	assert_almost_eq(restored.erosion_of(&"demon"), state.erosion_of(&"demon"), 0.00001)
	assert_eq(restored.rng.state, state.rng.state)


func test_from_dict_rejects_unknown_version_and_drops_unknown_ids() -> void:
	assert_null(DimensionState.from_dict({"version": 99}, catalog))
	var data := state.to_dict()
	data["stack"] = ["base", "removed_dimension"]
	var restored := DimensionState.from_dict(data, catalog)
	assert_eq(restored.stack, [&"base"] as Array[StringName])


func test_enemy_sets_are_tiered_data() -> void:
	var demon := catalog.get_dimension(&"demon")
	assert_eq(demon.enemy_sets_for_tier(2), [&"skeletons", &"vampires"] as Array[StringName])
	assert_eq(demon.enemy_sets_for_tier(99).size(), 3)
