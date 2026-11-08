class_name ActiveInputDeviceChanged
extends RefCounted
## The player's last-used input device switched (`ActiveInputDevice`). Raised on `EventBus`
## only on a change, never per input event. Prompts subscribe and redraw; nothing is called
## into.

## An `ActiveInputDevice.Kind`.
var device: int
## The Godot device id of the gamepad that took over, or -1 when the keyboard did.
var joy_device: int


func _init(p_device: int, p_joy_device: int) -> void:
	device = p_device
	joy_device = p_joy_device
