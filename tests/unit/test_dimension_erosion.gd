extends GutTest

var catalog: DimensionCatalog
var rules: DimensionRules
var state: DimensionState
var warnings: Array[ErosionWarning] = []
var lost_events: Array[DimensionLost] = []


func before_each() -> void:
	warnings.clear()
	lost_events.clear()
	catalog = DimensionCatalog.build_default()
	rules = DimensionRules.new()
	rules.erosion_full_seconds = 100.0
	rules.erosion_acceleration = 0.5
	rules.erosion_recovery_rate = 2.0
	rules.warning_threshold = 0.6
	rules.warning_rearm_margin = 0.1
	state = DimensionState.new(catalog, rules, 1)
	state.unlock_with_lock(&"ahs_single")
	state.unlock_with_lock(&"demon_double")
	state.reset_to_base()
	EventBus.subscribe(ErosionWarning, _on_warning)
	EventBus.subscribe(DimensionLost, _on_lost)


func after_each() -> void:
	EventBus.reset()


func _on_warning(event: ErosionWarning) -> void:
	warnings.append(event)


func _on_lost(event: DimensionLost) -> void:
	lost_events.append(event)


func _warning_count(dimension_id: StringName) -> int:
	var count := 0
	for warning in warnings:
		if warning.dimension_id == dimension_id:
			count += 1
	return count


func test_curve_matches_formula() -> void:
	assert_almost_eq(DimensionErosion.curve(10.0, rules), 0.105, 0.00001)
	assert_almost_eq(DimensionErosion.curve(0.0, rules), 0.0, 0.00001)
	assert_eq(DimensionErosion.curve(1000.0, rules), 1.0)


func test_erosion_scales_with_distance() -> void:
	state.tick(10.0)
	assert_almost_eq(state.erosion_of(&"america_high_school"), 0.105, 0.0001, "one plane away")
	assert_almost_eq(state.erosion_of(&"demon"), 0.22, 0.0001, "two planes away")


func test_erosion_accelerates_with_time() -> void:
	state.tick(10.0)
	var first_ten := state.erosion_of(&"america_high_school")
	state.tick(10.0)
	var second_ten := state.erosion_of(&"america_high_school") - first_ten
	assert_gt(second_ten, first_ten)


func test_result_is_independent_of_tick_size() -> void:
	var fine := DimensionState.new(catalog, rules, 1)
	fine.unlock_with_lock(&"ahs_single")
	fine.reset_to_base()
	for step in 200:
		fine.tick(0.1)
	var coarse := DimensionState.new(catalog, rules, 1)
	coarse.unlock_with_lock(&"ahs_single")
	coarse.reset_to_base()
	coarse.tick(20.0)
	assert_almost_eq(fine.erosion_of(&"america_high_school"), coarse.erosion_of(&"america_high_school"), 0.0001)


func test_active_and_lower_dimensions_do_not_erode() -> void:
	state.switch_to(&"america_high_school")
	state.tick(50.0)
	assert_eq(state.erosion_of(&"america_high_school"), 0.0)
	assert_gt(state.erosion_of(&"demon"), 0.0, "still above the active plane")


func test_time_in_a_higher_dimension_recovers_exposure() -> void:
	state.tick(20.0)
	var eroded := state.erosion_of(&"america_high_school")
	state.switch_to(&"demon")
	state.tick(5.0)
	assert_lt(state.erosion_of(&"america_high_school"), eroded)
	state.tick(100.0)
	assert_eq(state.erosion_of(&"america_high_school"), 0.0, "exposure floors at zero")


func test_warning_fires_once_when_threshold_is_crossed() -> void:
	state.tick(40.0)
	assert_eq(_warning_count(&"america_high_school"), 0)
	state.tick(20.0)
	assert_eq(_warning_count(&"america_high_school"), 1)
	assert_gte(warnings.back().erosion, 0.6)
	state.tick(1.0)
	assert_eq(_warning_count(&"america_high_school"), 1, "not repeated while still at risk")
	assert_true(state.at_risk().has(&"america_high_school"))


func test_warning_rearms_after_recovery() -> void:
	state.tick(55.0)
	assert_eq(_warning_count(&"america_high_school"), 1)
	state.switch_to(&"america_high_school")
	state.tick(100.0)
	state.reset_to_base()
	state.tick(55.0)
	assert_eq(_warning_count(&"america_high_school"), 2)


func test_dimension_is_lost_when_fully_eroded() -> void:
	state.tick(37.0)
	assert_eq(lost_events.size(), 1, "two planes away erodes faster: demon goes first")
	assert_eq(lost_events[0].dimension_id, &"demon")
	assert_eq(lost_events[0].reason, DimensionLost.Reason.EROSION)
	assert_eq(lost_events[0].lives_remaining, 1)
	assert_false(state.is_unlocked(&"demon"))
	assert_true(state.is_unlocked(&"america_high_school"))
	assert_false(state.abilities().has(&"slam"))


func test_loss_returns_the_lock_to_the_pool() -> void:
	state.tick(100.0)
	assert_true(state.lock_pool.has(&"demon_double"))
	assert_eq(state.stack, [&"base"] as Array[StringName])
	assert_eq(state.lives(), 0)
	assert_false(state.is_game_over, "erosion never ends the run")


func test_erosion_is_deterministic() -> void:
	var first := _run_scripted_session()
	var second := _run_scripted_session()
	assert_eq(first, second)


func test_exposure_follows_a_variant_switch() -> void:
	state.tick(20.0)
	var before := state.erosion_of(&"america_high_school")
	state.set_world_condition(&"spooky_moon")
	state.switch_variant(&"america_high_school", &"america_haunted")
	assert_almost_eq(state.erosion_of(&"america_haunted"), before, 0.00001)
	assert_eq(state.erosion_of(&"america_high_school"), 0.0)


func test_non_positive_delta_is_ignored() -> void:
	state.tick(0.0)
	state.tick(-5.0)
	assert_eq(state.elapsed, 0.0)
	assert_eq(state.erosion_of(&"demon"), 0.0)


func _run_scripted_session() -> Dictionary:
	rules.loss_policy = DimensionRules.LossPolicy.RANDOM
	var run := DimensionState.new(catalog, rules, 99)
	run.unlock_with_lock(&"ahs_single")
	run.unlock_with_lock(&"demon_double")
	run.unlock_with_lock(&"wizard_torch")
	run.reset_to_base()
	for step in 30:
		run.tick(1.7)
		if step == 10:
			run.switch_to(&"demon")
		if step == 20:
			run.lose_plane()
	return run.to_dict()
