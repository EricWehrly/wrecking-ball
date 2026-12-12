class_name InputMappingBuilder
extends RefCounted
## Small constructors for GUIDE mappings so a scheme reads as a table of bindings.


static func key(code: Key) -> GUIDEInputKey:
	var input := GUIDEInputKey.new()
	input.key = code
	return input


static func pad_button(button: JoyButton) -> GUIDEInputJoyButton:
	var input := GUIDEInputJoyButton.new()
	input.button = button
	return input


## A pad trigger is an axis; a Pressed trigger's actuation threshold turns it into a press.
static func pad_axis(axis: JoyAxis) -> GUIDEInputJoyAxis1D:
	var input := GUIDEInputJoyAxis1D.new()
	input.axis = axis
	return input


static func pad_stick(x_axis: JoyAxis, y_axis: JoyAxis) -> GUIDEInputJoyAxis2D:
	var input := GUIDEInputJoyAxis2D.new()
	input.x = x_axis
	input.y = y_axis
	return input


## Press-triggered input (fires once per press).
static func pressed(input: GUIDEInput) -> GUIDEInputMapping:
	var input_mapping := GUIDEInputMapping.new()
	input_mapping.input = input
	input_mapping.triggers = [GUIDETriggerPressed.new()] as Array[GUIDETrigger]
	return input_mapping


static func mouse_button(button: MouseButton) -> GUIDEInputMouseButton:
	var input := GUIDEInputMouseButton.new()
	input.button = button
	return input


## Fires once on press, then again every `interval` seconds after `initial_delay` while held.
static func pulsed(input: GUIDEInput, initial_delay: float = 0.3, interval: float = 0.1) -> GUIDEInputMapping:
	var pulse := GUIDETriggerPulse.new()
	pulse.initial_delay = initial_delay
	pulse.pulse_interval = interval
	var input_mapping := GUIDEInputMapping.new()
	input_mapping.input = input
	input_mapping.triggers = [pulse] as Array[GUIDETrigger]
	return input_mapping


## Continuously-valued input with optional modifiers (no trigger: GUIDE's implicit Down).
static func continuous(input: GUIDEInput, modifiers: Array[GUIDEModifier] = []) -> GUIDEInputMapping:
	var input_mapping := GUIDEInputMapping.new()
	input_mapping.input = input
	input_mapping.modifiers = modifiers
	return input_mapping


## A key contributing one direction of a 2D axis: `direction` is in GUIDE's axis space (x right,
## y down). A key reports (1, 0); swizzle moves it to y and negate flips it.
static func key_direction(code: Key, direction: Vector2i) -> GUIDEInputMapping:
	return continuous(key(code), _direction_modifiers(direction))


## A pad button contributing one direction of a 2D axis, as `key_direction`.
static func button_direction(button: JoyButton, direction: Vector2i) -> GUIDEInputMapping:
	return continuous(pad_button(button), _direction_modifiers(direction))


static func _direction_modifiers(direction: Vector2i) -> Array[GUIDEModifier]:
	var modifiers: Array[GUIDEModifier] = []
	if direction.y != 0:
		modifiers.append(GUIDEModifierInputSwizzle.new())
	var sign_flip := (direction.x + direction.y) < 0
	if sign_flip:
		modifiers.append(GUIDEModifierNegate.new())
	return modifiers


static func deadzone(lower: float) -> GUIDEModifierDeadzone:
	var modifier := GUIDEModifierDeadzone.new()
	modifier.lower_threshold = lower
	return modifier


static func mapping(action: GUIDEAction, input_mappings: Array[GUIDEInputMapping]) -> GUIDEActionMapping:
	var action_mapping := GUIDEActionMapping.new()
	action_mapping.action = action
	action_mapping.input_mappings = input_mappings
	return action_mapping
