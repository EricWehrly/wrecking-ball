extends Node
## Game state manager handling pause, reset, and scene transitions.

signal game_paused
signal game_resumed
signal ball_reset(position: Vector3)

var is_paused: bool = false:
	set(value):
		is_paused = value
		get_tree().paused = value
		if value:
			game_paused.emit()
		else:
			game_resumed.emit()

var current_checkpoint: Vector3 = Vector3.ZERO
var spawn_position: Vector3 = Vector3.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.subscribe(PauseMenuRequested, _on_pause_menu_requested)
	EventBus.subscribe(BallResetRequested, _on_ball_reset_requested)


func _exit_tree() -> void:
	EventBus.unsubscribe(PauseMenuRequested, _on_pause_menu_requested)
	EventBus.unsubscribe(BallResetRequested, _on_ball_reset_requested)


func _on_pause_menu_requested(_event: PauseMenuRequested) -> void:
	if not is_paused:
		toggle_pause()


func _on_ball_reset_requested(_event: BallResetRequested) -> void:
	if not is_paused:
		reset_ball()


func toggle_pause() -> void:
	is_paused = not is_paused


func set_checkpoint(position: Vector3) -> void:
	current_checkpoint = position


func reset_ball() -> void:
	var reset_position := current_checkpoint if current_checkpoint != Vector3.ZERO else spawn_position
	ball_reset.emit(reset_position)


func set_spawn_position(position: Vector3) -> void:
	spawn_position = position
	if current_checkpoint == Vector3.ZERO:
		current_checkpoint = position
