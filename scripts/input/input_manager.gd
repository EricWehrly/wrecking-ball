extends Node
## Autoload that mounts the game's GUIDE input (`BogInput`) once per run and answers the one
## question gameplay asks of it that GUIDE does not keep between frames: was jump pressed.

var _jump_press_pending := false


func _ready() -> void:
	BogInput.mount(self)
	GameplayInputScheme.jump_action.just_triggered.connect(_on_jump_pressed)


func _exit_tree() -> void:
	if GameplayInputScheme.jump_action != null and GameplayInputScheme.jump_action.just_triggered.is_connected(_on_jump_pressed):
		GameplayInputScheme.jump_action.just_triggered.disconnect(_on_jump_pressed)


## True once per press of jump, for whoever asks first after the press.
func consume_jump_press() -> bool:
	var pressed := _jump_press_pending
	_jump_press_pending = false
	return pressed


func _on_jump_pressed() -> void:
	_jump_press_pending = true
