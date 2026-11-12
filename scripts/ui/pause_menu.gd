extends Control
## Pause menu with game controls and settings access.

signal resumed
signal settings_requested
signal quit_requested

@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var restart_button: Button = %RestartButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	hide()
	
	if resume_button:
		resume_button.pressed.connect(_on_resume_pressed)
	if settings_button:
		settings_button.pressed.connect(_on_settings_pressed)
	if restart_button:
		restart_button.pressed.connect(_on_restart_pressed)
	if quit_button:
		quit_button.pressed.connect(_on_quit_pressed)
	
	GameManager.game_paused.connect(_on_game_paused)
	GameManager.game_resumed.connect(_on_game_resumed)


func _on_visibility_changed() -> void:
	if visible:
		InterfaceStack.open(_on_resume_pressed)
	else:
		InterfaceStack.close(_on_resume_pressed)


func _on_game_paused() -> void:
	show()
	MouseCapture.release()
	if resume_button:
		resume_button.grab_focus()


func _on_game_resumed() -> void:
	hide()
	MouseCapture.capture()


func _on_resume_pressed() -> void:
	GameManager.is_paused = false
	resumed.emit()


func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_restart_pressed() -> void:
	GameManager.is_paused = false
	get_tree().reload_current_scene()


func _on_quit_pressed() -> void:
	quit_requested.emit()
	get_tree().quit()
