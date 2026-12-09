class_name TestInputDriver
extends RefCounted
## Test helper: feeds real input events to GUIDE (what the engine would deliver) so a test goes
## through the same mappings, modifiers and triggers as a player. GUIDE reads them on its next
## process frame, so a test awaits one or two frames before asking an action for its value.
##
## GUIDE drops pad events from a device that is not connected (a headless or CI run has none), so
## pad events go out under a virtual stick GUIDE is told about.

static var _virtual_pad := 0
static var _held_keys: Array[Key] = []
static var _held_axes: Array[JoyAxis] = []
static var _held_buttons: Array[JoyButton] = []
static var _held_mouse_buttons: Array[MouseButton] = []


static func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	GUIDE.inject_input(event)
	_remember(_held_keys, code, pressed)


static func axis(axis_id: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = pad_device()
	event.axis = axis_id
	event.axis_value = value
	GUIDE.inject_input(event)
	_remember(_held_axes, axis_id, not is_zero_approx(value))


static func button(button_id: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = pad_device()
	event.button_index = button_id
	event.pressed = pressed
	GUIDE.inject_input(event)
	_remember(_held_buttons, button_id, pressed)


## The device id GUIDE accepts pad events under.
static func pad_device() -> int:
	if _virtual_pad == 0:
		_virtual_pad = GUIDE._input_state.connect_virtual_stick(0)
	return _virtual_pad


static func mouse_motion(relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	event.position = Vector2(100, 100) + relative
	GUIDE.inject_input(event)


static func mouse_button(button_id: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button_id
	event.pressed = pressed
	event.position = Vector2(100, 100)
	GUIDE.inject_input(event)
	_remember(_held_mouse_buttons, button_id, pressed)


static func release_all() -> void:
	for button_id in _held_mouse_buttons.duplicate():
		mouse_button(button_id, false)
	for code in _held_keys.duplicate():
		key(code, false)
	for axis_id in _held_axes.duplicate():
		axis(axis_id, 0.0)
	for button_id in _held_buttons.duplicate():
		button(button_id, false)


static func _remember(list: Array, id: Variant, held: bool) -> void:
	if held and not list.has(id):
		list.append(id)
	elif not held:
		list.erase(id)
