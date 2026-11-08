class_name ActiveInputDevice
extends Node
## Which device the player touched last: the keyboard (and mouse) or a gamepad. Every prompt that
## shows a control reads `current()` and redraws on `ActiveInputDeviceChanged`.
##
## Not GUIDE: its action values merge every device and it keeps no last-device state. Judged from
## raw events in `_input`, ahead of anything that consumes them. A stick or trigger counts only
## past `AXIS_THRESHOLD`, so idle drift never steals the prompts. Mouse motion counts for nothing
## (a bump of the desk is not a decision); a click does. Unplugging the active pad falls back to
## the keyboard. Starts on the keyboard, even with a pad plugged in.
##
## State is static so a reader needs no node; `observe()` is the one seam tests drive.

enum Kind { KEYBOARD, GAMEPAD }

const AXIS_THRESHOLD := 0.5

static var _kind := Kind.KEYBOARD
static var _joy_device := -1
static var _instance: ActiveInputDevice


## Adds the one tracker under `host`; safe to call again.
static func mount(host: Node) -> void:
	if _instance != null and is_instance_valid(_instance):
		return
	_instance = ActiveInputDevice.new()
	_instance.name = "ActiveInputDevice"
	host.add_child(_instance)


static func current() -> Kind:
	return _kind


static func is_gamepad() -> bool:
	return _kind == Kind.GAMEPAD


## The gamepad that was used last, or -1 while the keyboard is active.
static func joy_device() -> int:
	return _joy_device


## Feeds one raw event. Returns true when it switched the active device.
static func observe(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo and _switch(Kind.KEYBOARD, -1)
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed and _switch(Kind.KEYBOARD, -1)
	if event is InputEventJoypadButton:
		var button := event as InputEventJoypadButton
		return button.pressed and _switch(Kind.GAMEPAD, button.device)
	if event is InputEventJoypadMotion:
		var motion := event as InputEventJoypadMotion
		return absf(motion.axis_value) >= AXIS_THRESHOLD and _switch(Kind.GAMEPAD, motion.device)
	return false


## Tests only: back to the keyboard without raising anything.
static func reset() -> void:
	_kind = Kind.KEYBOARD
	_joy_device = -1


static func _switch(kind: Kind, joy: int) -> bool:
	if kind == _kind and joy == _joy_device:
		return false
	_kind = kind
	_joy_device = joy
	Log.info("input", "active input device: %s%s" % [
			"gamepad" if kind == Kind.GAMEPAD else "keyboard",
			" (pad %d)" % joy if kind == Kind.GAMEPAD else ""])
	EventBus.emit(ActiveInputDeviceChanged.new(kind, joy))
	return true


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _enter_tree() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _exit_tree() -> void:
	Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	observe(event)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and _kind == Kind.GAMEPAD and device == _joy_device:
		_switch(Kind.KEYBOARD, -1)
