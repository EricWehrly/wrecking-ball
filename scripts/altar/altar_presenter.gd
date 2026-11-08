class_name AltarPresenter
extends RefCounted
## Applies altar UI intents to a `ProgressModel` and answers with an
## `AltarViewChanged` snapshot. The only listener for the Altar*Requested
## events; call `dispose()` before dropping it, the bus is static.
##
## Starts with every component unlocked and every dimension in stock so the
## debug scene is immediately useful; the debug controls narrow that down.

const DEBUG_DOC_ID := "debug_altar"
const STARTER_DIMENSION := &"dim_origin"
const RULE_KEYS: Array[StringName] = [&"no_silencer_with_explosive", &"no_optic_without_heavy", &"no_explosive_with_silencer"]

var catalog: GunCatalog
var model: ProgressModel

var _store: ProgressStore
var _selected_body: StringName
var _active_dimensions: Array[StringName] = []
var _status: String = ""
var _save_text: String = ""


func _init(p_catalog: GunCatalog, service: PersistenceService = null) -> void:
	catalog = p_catalog
	_store = ProgressStore.new(service if service != null else PersistenceService.default_service(), catalog, 0, DEBUG_DOC_ID)
	_active_dimensions.assign(catalog.dimensions)
	model = _fresh_model()
	_selected_body = _first_customizable_body()
	EventBus.subscribe(AltarRefreshRequested, _on_refresh)
	EventBus.subscribe(AltarBodySelectRequested, _on_body_select)
	EventBus.subscribe(AltarRerankRequested, _on_rerank)
	EventBus.subscribe(AltarRuleToggleRequested, _on_rule_toggle)
	EventBus.subscribe(AltarDimensionToggleRequested, _on_dimension_toggle)
	EventBus.subscribe(AltarUnlockAllRequested, _on_unlock_all)
	EventBus.subscribe(AltarSaveRequested, _on_save)
	EventBus.subscribe(AltarLoadRequested, _on_load)


func dispose() -> void:
	EventBus.unsubscribe(AltarRefreshRequested, _on_refresh)
	EventBus.unsubscribe(AltarBodySelectRequested, _on_body_select)
	EventBus.unsubscribe(AltarRerankRequested, _on_rerank)
	EventBus.unsubscribe(AltarRuleToggleRequested, _on_rule_toggle)
	EventBus.unsubscribe(AltarDimensionToggleRequested, _on_dimension_toggle)
	EventBus.unsubscribe(AltarUnlockAllRequested, _on_unlock_all)
	EventBus.unsubscribe(AltarSaveRequested, _on_save)
	EventBus.unsubscribe(AltarLoadRequested, _on_load)


func build_view() -> AltarViewModel:
	var view := AltarViewModel.new()
	var prefs := model.preferences_for(_selected_body)
	var stock := model.available_stock(_active_dimensions)
	var config := prefs.resolve(stock)
	view.stock_count = stock.size()
	view.status = _status
	view.save_text = _save_text
	view.resolved_text = config.explain()
	view.stats_text = _stats_text(config)
	_fill_bodies(view)
	_fill_dimensions(view)
	_fill_slots(view, prefs, config, stock)
	_fill_rules(view, prefs)
	return view


func _on_refresh(_event: AltarRefreshRequested) -> void:
	_publish()


func _on_body_select(event: AltarBodySelectRequested) -> void:
	var body := catalog.body(event.body_id)
	if body == null or body.is_boss_weapon:
		_status = "%s has no altar preferences" % event.body_id
	else:
		_selected_body = event.body_id
		_status = ""
	_publish()


func _on_rerank(event: AltarRerankRequested) -> void:
	var prefs := model.preferences_for(_selected_body)
	if event.slot_index < 0 or event.slot_index >= prefs.body.slot_count():
		return
	match event.op:
		AltarRerankRequested.Op.PROMOTE:
			var rank := prefs.promote(event.slot_index, event.component_id, event.amount)
			_status = "%s now #%d" % [event.component_id, rank] if rank > 0 else "%s is not in the chain" % event.component_id
		AltarRerankRequested.Op.SET_POSITION:
			var rank := prefs.set_position(event.slot_index, event.component_id, event.amount)
			_status = "%s now #%d" % [event.component_id, rank] if rank > 0 else "slot cannot hold %s" % event.component_id
		AltarRerankRequested.Op.INSERT:
			_insert(prefs, event)
		AltarRerankRequested.Op.REMOVE:
			_status = "removed %s" % event.component_id if prefs.remove(event.slot_index, event.component_id) else "%s is not in the chain" % event.component_id
	_publish()


func _on_rule_toggle(event: AltarRuleToggleRequested) -> void:
	var rule := _preset_rule(event.rule_key)
	if rule == null:
		return
	var prefs := model.preferences_for(_selected_body)
	var index := _rule_index(prefs, rule)
	if index >= 0:
		prefs.remove_rule(index)
	else:
		prefs.add_rule(rule)
	_status = ""
	_publish()


func _on_dimension_toggle(event: AltarDimensionToggleRequested) -> void:
	if _active_dimensions.has(event.dimension_id):
		_active_dimensions.erase(event.dimension_id)
	elif catalog.dimensions.has(event.dimension_id):
		_active_dimensions.append(event.dimension_id)
	_status = ""
	_publish()


func _on_unlock_all(event: AltarUnlockAllRequested) -> void:
	var unlocked_before := model.unlocked_ids()
	if event.unlock:
		model.unlock_components(catalog.all_component_ids())
	else:
		model = _model_with_unlocks(catalog.stock_for_dimensions([STARTER_DIMENSION]))
	_status = "unlocked %d -> %d components" % [unlocked_before.size(), model.unlocked_ids().size()]
	_publish()


func _on_save(_event: AltarSaveRequested) -> void:
	var bytes := SaveCodec.encode(model.to_save_dict())
	var result := await _store.save_model(model)
	if result.is_ok():
		_save_text = SavePassword.encode(bytes)
		_status = "saved: %d bytes, %d base64 chars, %d password chars" % [bytes.size(), Marshalls.raw_to_base64(bytes).length(), _save_text.length() - _save_text.count("-")]
	else:
		_status = "save failed: %s" % result.message
	_publish()


func _on_load(_event: AltarLoadRequested) -> void:
	var loaded := await _store.load_model()
	if loaded.found:
		model = loaded.model
		if model.preferences_for(_selected_body) == null:
			_selected_body = _first_customizable_body()
		_status = "loaded %d components" % model.unlocked_ids().size()
	elif loaded.error != "":
		_status = "load failed: %s" % loaded.error
	else:
		_status = "nothing saved yet"
	_publish()


func _publish() -> void:
	EventBus.emit(AltarViewChanged.new(build_view()))


func _insert(prefs: ComponentPreferences, event: AltarRerankRequested) -> void:
	var is_empty_marker := event.component_id == ComponentPreferences.EMPTY
	if not is_empty_marker and not model.is_unlocked(event.component_id):
		_status = "%s is not unlocked" % event.component_id
		return
	var rank := prefs.insert(event.slot_index, event.component_id, event.amount)
	_status = "%s inserted at #%d" % [event.component_id, rank] if rank > 0 else "slot cannot hold %s" % event.component_id


func _fresh_model() -> ProgressModel:
	var fresh := ProgressModel.new(catalog)
	fresh.unlock_components(catalog.all_component_ids())
	for body_id: StringName in catalog.bodies:
		fresh.enable_altar_for(body_id)
	return fresh


func _model_with_unlocks(component_ids: Array) -> ProgressModel:
	var data := model.to_save_dict()
	var codes: Array = []
	for id: StringName in component_ids:
		codes.append(catalog.component(id).code)
	data["components"] = codes
	return ProgressModel.from_save_dict(data, catalog)


func _first_customizable_body() -> StringName:
	for body_id: StringName in catalog.bodies:
		if not catalog.body(body_id).is_boss_weapon:
			return body_id
	return &""


func _fill_bodies(view: AltarViewModel) -> void:
	for body_id: StringName in catalog.bodies:
		var body := catalog.body(body_id)
		if not body.is_boss_weapon:
			view.bodies.append({"id": body_id, "name": body.display_name, "selected": body_id == _selected_body})


func _fill_dimensions(view: AltarViewModel) -> void:
	for dimension_id in catalog.dimensions:
		view.dimensions.append({"id": dimension_id, "active": _active_dimensions.has(dimension_id)})


func _fill_slots(view: AltarViewModel, prefs: ComponentPreferences, config: GunConfiguration, stock: Array[StringName]) -> void:
	var body := prefs.body
	for i in body.slot_count():
		var chain_entries: Array[Dictionary] = []
		var chain := prefs.chain(i)
		for rank in chain.size():
			chain_entries.append(_chain_entry(chain[rank], rank + 1, stock))
		var pool: Array[Dictionary] = []
		for def in catalog.components_for_slot_type(body.slot_type(i)):
			if model.is_unlocked(def.id) and not chain.has(def.id):
				pool.append({"id": def.id, "name": def.display_name})
		view.slots.append({
			"index": i,
			"key": body.slot_key(i),
			"type": GunSlotType.name_of(body.slot_type(i)),
			"resolved": config.pick(body.slot_key(i)),
			"chain": chain_entries,
			"pool": pool,
		})


func _chain_entry(id: StringName, rank: int, stock: Array[StringName]) -> Dictionary:
	if id == ComponentPreferences.EMPTY:
		return {"id": id, "name": "(leave empty)", "rank": rank, "state": "empty"}
	return {"id": id, "name": catalog.component(id).display_name, "rank": rank, "state": "in stock" if stock.has(id) else "not in stock"}


func _fill_rules(view: AltarViewModel, prefs: ComponentPreferences) -> void:
	for key in RULE_KEYS:
		var rule := _preset_rule(key)
		view.rules.append({"key": key, "text": rule.describe(), "enabled": _rule_index(prefs, rule) >= 0})


func _rule_index(prefs: ComponentPreferences, rule: PreferenceRule) -> int:
	for i in prefs.rules.size():
		if prefs.rules[i].equals(rule):
			return i
	return -1


func _preset_rule(key: StringName) -> PreferenceRule:
	match key:
		&"no_silencer_with_explosive":
			return PreferenceRule.make(&"explosive", true, &"silencer")
		&"no_optic_without_heavy":
			return PreferenceRule.make(&"heavy", false, &"optic")
		&"no_explosive_with_silencer":
			return PreferenceRule.make(&"silencer", true, &"explosive")
	return null


func _stats_text(config: GunConfiguration) -> String:
	var keys := config.stats.keys()
	keys.sort()
	var parts := PackedStringArray()
	for stat: String in keys:
		parts.append("%s %+.1f" % [stat, config.stats[stat]])
	return ", ".join(parts)
