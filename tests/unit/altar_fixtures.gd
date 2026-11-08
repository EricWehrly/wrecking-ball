class_name AltarFixtures
extends RefCounted
## Shared builders for the altar and save tests. Not a test script (no `test_` prefix).

const SLOT_TYPES: Array[String] = ["stock", "barrel", "grip", "foregrip", "rail", "hilt", "blade", "frame"]


static func placeholder() -> GunCatalog:
	return GunCatalog.load_placeholder()


## A catalog with `per_type` generated components for every slot type, enough
## bodies to be a plausible late-game size, and the standard tags.
static func wide_catalog(per_type: int, body_count: int) -> GunCatalog:
	var data := {
		"tags": {"silencer": 1, "explosive": 2, "heavy": 3},
		"gems": {"ruby": 1, "emerald": 2, "sapphire": 3, "standard": 4},
		"bosses": {},
		"dimensions": ["dim_a", "dim_b"],
		"components": [],
		"bodies": [],
	}
	for boss_number in 12:
		data["bosses"]["boss_%d" % boss_number] = boss_number + 1
	var code := 1
	for slot_type in SLOT_TYPES:
		for n in per_type:
			data["components"].append({
				"id": "%s_%d" % [slot_type, n], "code": code, "slot": slot_type,
				"dimension": "dim_a" if n % 2 == 0 else "dim_b",
				"tags": ["silencer"] if n % 7 == 0 else [],
			})
			code += 1
	for body_number in body_count:
		var slots: Array = []
		for slot_type in ["stock", "barrel", "grip", "foregrip", "rail", "rail"]:
			slots.append({"key": "%s_%d" % [slot_type, slots.size()], "type": slot_type})
		data["bodies"].append({"id": "body_%d" % body_number, "code": body_number + 1, "slots": slots})
	return GunCatalog.from_dict(data)


## Every compatible component in every chain, in a fixed shuffled order; a few rules.
static func full_progress(catalog: GunCatalog, chain_fill: float = 1.0) -> ProgressModel:
	var model := ProgressModel.new(catalog)
	model.unlock_components(catalog.all_component_ids())
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261105
	for body_id: StringName in catalog.bodies:
		var body := catalog.body(body_id)
		if body.is_boss_weapon:
			continue
		model.enable_altar_for(body_id)
		var prefs := model.preferences_for(body_id)
		for slot_index in body.slot_count():
			var candidates := catalog.components_for_slot_type(body.slot_type(slot_index))
			var order := range(candidates.size())
			for i in range(order.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var swap: int = order[i]
				order[i] = order[j]
				order[j] = swap
			for i in int(order.size() * chain_fill):
				prefs.insert(slot_index, candidates[order[i]].id)
		if catalog.tag_codes.has(&"silencer") and catalog.tag_codes.has(&"explosive"):
			prefs.add_rule(PreferenceRule.make(&"explosive", true, &"silencer"))
			prefs.add_rule(PreferenceRule.make(&"heavy", true, &"silencer", body.slot_key(body.slot_count() - 1)))
	for gem_id: StringName in catalog.gem_codes:
		model.add_gems(gem_id, 7)
	for boss_id: StringName in catalog.boss_codes:
		model.record_boss_defeat(boss_id)
	model.dimension_state = {
		"seed": 482910337,
		"layers": [1, 2, 3, 4, 5, 6],
		"locks_removed": [3, 9, 14],
		"erosion": {"1": 0.25, "2": 0.5},
		"visited": 17,
	}
	return model
