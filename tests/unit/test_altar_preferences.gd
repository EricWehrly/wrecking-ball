extends GutTest

const RIFLE_STOCK := 0
const RIFLE_BARREL := 1
const RIFLE_GRIP := 2
const RIFLE_FOREGRIP := 3
const RIFLE_RAIL_TOP := 4
const RIFLE_RAIL_UNDER := 5

var catalog: GunCatalog
var prefs: ComponentPreferences


func before_each() -> void:
	catalog = AltarFixtures.placeholder()
	prefs = ComponentPreferences.new(catalog.body(&"rifle"), catalog)


func test_placeholder_catalog_has_no_authoring_problems() -> void:
	assert_eq(catalog.problems(), PackedStringArray())


func test_empty_preferences_resolve_to_body_defaults() -> void:
	var config := prefs.resolve([])
	assert_eq(config.pick(&"barrel"), &"barrel_long")
	assert_eq(config.pick(&"rail_under"), &"")
	assert_eq(config.resolutions[RIFLE_BARREL].outcome, SlotResolution.Outcome.BODY_DEFAULT)
	assert_eq(config.resolutions[RIFLE_RAIL_UNDER].outcome, SlotResolution.Outcome.UNFILLED)


func test_first_choice_wins_when_in_stock() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	prefs.insert(RIFLE_BARREL, &"barrel_long")
	var config := prefs.resolve([&"barrel_silenced", &"barrel_long"])
	assert_eq(config.pick(&"barrel"), &"barrel_silenced")
	assert_eq(config.resolutions[RIFLE_BARREL].outcome, SlotResolution.Outcome.PREFERRED)


func test_chain_falls_back_past_missing_stock() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_gauss")
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	prefs.insert(RIFLE_BARREL, &"barrel_short")
	var config := prefs.resolve([&"barrel_short"])
	var resolution := config.resolutions[RIFLE_BARREL]
	assert_eq(resolution.picked, &"barrel_short")
	assert_eq(resolution.outcome, SlotResolution.Outcome.FALLBACK)
	assert_eq(resolution.rank, 3)
	assert_eq(resolution.skipped.size(), 2)
	assert_eq(resolution.skipped[0].id, &"barrel_gauss")
	assert_eq(resolution.skipped[0].why, "not in stock")


func test_exhausted_chain_uses_body_default_even_when_out_of_stock() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_gauss")
	var config := prefs.resolve([])
	assert_eq(config.pick(&"barrel"), &"barrel_long")
	assert_eq(config.resolutions[RIFLE_BARREL].skipped.size(), 1)


func test_empty_entry_stops_the_fallback() -> void:
	prefs.insert(RIFLE_RAIL_TOP, &"rail_scope")
	prefs.insert(RIFLE_RAIL_TOP, ComponentPreferences.EMPTY)
	prefs.insert(RIFLE_RAIL_TOP, &"rail_red_dot")
	var config := prefs.resolve([&"rail_red_dot"])
	assert_eq(config.pick(&"rail_top"), &"")
	assert_eq(config.resolutions[RIFLE_RAIL_TOP].outcome, SlotResolution.Outcome.EMPTY_ACCEPTED)
	assert_eq(config.resolutions[RIFLE_RAIL_TOP].rank, 2)


func test_chain_rejects_component_of_wrong_slot_type() -> void:
	assert_eq(prefs.insert(RIFLE_STOCK, &"barrel_long"), 0)
	assert_eq(prefs.insert(RIFLE_STOCK, &"not_a_component"), 0)
	assert_eq(prefs.chain(RIFLE_STOCK).size(), 0)


func test_two_rail_slots_share_the_component_pool() -> void:
	assert_gt(prefs.insert(RIFLE_RAIL_TOP, &"rail_scope"), 0)
	assert_gt(prefs.insert(RIFLE_RAIL_UNDER, &"rail_scope"), 0)


func test_stats_sum_over_picked_components() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	var config := prefs.resolve([&"barrel_silenced"])
	assert_eq(config.stats["noise"], -5.0)
	assert_eq(config.stats["recoil"], -1.0, "body default stock still counts")


func test_rule_blocks_silencer_when_explosive_equipped() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	prefs.insert(RIFLE_BARREL, &"barrel_long")
	prefs.insert(RIFLE_FOREGRIP, &"foregrip_grenade")
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	var stock := [&"barrel_silenced", &"barrel_long", &"foregrip_grenade"]
	var config := prefs.resolve(stock)
	assert_eq(config.pick(&"barrel"), &"barrel_long")
	assert_eq(config.pick(&"foregrip"), &"foregrip_grenade")
	var skipped: Dictionary = config.resolutions[RIFLE_BARREL].skipped[0]
	assert_eq(skipped.id, &"barrel_silenced")
	assert_string_contains(skipped.why, "no silencer if explosive equipped")
	assert_true(config.converged)


func test_rule_is_inert_without_its_condition() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	var config := prefs.resolve([&"barrel_silenced", &"foregrip_grenade"])
	assert_eq(config.pick(&"barrel"), &"barrel_silenced", "grenade is in stock but not in any chain")


func test_rule_condition_sees_later_slots_too() -> void:
	prefs.insert(RIFLE_STOCK, &"stock_padded")
	prefs.insert(RIFLE_BARREL, &"barrel_rocket")
	prefs.add_rule(PreferenceRule.make(&"barrel_rocket", true, &"stock_padded"))
	var config := prefs.resolve([&"stock_padded", &"barrel_rocket"])
	assert_eq(config.pick(&"stock"), &"stock_plain", "padded stock refused because the rocket tube is equipped, though it is a later slot")


func test_negated_rule_requires_absence() -> void:
	prefs.insert(RIFLE_RAIL_TOP, &"rail_scope")
	prefs.add_rule(PreferenceRule.make(&"heavy", false, &"optic"))
	assert_eq(prefs.resolve([&"rail_scope"]).pick(&"rail_top"), &"rail_iron", "no heavy part equipped: optic forbidden")
	prefs.insert(RIFLE_BARREL, &"barrel_gauss")
	assert_eq(prefs.resolve([&"rail_scope", &"barrel_gauss"]).pick(&"rail_top"), &"rail_scope")


func test_rule_can_be_limited_to_one_slot() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_rocket")
	prefs.insert(RIFLE_RAIL_TOP, &"rail_silencer")
	prefs.insert(RIFLE_RAIL_UNDER, &"rail_silencer")
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer", &"rail_top"))
	var config := prefs.resolve([&"barrel_rocket", &"rail_silencer"])
	assert_eq(config.pick(&"rail_top"), &"rail_iron")
	assert_eq(config.pick(&"rail_under"), &"rail_silencer")


func test_contradicting_rules_report_non_convergence_deterministically() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	prefs.insert(RIFLE_FOREGRIP, &"foregrip_grenade")
	prefs.add_rule(PreferenceRule.make(&"silencer", true, &"explosive"))
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	var stock := [&"barrel_silenced", &"foregrip_grenade"]
	var first := prefs.resolve(stock)
	var second := prefs.resolve(stock)
	assert_false(first.converged)
	assert_eq(first.notes.size(), 1)
	assert_true(first.picks_equal(second))
	assert_eq(first.explain(), second.explain())


func test_duplicate_rule_is_ignored_and_rules_can_be_removed() -> void:
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	assert_eq(prefs.rules.size(), 1)
	assert_true(prefs.remove_rule(0))
	assert_false(prefs.remove_rule(0))


func test_resolution_is_independent_of_stock_order() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_gauss")
	prefs.insert(RIFLE_BARREL, &"barrel_flame")
	prefs.insert(RIFLE_STOCK, &"stock_bone")
	var forward := prefs.resolve([&"barrel_flame", &"stock_bone", &"barrel_gauss"])
	var backward := prefs.resolve([&"barrel_gauss", &"stock_bone", &"barrel_flame"])
	assert_true(forward.picks_equal(backward))
	assert_eq(forward.explain(), backward.explain())


func test_resolution_does_not_mutate_preferences() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_gauss")
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	var snapshot := ComponentPreferences.from_save_dict(prefs.body, catalog, prefs.to_save_dict())
	prefs.resolve([])
	assert_true(prefs.equals(snapshot))


func test_save_dict_round_trip_keeps_chains_and_rules() -> void:
	prefs.insert(RIFLE_BARREL, &"barrel_silenced")
	prefs.insert(RIFLE_BARREL, ComponentPreferences.EMPTY)
	prefs.insert(RIFLE_BARREL, &"barrel_long")
	prefs.insert(RIFLE_FOREGRIP, &"foregrip_bipod")
	prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
	prefs.add_rule(PreferenceRule.make(&"barrel_rocket", false, &"optic", &"rail_top"))
	var restored := ComponentPreferences.from_save_dict(prefs.body, catalog, prefs.to_save_dict())
	assert_true(restored.equals(prefs))


func test_save_dict_drops_codes_the_catalog_no_longer_knows() -> void:
	var saved := {"chains": [[], [6, 999, 5]], "rules": [{"when": 999 << 1 | 1, "present": true, "forbid": 2 << 1, "slot": 0}]}
	var restored := ComponentPreferences.from_save_dict(prefs.body, catalog, saved)
	assert_eq(restored.chain(RIFLE_BARREL), [&"barrel_long", &"barrel_short"])
	assert_eq(restored.rules.size(), 0)
