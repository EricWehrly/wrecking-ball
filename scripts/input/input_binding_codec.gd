class_name InputBindingCodec
extends RefCounted
## One GUIDEInput <-> a JSON-safe Dictionary, the form the `input_bindings`
## document stores. Described by value (`{"type": "key", "key": 69}`), never by
## resource path, so a rename or a GUIDE upgrade can't strand a saved binding.
## Only the five kinds a rebind can produce are encoded; anything else is `{}`.
##
## Payload integers come back as floats after a JSON round trip: every numeric
## field is coerced with `int()` on decode and validated as integral.

const TYPE_KEY := "key"
const TYPE_MOUSE_BUTTON := "mouse_button"
const TYPE_JOY_BUTTON := "joy_button"
const TYPE_JOY_AXIS := "joy_axis_1d"
const TYPE_JOY_DIRECTION := "joy_direction"

const _MODIFIER_FIELDS: Array[String] = ["shift", "control", "alt", "meta"]
const _KEY_FLAG_FIELDS: Array[String] = ["shift", "control", "alt", "meta", "allow_additional_modifiers"]


static func encode(input: GUIDEInput) -> Dictionary:
	if input is GUIDEInputKey:
		var key := input as GUIDEInputKey
		var out := {"type": TYPE_KEY, "key": int(key.key)}
		for field in _MODIFIER_FIELDS:
			if key.get(field):
				out[field] = true
		if not key.allow_additional_modifiers:
			out["allow_additional_modifiers"] = false
		return out
	if input is GUIDEInputMouseButton:
		return {"type": TYPE_MOUSE_BUTTON, "button": int((input as GUIDEInputMouseButton).button)}
	if input is GUIDEInputJoyButton:
		var button := input as GUIDEInputJoyButton
		return {"type": TYPE_JOY_BUTTON, "button": int(button.button), "joy_index": button.joy_index}
	if input is GUIDEInputJoyAxis1D:
		var axis := input as GUIDEInputJoyAxis1D
		return {"type": TYPE_JOY_AXIS, "axis": int(axis.axis), "joy_index": axis.joy_index}
	if input is GUIDEInputJoyDirection:
		var direction := input as GUIDEInputJoyDirection
		return {"type": TYPE_JOY_DIRECTION, "axis": int(direction.axis), "direction": int(direction.direction),
				"joy_index": direction.joy_index}
	return {}


## Null when `data` is not a valid encoding (see `validate`).
static func decode(data: Variant) -> GUIDEInput:
	if not validate(data).is_empty():
		return null
	var d: Dictionary = data
	match d.type:
		TYPE_KEY:
			var key := GUIDEInputKey.new()
			key.key = int(d.key) as Key
			for field in _MODIFIER_FIELDS:
				key.set(field, bool(d.get(field, false)))
			key.allow_additional_modifiers = bool(d.get("allow_additional_modifiers", true))
			return key
		TYPE_MOUSE_BUTTON:
			var mouse_button := GUIDEInputMouseButton.new()
			mouse_button.button = int(d.button) as MouseButton
			return mouse_button
		TYPE_JOY_BUTTON:
			var button := GUIDEInputJoyButton.new()
			button.button = int(d.button) as JoyButton
			button.joy_index = int(d.get("joy_index", -1))
			return button
		TYPE_JOY_AXIS:
			var axis := GUIDEInputJoyAxis1D.new()
			axis.axis = int(d.axis) as JoyAxis
			axis.joy_index = int(d.get("joy_index", -1))
			return axis
		_:
			var direction := GUIDEInputJoyDirection.new()
			direction.axis = int(d.axis) as JoyAxis
			direction.direction = int(d.direction) as GUIDEInputJoyDirection.Direction
			direction.joy_index = int(d.get("joy_index", -1))
			return direction


## '' when `data` is a well-formed encoding, else why not.
static func validate(data: Variant) -> String:
	if not data is Dictionary:
		return "input is not an object"
	var d: Dictionary = data
	match d.get("type"):
		TYPE_KEY:
			var key_error := _check_int(d, "key", 1, KEY_CODE_MASK)
			if not key_error.is_empty():
				return key_error
			for field in _KEY_FLAG_FIELDS:
				if d.has(field) and not d[field] is bool:
					return "%s is not true/false" % field
			return ""
		TYPE_MOUSE_BUTTON:
			return _check_int(d, "button", MOUSE_BUTTON_LEFT, MOUSE_BUTTON_XBUTTON2)
		TYPE_JOY_BUTTON:
			var button_error := _check_int(d, "button", 0, JOY_BUTTON_MAX - 1)
			return button_error if not button_error.is_empty() else _check_joy_index(d)
		TYPE_JOY_AXIS:
			var axis_error := _check_int(d, "axis", 0, JOY_AXIS_MAX - 1)
			return axis_error if not axis_error.is_empty() else _check_joy_index(d)
		TYPE_JOY_DIRECTION:
			var dir_axis_error := _check_int(d, "axis", 0, JOY_AXIS_MAX - 1)
			if not dir_axis_error.is_empty():
				return dir_axis_error
			var dir_error := _check_int(d, "direction", 0, GUIDEInputJoyDirection.Direction.NEGATIVE)
			return dir_error if not dir_error.is_empty() else _check_joy_index(d)
		_:
			return "unknown input type %s" % [d.get("type")]


static func _check_joy_index(d: Dictionary) -> String:
	return _check_int(d, "joy_index", -1, 15) if d.has("joy_index") else ""


static func _check_int(d: Dictionary, field: String, low: int, high: int) -> String:
	var value: Variant = d.get(field)
	if not (value is int or value is float):
		return "%s is not a number" % field
	if value != floorf(float(value)):
		return "%s is not a whole number" % field
	if int(value) < low or int(value) > high:
		return "%s is out of range" % field
	return ""
