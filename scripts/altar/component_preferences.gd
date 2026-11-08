class_name ComponentPreferences
extends RefCounted
## One gun body's altar preferences: a ranked chain per slot ("ideally X, else
## Y, else Z") plus conditional rules. Rank 1 is the top priority.
##
## Slots are addressed by index into `body.slots`, the same index the save
## format uses. `EMPTY` in a chain means "leave the slot empty rather than fall
## further".

const EMPTY := &"@empty"
const MAX_FIXPOINT_ITERATIONS := 8

var body: GunBodyDef
var catalog: GunCatalog
var rules: Array[PreferenceRule] = []

var _chains: Array[Array] = []


func _init(p_body: GunBodyDef, p_catalog: GunCatalog) -> void:
	body = p_body
	catalog = p_catalog
	for i in body.slot_count():
		_chains.append([])


func chain(slot_index: int) -> Array:
	return _chains[slot_index]


func is_default() -> bool:
	if not rules.is_empty():
		return false
	for slot_chain in _chains:
		if not slot_chain.is_empty():
			return false
	return true


func can_hold(slot_index: int, component_id: StringName) -> bool:
	if slot_index < 0 or slot_index >= body.slot_count():
		return false
	if component_id == EMPTY:
		return true
	var def := catalog.component(component_id)
	return def != null and def.slot_type == body.slot_type(slot_index)


## 1-based rank, 0 when absent.
func position_of(slot_index: int, component_id: StringName) -> int:
	return _chains[slot_index].find(component_id) + 1


## Adds the entry at `position` (1-based, clamped; 0 or less appends). An entry
## already in the chain is moved. Returns the final rank, or 0 if the slot cannot hold it.
func insert(slot_index: int, component_id: StringName, position: int = 0) -> int:
	if not can_hold(slot_index, component_id):
		return 0
	var slot_chain := _chains[slot_index]
	var existing := slot_chain.find(component_id)
	if existing >= 0:
		slot_chain.remove_at(existing)
	var target := slot_chain.size() if position <= 0 else clampi(position - 1, 0, slot_chain.size())
	slot_chain.insert(target, component_id)
	return target + 1


## Moves an entry toward rank 1 by `steps` (negative demotes). Clamped to the
## chain; returns the new rank, 0 if the entry is not in the chain.
func promote(slot_index: int, component_id: StringName, steps: int) -> int:
	var current := position_of(slot_index, component_id)
	if current == 0:
		return 0
	return set_position(slot_index, component_id, current - steps)


## Moves (or inserts) an entry to rank `position`, clamped. Returns the final rank.
func set_position(slot_index: int, component_id: StringName, position: int) -> int:
	return insert(slot_index, component_id, maxi(position, 1))


func remove(slot_index: int, component_id: StringName) -> bool:
	var slot_chain := _chains[slot_index]
	var index := slot_chain.find(component_id)
	if index < 0:
		return false
	slot_chain.remove_at(index)
	return true


func add_rule(rule: PreferenceRule) -> void:
	for existing in rules:
		if existing.equals(rule):
			return
	rules.append(rule)


func remove_rule(index: int) -> bool:
	if index < 0 or index >= rules.size():
		return false
	rules.remove_at(index)
	return true


## `available` is a list of component ids in stock right now (the caller decides
## what stock means: active dimensions, unlocks). Deterministic: the same
## inputs always give the same configuration and the same reasons.
func resolve(available: Array) -> GunConfiguration:
	var in_stock: Dictionary = {}
	for id in available:
		in_stock[StringName(id)] = true
	var equipped: Dictionary = {}
	var resolutions: Array[SlotResolution] = []
	var converged := false
	for iteration in MAX_FIXPOINT_ITERATIONS:
		resolutions = _pick_all(in_stock, equipped)
		var next_equipped := _equipped_of(resolutions)
		converged = next_equipped == equipped
		equipped = next_equipped
		if converged:
			break
	var config := GunConfiguration.new()
	config.body_id = body.id
	config.resolutions = resolutions
	config.converged = converged
	if not converged:
		config.notes.append("conditional rules did not settle after %d passes; showing the last pass" % MAX_FIXPOINT_ITERATIONS)
	for resolution in resolutions:
		config.picks[resolution.slot_key] = resolution.picked
		_add_stats(config.stats, resolution.picked)
	return config


func to_save_dict() -> Dictionary:
	var chains: Array = []
	for slot_chain in _chains:
		var codes: Array = []
		for id in slot_chain:
			codes.append(0 if id == EMPTY else catalog.component(id).code)
		chains.append(codes)
	var saved_rules: Array = []
	for rule in rules:
		saved_rules.append({
			"when": _encode_reference(rule.when_ref),
			"present": rule.when_present,
			"forbid": _encode_reference(rule.forbid_ref),
			"slot": 0 if rule.in_slot == &"" else body.slot_index(rule.in_slot) + 1,
		})
	return {"chains": chains, "rules": saved_rules}


## Entries whose code the catalog no longer knows are dropped.
static func from_save_dict(p_body: GunBodyDef, p_catalog: GunCatalog, data: Dictionary) -> ComponentPreferences:
	var prefs := ComponentPreferences.new(p_body, p_catalog)
	var chains: Array = data.get("chains", [])
	for slot_index in mini(chains.size(), p_body.slot_count()):
		for code: int in chains[slot_index]:
			var id := EMPTY if code == 0 else _id_for_code(p_catalog, code)
			if id != &"":
				prefs.insert(slot_index, id)
	for saved: Dictionary in data.get("rules", []):
		var when_ref := prefs._decode_reference(int(saved["when"]))
		var forbid_ref := prefs._decode_reference(int(saved["forbid"]))
		var slot_number := int(saved["slot"])
		var in_slot: StringName = &"" if slot_number == 0 or slot_number > p_body.slot_count() else p_body.slot_key(slot_number - 1)
		if when_ref != &"" and forbid_ref != &"":
			prefs.add_rule(PreferenceRule.make(when_ref, bool(saved["present"]), forbid_ref, in_slot))
	return prefs


func equals(other: ComponentPreferences) -> bool:
	if body.id != other.body.id or rules.size() != other.rules.size():
		return false
	for i in rules.size():
		if not rules[i].equals(other.rules[i]):
			return false
	return _chains == other._chains


func _pick_all(in_stock: Dictionary, equipped: Dictionary) -> Array[SlotResolution]:
	var out: Array[SlotResolution] = []
	for i in body.slot_count():
		out.append(_pick_slot(i, in_stock, equipped))
	return out


func _pick_slot(slot_index: int, in_stock: Dictionary, equipped: Dictionary) -> SlotResolution:
	var resolution := SlotResolution.new()
	resolution.slot_index = slot_index
	resolution.slot_key = body.slot_key(slot_index)
	var slot_chain := _chains[slot_index]
	for i in slot_chain.size():
		var id: StringName = slot_chain[i]
		if id == EMPTY:
			resolution.rank = i + 1
			resolution.outcome = SlotResolution.Outcome.EMPTY_ACCEPTED
			return resolution
		if not in_stock.has(id):
			resolution.skipped.append({"id": id, "why": "not in stock"})
			continue
		var blocker := _blocking_rule(slot_index, catalog.component(id), equipped)
		if blocker != null:
			resolution.skipped.append({"id": id, "why": "rule: %s" % blocker.describe()})
			continue
		resolution.picked = id
		resolution.rank = i + 1
		resolution.outcome = SlotResolution.Outcome.PREFERRED if i == 0 else SlotResolution.Outcome.FALLBACK
		return resolution
	var default_id := body.slot_default(slot_index)
	if default_id != &"":
		resolution.picked = default_id
		resolution.outcome = SlotResolution.Outcome.BODY_DEFAULT
	return resolution


func _blocking_rule(slot_index: int, def: GunComponentDef, equipped: Dictionary) -> PreferenceRule:
	var slot_key := body.slot_key(slot_index)
	for rule in rules:
		if not rule.applies_to_slot(slot_key) or not def.matches_reference(rule.forbid_ref):
			continue
		if _is_equipped_elsewhere(rule.when_ref, slot_index, equipped) == rule.when_present:
			return rule
	return null


func _is_equipped_elsewhere(reference: StringName, slot_index: int, equipped: Dictionary) -> bool:
	for other_index: int in equipped:
		if other_index == slot_index or equipped[other_index] == &"":
			continue
		if catalog.component(equipped[other_index]).matches_reference(reference):
			return true
	return false


func _equipped_of(resolutions: Array[SlotResolution]) -> Dictionary:
	var out: Dictionary = {}
	for resolution in resolutions:
		out[resolution.slot_index] = resolution.picked
	return out


func _add_stats(totals: Dictionary, component_id: StringName) -> void:
	if component_id == &"":
		return
	var def := catalog.component(component_id)
	if def == null:
		return
	for stat: String in def.stats:
		totals[stat] = float(totals.get(stat, 0.0)) + float(def.stats[stat])


## Tag or component id packed as `code << 1 | is_component`.
func _encode_reference(reference: StringName) -> int:
	var def := catalog.component(reference)
	if def != null:
		return (def.code << 1) | 1
	return int(catalog.tag_codes.get(reference, 0)) << 1


func _decode_reference(packed: int) -> StringName:
	if packed & 1:
		var def := catalog.component_by_code(packed >> 1)
		return def.id if def != null else &""
	return catalog.tag_name(packed >> 1)


static func _id_for_code(p_catalog: GunCatalog, code: int) -> StringName:
	var def := p_catalog.component_by_code(code)
	return def.id if def != null else &""
