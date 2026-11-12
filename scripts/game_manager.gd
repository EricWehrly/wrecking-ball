extends Node
## Game state manager: pause.

signal game_paused
signal game_resumed

var is_paused: bool = false:
	set(value):
		is_paused = value
		get_tree().paused = value
		if value:
			game_paused.emit()
		else:
			game_resumed.emit()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.subscribe(PauseMenuRequested, _on_pause_menu_requested)


func _exit_tree() -> void:
	EventBus.unsubscribe(PauseMenuRequested, _on_pause_menu_requested)


func _on_pause_menu_requested(_event: PauseMenuRequested) -> void:
	if not is_paused:
		toggle_pause()


func toggle_pause() -> void:
	is_paused = not is_paused
