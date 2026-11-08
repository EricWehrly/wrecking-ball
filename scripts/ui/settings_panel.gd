extends Control
## Settings panel for adjusting physics parameters in real-time.

signal closed
signal forward_indicator_toggled(enabled: bool)

@onready var acceleration_slider: HSlider = %AccelerationSlider
@onready var max_speed_slider: HSlider = %MaxSpeedSlider
@onready var control_mode_option: OptionButton = %ControlModeOption
@onready var close_button: Button = %CloseButton
@onready var reset_button: Button = %ResetButton
@onready var apply_button: Button = %ApplyButton  # TODO: Enable/disable based on whether settings have changed
@onready var forward_indicator_check: CheckBox = %ForwardIndicatorCheck
@onready var ball_shadow_check: CheckBox = %BallShadowCheck
@onready var environment_shadow_check: CheckBox = %EnvironmentShadowCheck
@onready var scene_option_button: OptionButton = %SceneOptionButton

var _acceleration_label: Label
var _max_speed_label: Label

var scenes = {
	"Main": "res://main.tscn",
	"Obstacle Course 1": "res://scenes/levels/obstacle_course_1.tscn"
}


func _ready() -> void:
	visibility_changed.connect(_on_visibility_changed)
	hide()
	
	# Get label references
	_acceleration_label = get_node("Center/Panel/Content/TabContainer/Controls/AccelerationLabel")
	_max_speed_label = get_node("Center/Panel/Content/TabContainer/Controls/MaxSpeedLabel")
	
	_setup_controls()
	_load_current_values()
	
	if close_button:
		close_button.pressed.connect(_on_close_pressed)
	if reset_button:
		reset_button.pressed.connect(_on_reset_pressed)
	if apply_button:
		apply_button.pressed.connect(_on_apply_pressed)
	
	if acceleration_slider:
		acceleration_slider.value_changed.connect(_on_acceleration_changed)
	if max_speed_slider:
		max_speed_slider.value_changed.connect(_on_max_speed_changed)
	if forward_indicator_check:
		forward_indicator_check.toggled.connect(_on_forward_indicator_toggled)
	if ball_shadow_check:
		ball_shadow_check.toggled.connect(_on_ball_shadow_toggled)
	if environment_shadow_check:
		environment_shadow_check.toggled.connect(_on_environment_shadow_toggled)

	if scene_option_button:
		for scene_name in scenes:
			scene_option_button.add_item(scene_name)
		scene_option_button.item_selected.connect(_on_scene_selected)


func _on_visibility_changed() -> void:
	if visible:
		InterfaceStack.open(_on_close_pressed)
	else:
		InterfaceStack.close(_on_close_pressed)


func _setup_controls() -> void:
	if control_mode_option:
		control_mode_option.clear()
		control_mode_option.add_item("Force Mode", 0)
		control_mode_option.add_item("Velocity Mode", 1)
		control_mode_option.add_item("Hybrid Mode", 2)
		control_mode_option.add_item("Tank Mode", 3)


func _load_current_values() -> void:
	var scheme := InputManager.current_scheme
	if not scheme:
		return
	
	if acceleration_slider:
		acceleration_slider.value = scheme.acceleration
	if max_speed_slider:
		max_speed_slider.value = scheme.max_speed
	if control_mode_option:
		control_mode_option.selected = scheme.control_mode
	
	_update_labels()


func _update_labels() -> void:
	if acceleration_slider and _acceleration_label:
		_acceleration_label.text = "Acceleration: %.1f" % acceleration_slider.value
	if max_speed_slider and _max_speed_label:
		_max_speed_label.text = "Max Speed: %.1f" % max_speed_slider.value


func _on_acceleration_changed(value: float) -> void:
	if _acceleration_label:
		_acceleration_label.text = "Acceleration: %.1f" % value


func _on_max_speed_changed(value: float) -> void:
	if _max_speed_label:
		_max_speed_label.text = "Max Speed: %.1f" % value


func _on_apply_pressed() -> void:
	var scheme := InputManager.current_scheme
	if not scheme:
		return
	
	if acceleration_slider:
		scheme.acceleration = acceleration_slider.value
	if max_speed_slider:
		scheme.max_speed = max_speed_slider.value
	if control_mode_option:
		scheme.control_mode = control_mode_option.selected
	
	InputManager.notify_scheme_edited()
	print("Settings applied: acceleration=%.1f, max_speed=%.1f" % [scheme.acceleration, scheme.max_speed])
	
	# Close settings panel after applying
	_on_close_pressed()


func _on_reset_pressed() -> void:
	InputManager.current_scheme = ControlScheme.new()
	_load_current_values()


func _on_close_pressed() -> void:
	hide()
	closed.emit()
	_load_current_values()


func _on_forward_indicator_toggled(enabled: bool) -> void:
	Events.forward_indicator_toggled.emit(enabled)


func _on_ball_shadow_toggled(enabled: bool) -> void:
	Events.ball_shadow_toggled.emit(enabled)


func _on_environment_shadow_toggled(enabled: bool) -> void:
	Events.environment_shadow_toggled.emit(enabled)


func _on_scene_selected(index: int) -> void:
	var scene_name = scene_option_button.get_item_text(index)
	var scene_path = scenes[scene_name]
	get_tree().change_scene_to_file(scene_path)
