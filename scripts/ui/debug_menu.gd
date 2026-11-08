extends Control
## In-game debug menu for real-time control parameter tuning.

signal value_changed(parameter: String, value: float)

@export var menu_items: Array[Dictionary] = []

var _current_index: int = 0
var _menu_visible: bool = false

@onready var menu_panel: PanelContainer = $MenuPanel
@onready var items_container: VBoxContainer = $MenuPanel/VBoxContainer/ItemsContainer


func _ready() -> void:
	hide()
	_setup_default_items()
	_build_menu()
	
	# Toggle with Tab key
	set_process_input(true)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_focus_next"): # Tab key
		_toggle_menu()
		get_viewport().set_input_as_handled()
	
	if not _menu_visible:
		return
	
	if event.is_action_pressed("ui_up"):
		_navigate_up()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_navigate_down()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		_adjust_value(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_adjust_value(1)
		get_viewport().set_input_as_handled()


func _setup_default_items() -> void:
	var scheme := InputManager.current_scheme
	if not scheme:
		return
	
	menu_items = [
		{
			"label": "Acceleration",
			"parameter": "acceleration",
			"value": scheme.acceleration,
			"min": 5.0,
			"max": 100.0,
			"step": 1.0
		},
		{
			"label": "Max Speed",
			"parameter": "max_speed",
			"value": scheme.max_speed,
			"min": 5.0,
			"max": 50.0,
			"step": 1.0
		},
		{
			"label": "Friction",
			"parameter": "friction",
			"value": scheme.friction,
			"min": 0.0,
			"max": 1.0,
			"step": 0.05
		},
		{
			"label": "Brake Force",
			"parameter": "brake_force",
			"value": scheme.brake_force,
			"min": 10.0,
			"max": 100.0,
			"step": 5.0
		},
		{
			"label": "Air Control",
			"parameter": "air_control",
			"value": scheme.air_control,
			"min": 0.0,
			"max": 1.0,
			"step": 0.05
		},
		{
			"label": "Max Climb Angle",
			"parameter": "max_climb_angle",
			"value": scheme.max_climb_angle,
			"min": 20.0,
			"max": 75.0,
			"step": 5.0
		},
		{
			"label": "Control Mode",
			"parameter": "control_mode",
			"value": float(scheme.control_mode),
			"min": 0.0,
			"max": 3.0,
			"step": 1.0,
			"format": "mode"
		}
	]


func _build_menu() -> void:
	for child in items_container.get_children():
		child.queue_free()
	
	for i in menu_items.size():
		var item := menu_items[i]
		var row := HBoxContainer.new()
		row.name = "Row%d" % i
		
		var label := Label.new()
		label.text = item.label + ":"
		label.custom_minimum_size.x = 120
		row.add_child(label)
		
		var value_label := Label.new()
		value_label.name = "ValueLabel"
		value_label.custom_minimum_size.x = 80
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_update_value_label(value_label, item)
		row.add_child(value_label)
		
		items_container.add_child(row)
	
	_highlight_current()


func _update_value_label(label: Label, item: Dictionary) -> void:
	if item.get("format") == "mode":
		var mode_names := ["Force", "Velocity", "Hybrid", "Tank"]
		label.text = mode_names[int(item.value)]
	else:
		label.text = "%.2f" % item.value


func _toggle_menu() -> void:
	_menu_visible = not _menu_visible
	visible = _menu_visible


func _navigate_up() -> void:
	_current_index = (_current_index - 1 + menu_items.size()) % menu_items.size()
	_highlight_current()


func _navigate_down() -> void:
	_current_index = (_current_index + 1) % menu_items.size()
	_highlight_current()


func _adjust_value(direction: int) -> void:
	var item := menu_items[_current_index]
	var step: float = item.get("step", 1.0)
	var new_value: float = item.value + (direction * step)
	new_value = clampf(new_value, item.min, item.max)
	
	if new_value != item.value:
		item.value = new_value
		_apply_to_scheme(item.parameter, new_value)
		
		# Update display
		var row := items_container.get_child(_current_index)
		var value_label := row.get_node("ValueLabel")
		_update_value_label(value_label, item)
		
		value_changed.emit(item.parameter, new_value)


func _apply_to_scheme(parameter: String, value: float) -> void:
	var scheme := InputManager.current_scheme
	if not scheme:
		return
	
	match parameter:
		"acceleration":
			scheme.acceleration = value
		"max_speed":
			scheme.max_speed = value
		"friction":
			scheme.friction = value
		"brake_force":
			scheme.brake_force = value
		"air_control":
			scheme.air_control = value
		"max_climb_angle":
			scheme.max_climb_angle = value
		"control_mode":
			scheme.control_mode = int(value)
	
	InputManager.notify_scheme_edited()


func _highlight_current() -> void:
	for i in items_container.get_child_count():
		var row := items_container.get_child(i)
		var label := row.get_child(0) as Label
		
		label.theme_type_variation = &"AccentLabel" if i == _current_index else &""
