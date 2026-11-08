extends GutTest

var presenter: AltarPresenter
var service: PersistenceService
var views: Array[AltarViewModel] = []


func before_each() -> void:
	views.clear()
	service = PersistenceService.new(MemoryBackend.new())
	presenter = AltarPresenter.new(AltarFixtures.placeholder(), service)
	EventBus.subscribe(AltarViewChanged, _on_view_changed)


func after_each() -> void:
	presenter.dispose()
	service.shutdown()
	EventBus.reset()


func _on_view_changed(event: AltarViewChanged) -> void:
	views.append(event.view)


func _latest() -> AltarViewModel:
	return views[views.size() - 1]


func _slot(key: StringName) -> Dictionary:
	for slot in _latest().slots:
		if slot.key == key:
			return slot
	return {}


func _chain_ids(key: StringName) -> Array:
	var ids: Array = []
	for entry in _slot(key).chain:
		ids.append(entry.id)
	return ids


func _request(event: Object) -> void:
	EventBus.emit(event)


func test_refresh_answers_with_a_full_snapshot() -> void:
	_request(AltarRefreshRequested.new())
	assert_eq(views.size(), 1)
	var view := _latest()
	assert_eq(view.bodies.size(), 4, "boss weapon bodies have no altar entry")
	assert_eq(view.dimensions.size(), 6)
	assert_eq(view.slots.size(), 6)
	assert_eq(view.rules.size(), AltarPresenter.RULE_KEYS.size())
	assert_string_contains(view.resolved_text, "rifle")


func test_insert_then_promote_reorders_the_chain() -> void:
	_request(AltarRerankRequested.new(1, &"barrel_long", AltarRerankRequested.Op.INSERT))
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.INSERT))
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.PROMOTE, 1))
	assert_eq(_chain_ids(&"barrel"), [&"barrel_gauss", &"barrel_long"])
	assert_eq(_slot(&"barrel").resolved, &"barrel_gauss")


func test_set_position_and_remove() -> void:
	for id in [&"barrel_short", &"barrel_long", &"barrel_gauss"]:
		_request(AltarRerankRequested.new(1, id, AltarRerankRequested.Op.INSERT))
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.SET_POSITION, 1))
	assert_eq(_chain_ids(&"barrel"), [&"barrel_gauss", &"barrel_short", &"barrel_long"])
	_request(AltarRerankRequested.new(1, &"barrel_short", AltarRerankRequested.Op.REMOVE))
	assert_eq(_chain_ids(&"barrel"), [&"barrel_gauss", &"barrel_long"])


func test_pool_lists_unlocked_parts_not_already_ranked() -> void:
	_request(AltarRefreshRequested.new())
	var before: int = _slot(&"barrel").pool.size()
	_request(AltarRerankRequested.new(1, &"barrel_long", AltarRerankRequested.Op.INSERT))
	assert_eq(_slot(&"barrel").pool.size(), before - 1)


func test_locked_component_cannot_be_inserted() -> void:
	_request(AltarUnlockAllRequested.new(false))
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.INSERT))
	assert_eq(_chain_ids(&"barrel"), [])
	assert_string_contains(_latest().status, "not unlocked")


func test_removing_a_dimension_takes_its_parts_out_of_stock() -> void:
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.INSERT))
	_request(AltarRerankRequested.new(1, &"barrel_short", AltarRerankRequested.Op.INSERT))
	assert_eq(_slot(&"barrel").resolved, &"barrel_gauss")
	_request(AltarDimensionToggleRequested.new(&"dim_void"))
	assert_eq(_slot(&"barrel").chain[0].state, "not in stock")
	assert_eq(_slot(&"barrel").resolved, &"barrel_short")
	_request(AltarDimensionToggleRequested.new(&"dim_void"))
	assert_eq(_slot(&"barrel").resolved, &"barrel_gauss")


func test_rule_toggle_changes_the_resolution() -> void:
	_request(AltarRerankRequested.new(1, &"barrel_silenced", AltarRerankRequested.Op.INSERT))
	_request(AltarRerankRequested.new(1, &"barrel_short", AltarRerankRequested.Op.INSERT))
	_request(AltarRerankRequested.new(3, &"foregrip_grenade", AltarRerankRequested.Op.INSERT))
	assert_eq(_slot(&"barrel").resolved, &"barrel_silenced")
	_request(AltarRuleToggleRequested.new(&"no_silencer_with_explosive"))
	assert_eq(_slot(&"barrel").resolved, &"barrel_short")
	assert_true(_latest().rules[0].enabled)
	_request(AltarRuleToggleRequested.new(&"no_silencer_with_explosive"))
	assert_eq(_slot(&"barrel").resolved, &"barrel_silenced")


func test_body_selection_switches_the_slots_and_refuses_boss_weapons() -> void:
	_request(AltarBodySelectRequested.new(&"saber"))
	assert_eq(_latest().slots.size(), 3)
	_request(AltarBodySelectRequested.new(&"boss_hydra_cannon"))
	assert_eq(_latest().slots.size(), 3, "selection unchanged")
	assert_string_contains(_latest().status, "no altar preferences")


func test_save_then_load_restores_preferences_through_the_persistence_service() -> void:
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.INSERT))
	_request(AltarSaveRequested.new())
	await get_tree().process_frame
	assert_string_contains(_latest().status, "saved")
	assert_ne(_latest().save_text, "")
	_request(AltarRerankRequested.new(1, &"barrel_gauss", AltarRerankRequested.Op.REMOVE))
	assert_eq(_chain_ids(&"barrel"), [])
	_request(AltarLoadRequested.new())
	await get_tree().process_frame
	assert_eq(_chain_ids(&"barrel"), [&"barrel_gauss"])
	assert_string_contains(_latest().status, "loaded")


func test_load_with_nothing_saved_reports_it() -> void:
	_request(AltarLoadRequested.new())
	await get_tree().process_frame
	assert_string_contains(_latest().status, "nothing saved")


func test_dispose_stops_the_presenter_listening() -> void:
	presenter.dispose()
	_request(AltarRefreshRequested.new())
	assert_eq(views.size(), 0)
	assert_eq(EventBus.subscriber_count(AltarRerankRequested), 0)
