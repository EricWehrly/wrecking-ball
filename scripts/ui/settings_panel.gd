extends Control
## Settings panel: graphics toggles and scene selection.

signal closed

@onready var close_button: Button = %CloseButton
@onready var environment_shadow_check: CheckBox = %EnvironmentShadowCheck
@onready var scene_option_button: OptionButton = %SceneOptionButton
@onready var controls_tab: ControlsTab = %Controls

var scenes := {
	"Raft Sandbox": "res://scenes/levels/raft_sandbox.tscn",
}


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	controls_tab.configure(WbInputContexts.controls_catalog())
	hide()
	close_button.pressed.connect(_on_close_pressed)
	environment_shadow_check.toggled.connect(_on_environment_shadow_toggled)
	for scene_name: String in scenes:
		scene_option_button.add_item(scene_name)
	scene_option_button.item_selected.connect(_on_scene_selected)


func _on_visibility_changed() -> void:
	if visible:
		InterfaceStack.open(_on_close_pressed)
	else:
		InterfaceStack.close(_on_close_pressed)


func _on_close_pressed() -> void:
	hide()
	closed.emit()


func _on_environment_shadow_toggled(enabled: bool) -> void:
	Events.environment_shadow_toggled.emit(enabled)


func _on_scene_selected(index: int) -> void:
	var scene_name := scene_option_button.get_item_text(index)
	get_tree().change_scene_to_file(scenes[scene_name])
