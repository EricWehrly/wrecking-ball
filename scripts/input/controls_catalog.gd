class_name ControlsCatalog
extends RefCounted
## What the Controls settings tab lists: every player-rebindable slot of the shown contexts, with a
## readable name, the device it belongs to, and the input it holds right now. Built from the
## registered GUIDE contexts, so a new action shows up with no UI change; only a name worth
## improving needs an entry in `ACTION_NAMES`.
##
## A slot is listed when its default is a single press-style input (key, mouse button, pad button,
## trigger or stick direction): those are what the rebind capture can produce. Stick and mouse-motion
## slots are not rebindable here.

const SHOWN_CONTEXTS: Array[StringName] = [WbInputContexts.GAMEPLAY, WbInputContexts.SWING]

const ACTION_NAMES := {
	&"move": "Walk",
	&"look_rate": "Turn camera",
	&"jump": "Jump",
	&"dodge": "Dodge",
	&"footwork": "Footwork toggle",
	&"reset": "Reset",
	&"accelerate": "Spin faster",
	&"lock": "Lock / brake",
	&"chain_extend": "Extend chain",
	&"chain_retract": "Retract chain",
}

const MOUSE_BUTTON_NAMES := {
	MOUSE_BUTTON_LEFT: "Left click",
	MOUSE_BUTTON_RIGHT: "Right click",
	MOUSE_BUTTON_MIDDLE: "Middle click",
	MOUSE_BUTTON_WHEEL_UP: "Wheel up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel down",
	MOUSE_BUTTON_XBUTTON1: "Mouse back",
	MOUSE_BUTTON_XBUTTON2: "Mouse forward",
}

const PAD_BUTTON_NAMES := {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "Left stick click",
	JOY_BUTTON_RIGHT_STICK: "Right stick click",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up",
	JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right",
}

const PAD_AXIS_NAMES := {
	JOY_AXIS_LEFT_X: "Left stick",
	JOY_AXIS_LEFT_Y: "Left stick",
	JOY_AXIS_RIGHT_X: "Right stick",
	JOY_AXIS_RIGHT_Y: "Right stick",
	JOY_AXIS_TRIGGER_LEFT: "LT",
	JOY_AXIS_TRIGGER_RIGHT: "RT",
}


## One row per listed slot: {context, action, slot, label, device, device_types, input, rebound}.
static func rows() -> Array[Dictionary]:
	InputContexts.ensure_all()
	var out: Array[Dictionary] = []
	for context_id in SHOWN_CONTEXTS:
		var context := InputContexts.context_for(context_id)
		if context == null:
			continue
		for mapping: GUIDEActionMapping in context.mappings:
			for slot in mapping.input_mappings.size():
				if is_listed(context_id, mapping, slot):
					out.append(_row(context_id, mapping, slot))
	return out


static func is_listed(context_id: StringName, mapping: GUIDEActionMapping, slot: int) -> bool:
	var input := mapping.input_mappings[slot].input
	var analog_axis_of_a_non_bool_action := input is GUIDEInputJoyAxis1D \
			and mapping.action.action_value_type != GUIDEAction.GUIDEActionValueType.BOOL
	return InputContexts.is_slot_remappable(context_id, mapping.action.name, slot) \
			and _is_press_style(input) and not analog_axis_of_a_non_bool_action


static func context_title(context_id: StringName) -> String:
	var context := InputContexts.context_for(context_id)
	return context.display_name if context != null and not context.display_name.is_empty() else String(context_id).capitalize()


static func device_types_for(input: GUIDEInput) -> Array[GUIDEInput.DeviceType]:
	var out: Array[GUIDEInput.DeviceType] = []
	if input is GUIDEInputKey or input is GUIDEInputMouseButton:
		out.append(GUIDEInput.DeviceType.KEYBOARD)
		out.append(GUIDEInput.DeviceType.MOUSE)
	else:
		out.append(GUIDEInput.DeviceType.JOY)
	return out


static func input_text(input: GUIDEInput) -> String:
	if input == null:
		return "Unbound"
	if input is GUIDEInputKey:
		return _key_text(input as GUIDEInputKey)
	if input is GUIDEInputMouseButton:
		var button := (input as GUIDEInputMouseButton).button
		return MOUSE_BUTTON_NAMES.get(button, "Mouse %d" % button)
	if input is GUIDEInputJoyButton:
		var pad_button := (input as GUIDEInputJoyButton).button
		return PAD_BUTTON_NAMES.get(pad_button, "Button %d" % pad_button)
	if input is GUIDEInputJoyAxis1D:
		var axis := (input as GUIDEInputJoyAxis1D).axis
		return PAD_AXIS_NAMES.get(axis, "Axis %d" % axis)
	if input is GUIDEInputJoyDirection:
		var direction := input as GUIDEInputJoyDirection
		var sign_text := "+" if direction.direction == GUIDEInputJoyDirection.Direction.POSITIVE else "-"
		return "%s %s" % [PAD_AXIS_NAMES.get(direction.axis, "Axis %d" % direction.axis), sign_text]
	return "?"


static func _row(context_id: StringName, mapping: GUIDEActionMapping, slot: int) -> Dictionary:
	var default_input := mapping.input_mappings[slot].input
	var input := InputBindings.bound_input(context_id, mapping.action.name, slot)
	return {
		"context": context_id,
		"action": mapping.action.name,
		"slot": slot,
		"label": _label(mapping, slot),
		"device": "Keyboard / mouse" if device_types_for(default_input).has(GUIDEInput.DeviceType.KEYBOARD) else "Gamepad",
		"device_types": device_types_for(default_input),
		"input": input,
		"rebound": InputBindings.is_rebound(context_id, mapping.action.name, slot),
	}


static func _label(mapping: GUIDEActionMapping, slot: int) -> String:
	var name_text: String = ACTION_NAMES.get(mapping.action.name, String(mapping.action.name).capitalize())
	if mapping.action.action_value_type != GUIDEAction.GUIDEActionValueType.AXIS_2D:
		return name_text
	return "%s %s" % [name_text, _direction_word(mapping.input_mappings[slot])]


## "left" / "right" / "forward" / "back" for a key or button that feeds one direction of a 2D axis
## (`InputMappingBuilder.key_direction`: swizzle moves it to y, negate flips it).
static func _direction_word(input_mapping: GUIDEInputMapping) -> String:
	var vertical := false
	var negative := false
	for modifier in input_mapping.modifiers:
		if modifier is GUIDEModifierInputSwizzle:
			vertical = true
		elif modifier is GUIDEModifierNegate:
			negative = true
	if vertical:
		return "forward" if negative else "back"
	return "left" if negative else "right"


static func _is_press_style(input: GUIDEInput) -> bool:
	return input is GUIDEInputKey or input is GUIDEInputMouseButton or input is GUIDEInputJoyButton \
			or input is GUIDEInputJoyAxis1D or input is GUIDEInputJoyDirection


static func _key_text(key_input: GUIDEInputKey) -> String:
	var parts: Array[String] = []
	if key_input.control:
		parts.append("Ctrl")
	if key_input.alt:
		parts.append("Alt")
	if key_input.shift:
		parts.append("Shift")
	if key_input.meta:
		parts.append("Meta")
	parts.append(OS.get_keycode_string(key_input.key))
	return "+".join(parts)
