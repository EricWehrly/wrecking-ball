extends GutTest
## Overrides-only rebinding: events in, a stored document out, GUIDE's live mapping changed.

var _bindings: InputBindings


func before_each() -> void:
	InputBindings.unmount()
	_bindings = InputBindings.mount()


func after_each() -> void:
	EventBus.emit(InputRebindResetAllRequested.new())
	await _frames(2)
	InputBindings.unmount()
	await InputBindings.service().delete_document(InputBindings.document_ref())
	InputBindings.mount()
	await _frames(2)


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func _key(code: Key) -> GUIDEInputKey:
	return InputMappingBuilder.key(code)


func _stored() -> Dictionary:
	var result: PersistResult = await InputBindings.service().load_document(InputBindings.document_ref())
	return result.payload if result.is_ok() else {}


func test_a_rebind_is_stored_by_name_and_overrides_only() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0, _key(KEY_J)))
	await _frames(2)
	var stored := await _stored()
	assert_eq(stored.bindings.keys(), ["gameplay"])
	assert_eq(stored.bindings.gameplay.keys(), ["jump"], "only the changed action is written")
	assert_eq(stored.bindings.gameplay.jump.keys(), ["0"], "only the changed slot is written")
	assert_eq(int(stored.bindings.gameplay.jump["0"].key), KEY_J)


func test_a_rebind_changes_what_guide_listens_to() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0, _key(KEY_J)))
	await _frames(3)
	TestInputDriver.key(KEY_J, true)
	await _frames(3)
	assert_true(InputManager.consume_jump_press(), "J jumps now")
	TestInputDriver.key(KEY_J, false)
	TestInputDriver.key(KEY_SPACE, true)
	await _frames(3)
	assert_false(InputManager.consume_jump_press(), "Space no longer does")
	TestInputDriver.release_all()


func test_restoring_a_slot_to_its_default_leaves_nothing_stored() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0, _key(KEY_J)))
	await _frames(2)
	assert_true(InputBindings.is_rebound(BogInputContexts.GAMEPLAY, &"jump", 0))
	EventBus.emit(InputRebindRestoreRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0))
	await _frames(2)
	assert_eq(_bindings.overrides_snapshot(), {})
	var stored := await _stored()
	assert_eq(stored.bindings, {})


func test_taking_a_key_another_slot_holds_swaps_the_two() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0, _key(KEY_R)))
	await _frames(2)
	var jump := _bindings.effective_input(BogInputContexts.GAMEPLAY, &"jump", 0) as GUIDEInputKey
	var reset := _bindings.effective_input(BogInputContexts.GAMEPLAY, &"reset", 0) as GUIDEInputKey
	assert_eq(jump.key, KEY_R)
	assert_eq(reset.key, KEY_SPACE, "reset got jump's old key")


func test_a_slot_the_player_may_not_rebind_is_refused() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"look_mouse", 0, _key(KEY_J)))
	await _frames(2)
	assert_eq(_bindings.overrides_snapshot(), {})


func test_reset_all_drops_every_override() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0, _key(KEY_J)))
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"brake", 0, _key(KEY_X)))
	await _frames(2)
	assert_eq(_bindings.overrides_snapshot().gameplay.size(), 2)
	EventBus.emit(InputRebindResetAllRequested.new())
	await _frames(2)
	assert_eq(_bindings.overrides_snapshot(), {})


func test_a_new_session_reads_the_stored_overrides_back() -> void:
	EventBus.emit(InputRebindRequested.new(BogInputContexts.GAMEPLAY, &"jump", 0, _key(KEY_J)))
	await _frames(2)
	var next_session := InputBindings.new()
	await next_session.load_persisted()
	var jump := next_session.effective_input(BogInputContexts.GAMEPLAY, &"jump", 0) as GUIDEInputKey
	next_session.shutdown()
	assert_eq(jump.key, KEY_J)


func test_unknown_names_in_a_stored_document_are_kept_not_applied() -> void:
	var future := {"bindings": {"gameplay": {"warp_drive": {"0": {"type": "key", "key": 70}}}, "future_context": {}}}
	await InputBindings.service().save_document(InputBindings.document_ref(), future)
	var next_session := InputBindings.new()
	await next_session.load_persisted()
	var kept := next_session.overrides_snapshot()
	next_session.shutdown()
	assert_true(kept.gameplay.has("warp_drive"))
	assert_ne(InputBindings.validate(future), "", "an import with unknown names is refused")


func test_validate_accepts_a_good_document_and_refuses_bad_ones() -> void:
	assert_eq(InputBindings.validate({"bindings": {}}), "")
	assert_eq(InputBindings.validate({"bindings": {"gameplay": {"jump": {"0": {"type": "key", "key": 70}, "1": null}}}}), "")
	assert_ne(InputBindings.validate("nope"), "")
	assert_ne(InputBindings.validate({"bindings": {"nowhere": {}}}), "")
	assert_ne(InputBindings.validate({"bindings": {"gameplay": {"jump": {"9": null}}}}), "", "no such slot")
	assert_ne(InputBindings.validate({"bindings": {"gameplay": {"jump": {"0": {"type": "key", "key": 0}}}}}), "")
