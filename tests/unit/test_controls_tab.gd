extends GutTest
## The Controls settings tab: what it lists, what its buttons raise, and the codec's mouse buttons.

var _tab: ControlsTab


func before_each() -> void:
	InputBindings.unmount()
	InputBindings.mount()
	_tab = (load("res://scenes/ui/controls_tab.tscn") as PackedScene).instantiate() as ControlsTab
	add_child_autofree(_tab)
	await _frames(2)


func after_each() -> void:
	await _settle_detector()
	EventBus.emit(InputRebindResetAllRequested.new())
	await _frames(2)
	InputBindings.unmount()
	await InputBindings.service().delete_document(InputBindings.document_ref())
	InputBindings.mount()
	await _frames(2)


## A started capture disables every mapping context until the detector finishes; a test that fakes
## the result would otherwise leave input dead for the next script.
func _settle_detector() -> void:
	for attempt in 8:
		if not _tab._detector.is_detecting:
			return
		_tab._detector.abort_detection()
		await _frames(2)


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func _row(action: StringName, slot: int) -> Dictionary:
	for row in ControlsCatalog.rows():
		if row.action == action and row.slot == slot:
			return row
	return {}


func _binding_button(action: StringName, slot: int) -> Button:
	return _tab.find_child("Binding_%s_%s_%d" % [WbInputContexts.GAMEPLAY, action, slot], true, false) as Button


func test_the_catalog_lists_press_style_slots_and_skips_motion_and_sticks() -> void:
	assert_false(_row(&"jump", 0).is_empty())
	assert_false(_row(&"accelerate", 0).is_empty(), "left click is listed")
	assert_false(_row(&"lock", 1).is_empty(), "LT is listed")
	assert_true(_row(&"look_rate", 0).is_empty(), "the camera stick is analog, not a press")
	assert_true(_row(&"look_mouse", 0).is_empty(), "mouse motion is not rebindable")
	assert_true(_row(&"move", 4).is_empty(), "the walk stick is not rebindable")


func test_walk_keys_are_named_by_direction() -> void:
	assert_eq(_row(&"move", 0).label, "Walk forward")
	assert_eq(_row(&"move", 1).label, "Walk back")
	assert_eq(_row(&"move", 2).label, "Walk left")
	assert_eq(_row(&"move", 3).label, "Walk right")


func test_input_text_names_keys_mouse_and_pad_inputs() -> void:
	assert_eq(ControlsCatalog.input_text(InputMappingBuilder.key(KEY_SPACE)), "Space")
	assert_eq(ControlsCatalog.input_text(InputMappingBuilder.pad_button(JOY_BUTTON_A)), "A")
	assert_eq(ControlsCatalog.input_text(null), "Unbound")
	var left_click := GUIDEInputMouseButton.new()
	left_click.button = MOUSE_BUTTON_LEFT
	assert_eq(ControlsCatalog.input_text(left_click), "Left click")


func test_the_tab_has_a_button_for_every_listed_row() -> void:
	for row in ControlsCatalog.rows():
		var found := _tab.find_child("Binding_%s_%s_%d" % [row.context, row.action, row.slot], true, false)
		assert_not_null(found, "%s slot %d" % [row.action, row.slot])


func test_a_rebound_slot_shows_its_new_input_and_enables_default() -> void:
	EventBus.emit(InputRebindRequested.new(WbInputContexts.GAMEPLAY, &"jump", 0, InputMappingBuilder.key(KEY_J)))
	_tab.visible = false
	_tab.visible = true
	await _frames(2)
	assert_eq(_binding_button(&"jump", 0).text, "J")
	var restore := _tab.find_child("Restore_%s_jump_0" % WbInputContexts.GAMEPLAY, true, false) as Button
	assert_false(restore.disabled)


func test_default_button_raises_a_restore() -> void:
	EventBus.emit(InputRebindRequested.new(WbInputContexts.GAMEPLAY, &"jump", 0, InputMappingBuilder.key(KEY_J)))
	_tab.visible = false
	_tab.visible = true
	await _frames(2)
	var restore := _tab.find_child("Restore_%s_jump_0" % WbInputContexts.GAMEPLAY, true, false) as Button
	restore.pressed.emit()
	await _frames(3)
	assert_false(InputBindings.is_rebound(WbInputContexts.GAMEPLAY, &"jump", 0))
	assert_eq(_binding_button(&"jump", 0).text, "Space")


func test_clicking_a_binding_starts_listening_and_a_detected_input_rebinds() -> void:
	_binding_button(&"jump", 0).pressed.emit()
	assert_true(_tab.is_listening())
	assert_eq(_binding_button(&"jump", 0).text, ControlsTab.PENDING_TEXT, "the prompt waits for the detector")
	_tab._detector.detection_started.emit()
	assert_eq(_binding_button(&"jump", 0).text, ControlsTab.LISTENING_TEXT)
	_tab._detector.input_detected.emit(InputMappingBuilder.key(KEY_J))
	await _frames(3)
	assert_false(_tab.is_listening())
	assert_eq(_binding_button(&"jump", 0).text, "J")


func test_a_cancelled_capture_changes_nothing() -> void:
	_binding_button(&"jump", 0).pressed.emit()
	_tab._detector.input_detected.emit(null)
	await _frames(3)
	assert_false(InputBindings.is_rebound(WbInputContexts.GAMEPLAY, &"jump", 0))
	assert_eq(_binding_button(&"jump", 0).text, "Space")


func test_taking_a_held_key_swaps_and_both_rows_update() -> void:
	_binding_button(&"jump", 0).pressed.emit()
	_tab._detector.input_detected.emit(InputMappingBuilder.key(KEY_R))
	await _frames(3)
	assert_eq(_binding_button(&"jump", 0).text, "R")
	assert_eq(_binding_button(&"reset", 0).text, "Space")


func test_mouse_buttons_survive_the_codec() -> void:
	var right_click := GUIDEInputMouseButton.new()
	right_click.button = MOUSE_BUTTON_RIGHT
	var encoded := InputBindingCodec.encode(right_click)
	assert_eq(InputBindingCodec.validate(encoded), "")
	var decoded := InputBindingCodec.decode(encoded) as GUIDEInputMouseButton
	assert_eq(decoded.button, MOUSE_BUTTON_RIGHT)
	assert_ne(InputBindingCodec.validate({"type": "mouse_button", "button": 0}), "")


func test_a_mouse_button_rebind_is_stored_and_applied() -> void:
	var middle := GUIDEInputMouseButton.new()
	middle.button = MOUSE_BUTTON_MIDDLE
	EventBus.emit(InputRebindRequested.new(WbInputContexts.GAMEPLAY, &"jump", 0, middle))
	await _frames(2)
	var held := InputBindings.bound_input(WbInputContexts.GAMEPLAY, &"jump", 0)
	assert_true(held is GUIDEInputMouseButton)
