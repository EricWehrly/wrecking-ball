extends Node
## Adapter the toolkit's `controllers/ball.gd` still calls by autoload name (it hard-depends on
## `InputManager.current_scheme`, `get_movement_input()`, `is_braking()` and
## `trigger_haptic_feedback()`). Input itself is GUIDE (`BogInput`); this node mounts it and answers
## the ball's questions from the gameplay context. It declares no signals and writes no files.

const PRESET_WEIGHTY := "weighty"
const PRESET_FLOATY := "floaty"
const PRESET_ARCADE := "arcade"

## The ball's tuning. Replacing it raises `ControlSchemeChanged`.
var current_scheme: ControlScheme = ControlScheme.new():
	set(value):
		current_scheme = value
		EventBus.emit(ControlSchemeChanged.new(current_scheme))

var _jump_press_pending := false


func _ready() -> void:
	BogInput.mount(self)
	GameplayInputScheme.jump_action.just_triggered.connect(_on_jump_pressed)


func _exit_tree() -> void:
	if GameplayInputScheme.jump_action != null and GameplayInputScheme.jump_action.just_triggered.is_connected(_on_jump_pressed):
		GameplayInputScheme.jump_action.just_triggered.disconnect(_on_jump_pressed)


func get_movement_input() -> Vector3:
	return GameplayInputScheme.movement()


func is_braking() -> bool:
	return GameplayInputScheme.is_braking()


## True once per press of jump, for whoever asks first after the press.
func consume_jump_press() -> bool:
	var pressed := _jump_press_pending
	_jump_press_pending = false
	return pressed


func apply_preset(preset_name: String) -> void:
	var template := ControlScheme.new()
	match preset_name:
		PRESET_WEIGHTY:
			current_scheme = template.get_preset_weighty()
		PRESET_FLOATY:
			current_scheme = template.get_preset_floaty()
		PRESET_ARCADE:
			current_scheme = template.get_preset_arcade()
		_:
			current_scheme = ControlScheme.new()


## For code that edits fields of `current_scheme` in place (the debug and settings panels).
func notify_scheme_edited() -> void:
	EventBus.emit(ControlSchemeChanged.new(current_scheme))


func trigger_haptic_feedback(intensity: float, duration: float = 0.1) -> void:
	if not ActiveInputDevice.is_gamepad():
		return
	Input.start_joy_vibration(ActiveInputDevice.joy_device(), intensity * 0.3, intensity * 0.7, duration)


func _on_jump_pressed() -> void:
	_jump_press_pending = true
