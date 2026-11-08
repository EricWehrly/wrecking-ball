extends GutTest
## Size bounds for the save codec. The printed figures feed docs/ALTAR_SAVE.md.


func _sizes(model: ProgressModel) -> Dictionary:
	var data := model.to_save_dict()
	var plain := SaveCodec.encode(data, {"compress": false})
	var packed := SaveCodec.encode(data)
	return {
		"plain": plain.size(),
		"packed": packed.size(),
		"base64": Marshalls.raw_to_base64(packed).length(),
		"password": SavePassword.encode(packed).length(),
	}


func test_fresh_save_is_a_handful_of_bytes() -> void:
	var catalog := AltarFixtures.placeholder()
	var sizes := _sizes(ProgressModel.new(catalog))
	gut.p("fresh save: %s" % [sizes])
	assert_lte(sizes["packed"], 16)


func test_placeholder_catalog_full_save_stays_small() -> void:
	var catalog := AltarFixtures.placeholder()
	var sizes := _sizes(AltarFixtures.full_progress(catalog))
	gut.p("placeholder catalog, everything unlocked, full chains: %s" % [sizes])
	assert_lt(sizes["packed"], 300)


func test_realistic_mid_game_save() -> void:
	var catalog := AltarFixtures.wide_catalog(25, 8)
	var model := AltarFixtures.full_progress(catalog, 0.4)
	var sizes := _sizes(model)
	gut.p("200 components, 8 bodies x 6 slots, chains 40%% filled: %s" % [sizes])
	assert_lt(sizes["packed"], 800)


func test_worst_case_every_chain_complete() -> void:
	var catalog := AltarFixtures.wide_catalog(25, 8)
	var sizes := _sizes(AltarFixtures.full_progress(catalog, 1.0))
	gut.p("200 components, 8 bodies x 6 slots, every chain complete: %s" % [sizes])
	assert_lt(sizes["packed"], 1600)


func test_password_text_round_trips_the_encoded_save() -> void:
	var catalog := AltarFixtures.placeholder()
	var bytes := SaveCodec.encode(AltarFixtures.full_progress(catalog).to_save_dict())
	var text := SavePassword.encode(bytes)
	assert_eq(SavePassword.decode(text), bytes)
	assert_eq(SavePassword.decode(text.to_lower().replace("-", " ")), bytes)
	assert_true(SaveCodec.decode(SavePassword.decode(text)).is_ok())
