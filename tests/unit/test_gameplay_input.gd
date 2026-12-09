extends GutTest
## The gameplay GUIDE context, driven with real key, stick, trigger and mouse events.

var _pause_requests := 0
var _device_changes: Array[ActiveInputDeviceChanged] = []


func after_each() -> void:
	TestInputDriver.release_all()
	InterfaceStack.reset()
	await _frames(2)


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func test_contexts_are_registered_under_stable_ids() -> void:
	assert_not_null(InputContexts.context_for(WbInputContexts.GAMEPLAY))
	assert_not_null(InputContexts.context_for(WbInputContexts.MENU))
	assert_eq(WbInputContexts.GAMEPLAY, &"gameplay")
	assert_eq(WbInputContexts.MENU, &"menu")


func test_gameplay_and_menu_are_enabled() -> void:
	assert_true(GUIDE.is_mapping_context_enabled(InputContexts.context_for(WbInputContexts.GAMEPLAY)))
	assert_true(GUIDE.is_mapping_context_enabled(InputContexts.context_for(WbInputContexts.MENU)))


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
	assert_almost_eq(GameplayInputScheme.shape_movement(Vector2(0.6, 0.0)).x, pow(0.5, GameplayInputScheme.MOVE_RESPONSE_EXPONENT), 0.001, "half the live range, curved")
	assert_lt(GameplayInputScheme.shape_movement(Vector2(0.3, 0.0)).x, 0.05, "a light touch creeps")
	assert_almost_eq(GameplayInputScheme.shape_movement(Vector2(3.0, 4.0)).length(), 1.0, 0.001)


func test_shift_and_b_dodge() -> void:
	_dodges = 0
	GameplayInputScheme.dodge_action.just_triggered.connect(_on_dodge)
	TestInputDriver.key(KEY_SHIFT, true)
	await _frames(2)
	TestInputDriver.key(KEY_SHIFT, false)
	TestInputDriver.button(JOY_BUTTON_B, true)
	await _frames(2)
	GameplayInputScheme.dodge_action.just_triggered.disconnect(_on_dodge)
	assert_eq(_dodges, 2, "Shift and B")


var _dodges := 0


func _on_dodge() -> void:
	_dodges += 1


func test_right_stick_x_and_q_e_turn_the_camera_at_a_rate() -> void:
	TestInputDriver.axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(2)
	assert_gt(GameplayInputScheme.look_rate().x, 0.9, "the right stick looks right")
	TestInputDriver.axis(JOY_AXIS_RIGHT_X, 0.0)
	TestInputDriver.button(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _frames(2)
	assert_eq(GameplayInputScheme.look_rate(), Vector2.ZERO, "the shoulders are the chain's")
	TestInputDriver.button(JOY_BUTTON_RIGHT_SHOULDER, false)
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


func test_escape_with_nothing_open_asks_for_the_pause_menu_once() -> void:
	_pause_requests = 0
	EventBus.unsubscribe(PauseMenuRequested, GameManager._on_pause_menu_requested)
	EventBus.subscribe(PauseMenuRequested, _count_pause)
	TestInputDriver.key(KEY_ESCAPE, true)
	await _frames(3)
	EventBus.unsubscribe(PauseMenuRequested, _count_pause)
	EventBus.subscribe(PauseMenuRequested, GameManager._on_pause_menu_requested)
	assert_eq(_pause_requests, 1, "Esc fires toggle and close together; one decision")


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


func _count_pause(_event: PauseMenuRequested) -> void:
	_pause_requests += 1


func _record_device_change(event: ActiveInputDeviceChanged) -> void:
	_device_changes.append(event)


func test_left_click_and_rt_accelerate_right_click_and_lt_lock() -> void:
	SwingInputScheme.enable()
	TestInputDriver.mouse_button(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	assert_true(SwingInputScheme.accelerate_held(), "left click held")
	TestInputDriver.mouse_button(MOUSE_BUTTON_LEFT, false)
	TestInputDriver.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _frames(2)
	assert_true(SwingInputScheme.accelerate_held(), "RT held")
	TestInputDriver.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	TestInputDriver.mouse_button(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	assert_true(SwingInputScheme.lock_held(), "right click held")
	TestInputDriver.mouse_button(MOUSE_BUTTON_RIGHT, false)
	TestInputDriver.axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(2)
	assert_true(SwingInputScheme.lock_held(), "LT held")
	SwingInputScheme.disable()


func test_the_wheel_and_bumpers_move_the_chain() -> void:
	SwingInputScheme.enable()
	_chain_steps = 0
	SwingInputScheme.chain_extend_action.just_triggered.connect(_on_chain_step)
	SwingInputScheme.chain_retract_action.just_triggered.connect(_on_chain_step)
	TestInputDriver.mouse_button(MOUSE_BUTTON_WHEEL_UP, true)
	TestInputDriver.mouse_button(MOUSE_BUTTON_WHEEL_UP, false)
	await _frames(2)
	assert_eq(_chain_steps, 1, "one wheel notch is one step")
	TestInputDriver.button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(2)
	assert_eq(_chain_steps, 2, "LB steps on press")
	await _frames(45)
	assert_gt(_chain_steps, 3, "a held bumper repeats")
	SwingInputScheme.chain_extend_action.just_triggered.disconnect(_on_chain_step)
	SwingInputScheme.chain_retract_action.just_triggered.disconnect(_on_chain_step)
	SwingInputScheme.disable()


var _chain_steps := 0


func _on_chain_step() -> void:
	_chain_steps += 1
