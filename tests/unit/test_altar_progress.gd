extends GutTest

var catalog: GunCatalog
var model: ProgressModel


func before_each() -> void:
	catalog = AltarFixtures.placeholder()
	model = ProgressModel.new(catalog)


func test_unlocks_are_permanent_and_idempotent() -> void:
	assert_true(model.unlock_component(&"barrel_silenced"))
	assert_false(model.unlock_component(&"barrel_silenced"))
	assert_true(model.is_unlocked(&"barrel_silenced"))
	assert_false(model.unlock_component(&"not_a_component"))


func test_boss_weapon_drop_unlocks_nothing() -> void:
	assert_false(model.unlock_component(&"barrel_rocket", ProgressModel.DropSource.BOSS_WEAPON))
	assert_eq(model.unlock_components([&"barrel_rocket", &"frame_basic"], ProgressModel.DropSource.BOSS_WEAPON), 0)
	assert_false(model.is_unlocked(&"barrel_rocket"))


func test_available_stock_is_unlocked_parts_of_active_dimensions() -> void:
	model.unlock_components([&"barrel_long", &"barrel_silenced", &"barrel_rocket"])
	var stock := model.available_stock([&"dim_origin", &"dim_medieval"])
	assert_eq(stock, [&"barrel_long", &"barrel_silenced"] as Array[StringName])


func test_altar_must_be_enabled_per_body_and_not_for_boss_weapons() -> void:
	assert_false(model.is_altar_enabled(&"rifle"))
	assert_true(model.enable_altar_for(&"rifle"))
	assert_false(model.enable_altar_for(&"rifle"))
	assert_false(model.enable_altar_for(&"boss_hydra_cannon"))
	assert_null(model.preferences_for(&"boss_hydra_cannon"))
	assert_null(model.preferences_for(&"no_such_body"))


func test_preferences_are_per_body() -> void:
	model.preferences_for(&"rifle").insert(1, &"barrel_gauss")
	assert_eq(model.preferences_for(&"rifle").chain(1), [&"barrel_gauss"])
	assert_eq(model.preferences_for(&"shotgun").chain(1), [])


func test_any_gun_of_a_body_converts_to_the_saved_configuration() -> void:
	var prefs := model.preferences_for(&"rifle")
	prefs.insert(1, &"barrel_gauss")
	prefs.insert(0, &"stock_padded")
	var config := model.configuration_for(&"rifle", model.catalog.all_component_ids())
	assert_eq(config.pick(&"barrel"), &"barrel_gauss")
	assert_eq(config.pick(&"stock"), &"stock_padded")
	assert_eq(config.pick(&"grip"), &"grip_plain")


func test_gems_accumulate_and_spend() -> void:
	model.add_gems(&"ruby", 3)
	model.add_gems(&"ruby", 2)
	model.add_gems(&"mystery", 5)
	model.add_gems(&"emerald", 0)
	assert_eq(model.gem_count(&"ruby"), 5)
	assert_eq(model.gem_count(&"mystery"), 0)
	assert_true(model.spend_gems(&"ruby", 3))
	assert_false(model.spend_gems(&"ruby", 3))
	assert_eq(model.gem_count(&"ruby"), 2)


func test_boss_recipe_needs_a_defeat_and_unlocked_parts() -> void:
	var picks := {&"barrel": &"barrel_rocket", &"frame": &"frame_reinforced"}
	assert_false(model.save_boss_recipe(&"boss_hydra", &"boss_hydra_cannon", picks), "boss not defeated yet")
	model.record_boss_defeat(&"boss_hydra")
	assert_false(model.save_boss_recipe(&"boss_hydra", &"boss_hydra_cannon", picks), "parts not unlocked")
	model.unlock_components([&"barrel_rocket", &"frame_reinforced"])
	assert_true(model.save_boss_recipe(&"boss_hydra", &"boss_hydra_cannon", picks))
	assert_eq(model.boss_recipe(&"boss_hydra").picks, picks)


func test_boss_recipe_rejects_wrong_slot_type_and_unknown_slot() -> void:
	model.record_boss_defeat(&"boss_hydra")
	model.unlock_components(catalog.all_component_ids())
	assert_false(model.save_boss_recipe(&"boss_hydra", &"boss_hydra_cannon", {&"barrel": &"frame_basic"}))
	assert_false(model.save_boss_recipe(&"boss_hydra", &"boss_hydra_cannon", {&"muzzle": &"barrel_long"}))


func test_save_dict_round_trip_through_the_codec() -> void:
	var full := AltarFixtures.full_progress(catalog)
	full.save_boss_recipe(&"boss_hydra", &"boss_hydra_cannon", {&"barrel": &"barrel_rocket", &"frame": &"frame_basic"})
	var decoded := SaveCodec.decode(SaveCodec.encode(full.to_save_dict()))
	assert_true(decoded.is_ok(), decoded.message)
	var restored := ProgressModel.from_save_dict(decoded.data, catalog)
	assert_eq(restored.unlocked_ids(), full.unlocked_ids())
	assert_eq(restored.gem_count(&"emerald"), 7)
	assert_eq(restored.defeats_of(&"boss_hydra"), 1)
	assert_eq(restored.boss_recipe(&"boss_hydra"), full.boss_recipe(&"boss_hydra"))
	assert_eq(restored.dimension_state, full.dimension_state)
	for body_id: StringName in [&"rifle", &"pistol", &"saber", &"shotgun"]:
		assert_true(restored.is_altar_enabled(body_id))
		assert_true(restored.preferences_for(body_id).equals(full.preferences_for(body_id)), str(body_id))


func test_unknown_codes_in_a_save_are_skipped() -> void:
	var data := {"components": [6, 4000], "bodies": [1, 77], "gems": {1: 2, 99: 1}, "bosses": {42: 1}, "recipes": {42: {"body": 5, "picks": []}}}
	var restored := ProgressModel.from_save_dict(data, catalog)
	assert_eq(restored.unlocked_ids(), [&"barrel_long"] as Array[StringName])
	assert_true(restored.is_altar_enabled(&"rifle"))
	assert_eq(restored.gem_count(&"ruby"), 2)
	assert_eq(restored.boss_recipe(&"boss_hydra"), {})


func test_default_preferences_are_not_written() -> void:
	model.preferences_for(&"rifle")
	assert_eq(model.to_save_dict()["prefs"], {})
