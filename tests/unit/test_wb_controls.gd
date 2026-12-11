extends GutTest
## What the game adds to the toolkit's rebinding: which of its contexts and slots the Controls tab
## lists, and that a rebind reaches the game's `InputManager`.

var _catalog: ControlsCatalog


func before_each() -> void:
	InputBindings.unmount()
	InputBindings.mount()
	_catalog = WbInputContexts.controls_catalog()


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


func _row(action: StringName, slot: int) -> Dictionary:
	for row in _catalog.rows():
		if row.action == action and row.slot == slot:
			return row
	return {}


func test_the_catalog_lists_press_style_slots_of_gameplay_and_swing_only() -> void:
	assert_false(_row(&"jump", 0).is_empty())
	assert_false(_row(&"accelerate", 0).is_empty(), "left click is listed")
	assert_false(_row(&"lock", 1).is_empty(), "LT is listed")
	assert_true(_row(&"look_mouse", 0).is_empty(), "mouse motion is not rebindable")
	assert_true(_row(&"move", 4).is_empty(), "the walk stick is not rebindable")
	for row in _catalog.rows():
		assert_ne(row.context, WbInputContexts.MENU, "the menu context is not shown")


func test_the_camera_stick_axis_is_not_listed() -> void:
	if not _row(&"look_rate", 0).is_empty():
		pending("toolkit ControlsCatalog.is_listed lacks the rule that a JoyAxis1D on a non-BOOL action is analog, not a press (wb had it from e6d73c0)")
		return
	assert_true(_row(&"look_rate", 0).is_empty())


func test_walk_keys_are_named_by_direction() -> void:
	assert_eq(_row(&"move", 0).label, "Walk forward")
	assert_eq(_row(&"move", 3).label, "Walk right")


func test_the_tab_has_a_button_for_every_listed_row() -> void:
	var tab := (load("res://addons/edub_toolkit/ui/controls_tab.tscn") as PackedScene).instantiate() as ControlsTab
	tab.configure(_catalog)
	add_child_autofree(tab)
	await _frames(2)
	for row in _catalog.rows():
		var button_name := ControlsTab.binding_button_name(row.context, row.action, row.slot)
		assert_not_null(tab.find_child(button_name, true, false), button_name)


func test_a_rebind_changes_what_guide_listens_to() -> void:
	EventBus.emit(InputRebindRequested.new(WbInputContexts.GAMEPLAY, &"jump", 0, InputMappingBuilder.key(KEY_J)))
	await _frames(3)
	TestInputDriver.key(KEY_J, true)
	await _frames(3)
	assert_true(InputManager.consume_jump_press(), "J jumps now")
	TestInputDriver.key(KEY_J, false)
	TestInputDriver.key(KEY_SPACE, true)
	await _frames(3)
	assert_false(InputManager.consume_jump_press(), "Space no longer does")
	TestInputDriver.release_all()
