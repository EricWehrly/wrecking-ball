extends GutTest
## The gameplay GUIDE context, driven with real key, stick, trigger and mouse events.

var _pause_requests := 0
var _reset_requests := 0
var _menu_events: Array[BuildMenuToggled] = []
var _device_changes: Array[ActiveInputDeviceChanged] = []


func after_each() -> void:
	TestInputDriver.release_all()
	BogInput.set_build_menu_open(false)
	InterfaceStack.reset()
	await _frames(2)


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func test_contexts_are_registered_under_stable_ids() -> void:
	assert_not_null(InputContexts.context_for(BogInputContexts.GAMEPLAY))
	assert_not_null(InputContexts.context_for(BogInputContexts.BUILD_MENU))
	assert_not_null(InputContexts.context_for(BogInputContexts.MENU))
	assert_eq(BogInputContexts.GAMEPLAY, &"gameplay")
	assert_eq(BogInputContexts.BUILD_MENU, &"build_menu")
	assert_eq(BogInputContexts.MENU, &"menu")


func test_gameplay_and_menu_are_enabled_and_build_menu_is_not() -> void:
	assert_true(GUIDE.is_mapping_context_enabled(InputContexts.context_for(BogInputContexts.GAMEPLAY)))
	assert_true(GUIDE.is_mapping_context_enabled(InputContexts.context_for(BogInputContexts.MENU)))
	assert_false(GUIDE.is_mapping_context_enabled(InputContexts.context_for(BogInputContexts.BUILD_MENU)))


func test_w_moves_forward_and_release_stops() -> void:
	TestInputDriver.key(KEY_W, true)
	await _frames(2)
	assert_lt(GameplayInputScheme.movement().z, -0.9, "forward is -z")
	assert_almost_eq(GameplayInputScheme.movement().x, 0.0, 0.01)
	TestInputDriver.key(KEY_W, false)
	await _frames(2)
	assert_eq(GameplayInputScheme.movement(), Vector3.ZERO)


func test_each_key_drives_its_own_direction() -> void:
	var expected := {KEY_S: Vector3(0, 0, 1), KEY_A: Vector3(-1, 0, 0), KEY_D: Vector3(1, 0, 0)}
	for code in expected:
		TestInputDriver.key(code, true)
		await _frames(2)
		assert_almost_eq(GameplayInputScheme.movement(), expected[code], Vector3(0.01, 0.01, 0.01), "key %d" % code)
		TestInputDriver.key(code, false)
		await _frames(2)


func test_a_diagonal_on_keys_is_unit_length() -> void:
	TestInputDriver.key(KEY_W, true)
	TestInputDriver.key(KEY_D, true)
	await _frames(2)
	var movement := GameplayInputScheme.movement()
	assert_almost_eq(movement.length(), 1.0, 0.01)
	assert_gt(movement.x, 0.5)
	assert_lt(movement.z, -0.5)


func test_left_stick_drives_movement_and_small_deflection_is_ignored() -> void:
	TestInputDriver.axis(JOY_AXIS_LEFT_Y, -1.0)
	await _frames(2)
	assert_lt(GameplayInputScheme.movement().z, -0.9, "stick up is forward")
	TestInputDriver.axis(JOY_AXIS_LEFT_Y, 0.0)
	TestInputDriver.axis(JOY_AXIS_LEFT_X, 1.0)
	await _frames(2)
	assert_gt(GameplayInputScheme.movement().x, 0.9, "stick right is right")
	TestInputDriver.axis(JOY_AXIS_LEFT_X, 0.0)
	TestInputDriver.axis(JOY_AXIS_LEFT_Y, -0.1)
	await _frames(2)
	assert_eq(GameplayInputScheme.movement(), Vector3.ZERO, "inside the deadzone")


func test_shape_movement_rescales_the_live_range() -> void:
	assert_eq(GameplayInputScheme.shape_movement(Vector2(0.1, 0.0)), Vector2.ZERO)
	assert_almost_eq(GameplayInputScheme.shape_movement(Vector2(0.6, 0.0)).x, 0.5, 0.001)
	assert_almost_eq(GameplayInputScheme.shape_movement(Vector2(3.0, 4.0)).length(), 1.0, 0.001)


func test_shift_and_left_trigger_brake() -> void:
	assert_false(GameplayInputScheme.is_braking())
	TestInputDriver.key(KEY_SHIFT, true)
	await _frames(2)
	assert_true(GameplayInputScheme.is_braking(), "shift")
	TestInputDriver.key(KEY_SHIFT, false)
	await _frames(2)
	TestInputDriver.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(2)
	assert_true(GameplayInputScheme.is_braking(), "left trigger")


func test_right_stick_and_q_e_turn_the_camera_at_a_rate() -> void:
	TestInputDriver.axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(2)
	assert_gt(GameplayInputScheme.look_rate().x, 0.9)
	TestInputDriver.axis(JOY_AXIS_RIGHT_X, 0.0)
	TestInputDriver.axis(JOY_AXIS_RIGHT_Y, 0.1)
	await _frames(2)
	assert_eq(GameplayInputScheme.look_rate(), Vector2.ZERO, "stick drift is ignored")
	TestInputDriver.axis(JOY_AXIS_RIGHT_Y, 0.0)
	TestInputDriver.key(KEY_Q, true)
	await _frames(2)
	assert_lt(GameplayInputScheme.look_rate().x, -0.9, "Q looks left")


func test_mouse_motion_reports_the_distance_moved_this_frame() -> void:
	TestInputDriver.mouse_motion(Vector2(6, -3))
	await _frames(1)
	var seen := GameplayInputScheme.look_mouse()
	assert_almost_eq(seen, Vector2(6, -3), Vector2(0.01, 0.01))
	await _frames(2)
	assert_eq(GameplayInputScheme.look_mouse(), Vector2.ZERO, "no motion this frame")


func test_jump_press_is_consumed_once() -> void:
	TestInputDriver.key(KEY_SPACE, true)
	await _frames(2)
	assert_true(InputManager.consume_jump_press())
	assert_false(InputManager.consume_jump_press())


func test_reset_press_raises_the_intent_event() -> void:
	_reset_requests = 0
	EventBus.subscribe(BallResetRequested, _count_reset)
	TestInputDriver.key(KEY_R, true)
	await _frames(2)
	EventBus.unsubscribe(BallResetRequested, _count_reset)
	assert_eq(_reset_requests, 1)


func test_escape_with_nothing_open_asks_for_the_pause_menu_once() -> void:
	_pause_requests = 0
	EventBus.unsubscribe(PauseMenuRequested, GameManager._on_pause_menu_requested)
	EventBus.subscribe(PauseMenuRequested, _count_pause)
	TestInputDriver.key(KEY_ESCAPE, true)
	await _frames(3)
	EventBus.unsubscribe(PauseMenuRequested, _count_pause)
	EventBus.subscribe(PauseMenuRequested, GameManager._on_pause_menu_requested)
	assert_eq(_pause_requests, 1, "Esc fires toggle and close together; one decision")


func test_the_build_menu_swaps_contexts_and_closes_from_the_interface_stack() -> void:
	_menu_events.clear()
	EventBus.subscribe(BuildMenuToggled, _record_menu_event)
	TestInputDriver.key(KEY_W, true)
	await _frames(2)
	assert_lt(GameplayInputScheme.movement().z, -0.9)

	BogInput.set_build_menu_open(true)
	await _frames(2)
	assert_true(BogInput.is_build_menu_open())
	assert_false(GameplayInputScheme.is_enabled(), "gameplay input is off while the menu is up")
	assert_eq(GameplayInputScheme.movement(), Vector3.ZERO, "held W no longer drives")
	assert_true(InterfaceStack.is_any_open())

	assert_true(InterfaceStack.close_top())
	await _frames(2)
	EventBus.unsubscribe(BuildMenuToggled, _record_menu_event)
	assert_false(BogInput.is_build_menu_open())
	assert_true(GameplayInputScheme.is_enabled())
	assert_eq(_menu_events.size(), 2)
	assert_true(_menu_events[0].open)
	assert_false(_menu_events[1].open)


func test_the_build_menu_key_toggles_the_menu() -> void:
	TestInputDriver.key(KEY_B, true)
	await _frames(2)
	assert_true(BogInput.is_build_menu_open(), "B opens")
	TestInputDriver.key(KEY_B, false)
	await _frames(2)
	TestInputDriver.key(KEY_B, true)
	await _frames(2)
	assert_false(BogInput.is_build_menu_open(), "B closes")


func test_active_input_device_follows_the_last_touched_device() -> void:
	ActiveInputDevice.reset()
	_device_changes.clear()
	EventBus.subscribe(ActiveInputDeviceChanged, _record_device_change)
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	pad.device = 2
	assert_true(ActiveInputDevice.observe(pad))
	assert_true(ActiveInputDevice.is_gamepad())
	assert_eq(ActiveInputDevice.joy_device(), 2)
	assert_false(ActiveInputDevice.observe(pad), "no change, no event")
	var drift := InputEventJoypadMotion.new()
	drift.axis_value = 0.2
	assert_false(ActiveInputDevice.observe(drift), "stick drift is not a decision")
	var motion := InputEventMouseMotion.new()
	assert_false(ActiveInputDevice.observe(motion), "mouse motion is not a decision")
	var key := InputEventKey.new()
	key.pressed = true
	assert_true(ActiveInputDevice.observe(key))
	assert_false(ActiveInputDevice.is_gamepad())
	EventBus.unsubscribe(ActiveInputDeviceChanged, _record_device_change)
	assert_eq(_device_changes.size(), 2)
	ActiveInputDevice.reset()


func _count_reset(_event: BallResetRequested) -> void:
	_reset_requests += 1


func _count_pause(_event: PauseMenuRequested) -> void:
	_pause_requests += 1


func _record_menu_event(event: BuildMenuToggled) -> void:
	_menu_events.append(event)


func _record_device_change(event: ActiveInputDeviceChanged) -> void:
	_device_changes.append(event)
