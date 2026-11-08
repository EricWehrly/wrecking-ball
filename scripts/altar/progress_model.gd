class_name ProgressModel
extends RefCounted
## Everything permanent about the player's arsenal: component unlocks, which
## bodies the altar has been opened for, per-body preferences, gems, boss
## records and boss recipes. Dimension state is carried as an opaque
## Dictionary owned by the dimension system.

enum DropSource { NORMAL, BOSS_WEAPON }

var catalog: GunCatalog
var dimension_state: Dictionary = {}

var _unlocked: Dictionary = {}
var _altar_bodies: Dictionary = {}
var _preferences: Dictionary = {}
var _gems: Dictionary = {}
var _boss_defeats: Dictionary = {}
var _boss_recipes: Dictionary = {}


func _init(p_catalog: GunCatalog) -> void:
	catalog = p_catalog


## Boss weapon drops never unlock components. Returns whether this was a new unlock.
func unlock_component(component_id: StringName, source: DropSource = DropSource.NORMAL) -> bool:
	if source == DropSource.BOSS_WEAPON or catalog.component(component_id) == null:
		return false
	if _unlocked.has(component_id):
		return false
	_unlocked[component_id] = true
	return true


func unlock_components(component_ids: Array, source: DropSource = DropSource.NORMAL) -> int:
	var added := 0
	for id in component_ids:
		if unlock_component(StringName(id), source):
			added += 1
	return added


func is_unlocked(component_id: StringName) -> bool:
	return _unlocked.has(component_id)


func unlocked_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _unlocked:
		out.append(id)
	out.sort_custom(GunCatalog.name_less)
	return out


## Bringing a body to its dimension's altar opens customization for that body type.
func enable_altar_for(body_id: StringName) -> bool:
	var body := catalog.body(body_id)
	if body == null or body.is_boss_weapon or _altar_bodies.has(body_id):
		return false
	_altar_bodies[body_id] = true
	return true


func is_altar_enabled(body_id: StringName) -> bool:
	return _altar_bodies.has(body_id)


## Created on first use. Null for unknown bodies and for boss weapons, which only have recipes.
func preferences_for(body_id: StringName) -> ComponentPreferences:
	var body := catalog.body(body_id)
	if body == null or body.is_boss_weapon:
		return null
	if not _preferences.has(body_id):
		_preferences[body_id] = ComponentPreferences.new(body, catalog)
	return _preferences[body_id]


## Unlocked components that the active dimensions put in stock.
func available_stock(active_dimensions: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in catalog.stock_for_dimensions(active_dimensions):
		if _unlocked.has(id):
			out.append(id)
	return out


## What a gun of this body becomes at the altar, given the stock on hand.
## Without altar preferences the body's own defaults apply.
func configuration_for(body_id: StringName, available: Array) -> GunConfiguration:
	var prefs := preferences_for(body_id)
	if prefs == null:
		return null
	return prefs.resolve(available)


func add_gems(gem_id: StringName, amount: int) -> void:
	if not catalog.gem_codes.has(gem_id) or amount <= 0:
		return
	_gems[gem_id] = gem_count(gem_id) + amount


func spend_gems(gem_id: StringName, amount: int) -> bool:
	if amount <= 0 or gem_count(gem_id) < amount:
		return false
	_gems[gem_id] = gem_count(gem_id) - amount
	if _gems[gem_id] == 0:
		_gems.erase(gem_id)
	return true


func gem_count(gem_id: StringName) -> int:
	return _gems.get(gem_id, 0)


func record_boss_defeat(boss_id: StringName) -> void:
	if catalog.boss_codes.has(boss_id):
		_boss_defeats[boss_id] = defeats_of(boss_id) + 1


func defeats_of(boss_id: StringName) -> int:
	return _boss_defeats.get(boss_id, 0)


## Saves a boss weapon's configuration as a recipe. Refused unless every part is
## already unlocked: a boss weapon cannot be used to acquire components.
func save_boss_recipe(boss_id: StringName, body_id: StringName, picks: Dictionary) -> bool:
	var body := catalog.body(body_id)
	if body == null or not catalog.boss_codes.has(boss_id) or defeats_of(boss_id) == 0:
		return false
	for slot_key: StringName in picks:
		var component_id: StringName = picks[slot_key]
		var slot_index := body.slot_index(slot_key)
		if slot_index < 0:
			return false
		if component_id == &"":
			continue
		var def := catalog.component(component_id)
		if def == null or def.slot_type != body.slot_type(slot_index) or not _unlocked.has(component_id):
			return false
	_boss_recipes[boss_id] = {"body": body_id, "picks": picks.duplicate()}
	return true


func boss_recipe(boss_id: StringName) -> Dictionary:
	return _boss_recipes.get(boss_id, {})


func to_save_dict() -> Dictionary:
	var components: Array = []
	for id: StringName in _unlocked:
		components.append(catalog.component(id).code)
	components.sort()
	var bodies: Array = []
	for id: StringName in _altar_bodies:
		bodies.append(catalog.body(id).code)
	bodies.sort()
	var prefs := {}
	for id: StringName in _preferences:
		var entry: ComponentPreferences = _preferences[id]
		if not entry.is_default():
			prefs[entry.body.code] = entry.to_save_dict()
	var recipes := {}
	for boss_id: StringName in _boss_recipes:
		var recipe: Dictionary = _boss_recipes[boss_id]
		var body := catalog.body(recipe.body)
		var codes: Array = []
		for i in body.slot_count():
			var component_id: StringName = recipe.picks.get(body.slot_key(i), &"")
			codes.append(0 if component_id == &"" else catalog.component(component_id).code)
		recipes[catalog.boss_codes[boss_id]] = {"body": body.code, "picks": codes}
	return {
		"components": components,
		"bodies": bodies,
		"prefs": prefs,
		"gems": _code_counts(_gems, catalog.gem_codes),
		"bosses": _code_counts(_boss_defeats, catalog.boss_codes),
		"recipes": recipes,
		"dimension": dimension_state,
	}


## Codes the catalog no longer knows are skipped rather than failing the load.
static func from_save_dict(data: Dictionary, p_catalog: GunCatalog) -> ProgressModel:
	var model := ProgressModel.new(p_catalog)
	for code: int in data.get("components", []):
		var def := p_catalog.component_by_code(code)
		if def != null:
			model._unlocked[def.id] = true
	for code: int in data.get("bodies", []):
		var body := p_catalog.body_by_code(code)
		if body != null:
			model._altar_bodies[body.id] = true
	var prefs: Dictionary = data.get("prefs", {})
	for body_code: int in prefs:
		var body := p_catalog.body_by_code(body_code)
		if body != null:
			model._preferences[body.id] = ComponentPreferences.from_save_dict(body, p_catalog, prefs[body_code])
	model._gems = _counts_by_id(data.get("gems", {}), p_catalog.gem_name)
	model._boss_defeats = _counts_by_id(data.get("bosses", {}), p_catalog.boss_name)
	var recipes: Dictionary = data.get("recipes", {})
	for boss_code: int in recipes:
		model._restore_recipe(boss_code, recipes[boss_code])
	var dimension: Variant = data.get("dimension", null)
	model.dimension_state = dimension if dimension is Dictionary else {}
	return model


func _restore_recipe(boss_code: int, saved: Dictionary) -> void:
	var boss_id := catalog.boss_name(boss_code)
	var body := catalog.body_by_code(int(saved["body"]))
	if boss_id == &"" or body == null:
		return
	var picks := {}
	var codes: Array = saved["picks"]
	for i in mini(codes.size(), body.slot_count()):
		var def := catalog.component_by_code(codes[i])
		picks[body.slot_key(i)] = def.id if def != null else &""
	_boss_recipes[boss_id] = {"body": body.id, "picks": picks}


func _code_counts(counts: Dictionary, codes: Dictionary) -> Dictionary:
	var out := {}
	for id: StringName in counts:
		out[codes[id]] = counts[id]
	return out


static func _counts_by_id(saved: Dictionary, name_of: Callable) -> Dictionary:
	var out := {}
	for code: int in saved:
		var id: StringName = name_of.call(code)
		if id != &"":
			out[id] = saved[code]
	return out
