class_name ControlsTab
extends VBoxContainer
## The Controls tab of the settings panel: one row per rebindable slot (`ControlsCatalog`), a
## button that captures the next press from that slot's device, a per-row restore and a reset-all.
## It only raises intents (`InputRebindRequested`, `InputRebindRestoreRequested`,
## `InputRebindResetAllRequested`); `InputBindings` applies and stores them, swapping a slot with
## any other slot of the same group that already held the input.

const PENDING_TEXT := "..."
const LISTENING_TEXT := "Press an input"
const HINT_IDLE := "Click a binding, then press the new key or button."
const HINT_LISTENING := "Esc or Start cancels. Taking an input another action holds swaps the two."
const BINDING_BUTTON_WIDTH := 200

@onready var rows_box: VBoxContainer = %RowsBox
@onready var reset_all_button: Button = %ResetAllButton
@onready var hint_label: Label = %HintLabel

var _detector: GUIDEInputDetector
var _listening_row: Dictionary = {}
var _listening_button: Button


func _enter_tree() -> void:
	EventBus.subscribe(InputBindingsChanged, _on_bindings_changed)


func _exit_tree() -> void:
	EventBus.unsubscribe(InputBindingsChanged, _on_bindings_changed)


## The detector eats every key from the click on but listens only after its pre-clear, so the
## countdown is 0 and the prompt waits for `detection_started`: a key pressed under an earlier
## prompt would be lost.
func _ready() -> void:
	_detector = GUIDEInputDetector.new()
	_detector.detection_countdown_seconds = 0.0
	var cancel_key := GUIDEInputKey.new()
	cancel_key.key = KEY_ESCAPE
	var cancel_button := GUIDEInputJoyButton.new()
	cancel_button.button = JOY_BUTTON_START
	_detector.abort_detection_on = [cancel_key, cancel_button] as Array[GUIDEInput]
	add_child(_detector)
	_detector.input_detected.connect(_on_input_detected)
	_detector.detection_started.connect(_on_detection_started)
	reset_all_button.pressed.connect(_on_reset_all_pressed)
	visibility_changed.connect(_on_visibility_changed)
	_refresh()


func is_listening() -> bool:
	return not _listening_row.is_empty()


func _on_visibility_changed() -> void:
	if visible:
		_refresh()
	elif is_listening():
		_detector.abort_detection()
		_listening_row = {}


func _refresh() -> void:
	for child in rows_box.get_children():
		rows_box.remove_child(child)
		child.queue_free()
	_listening_row = {}
	hint_label.text = HINT_IDLE
	var grid: GridContainer = null
	var shown_context := &""
	for row in ControlsCatalog.rows():
		if row.context != shown_context:
			shown_context = row.context
			rows_box.add_child(_header(ControlsCatalog.context_title(shown_context)))
			grid = GridContainer.new()
			grid.columns = 4
			rows_box.add_child(grid)
		_add_row(grid, row)


func _header(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"HeaderLabel"
	return label


func _add_row(grid: GridContainer, row: Dictionary) -> void:
	var name_label := Label.new()
	name_label.text = row.label
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(name_label)

	var device_label := Label.new()
	device_label.text = row.device
	device_label.theme_type_variation = &"DimLabel"
	grid.add_child(device_label)

	var binding_button := Button.new()
	binding_button.name = "Binding_%s_%s_%d" % [row.context, row.action, row.slot]
	binding_button.text = ControlsCatalog.input_text(row.input)
	binding_button.custom_minimum_size.x = BINDING_BUTTON_WIDTH
	binding_button.pressed.connect(_on_binding_pressed.bind(row, binding_button))
	grid.add_child(binding_button)

	var restore_button := Button.new()
	restore_button.name = "Restore_%s_%s_%d" % [row.context, row.action, row.slot]
	restore_button.text = "Default"
	restore_button.disabled = not row.rebound
	restore_button.pressed.connect(_on_restore_pressed.bind(row))
	grid.add_child(restore_button)


func _on_binding_pressed(row: Dictionary, binding_button: Button) -> void:
	if is_listening():
		return
	_listening_row = row
	_listening_button = binding_button
	binding_button.text = PENDING_TEXT
	_detector.detect_bool(row.device_types)


func _on_detection_started() -> void:
	if _listening_button != null and is_instance_valid(_listening_button):
		_listening_button.text = LISTENING_TEXT
		hint_label.text = HINT_LISTENING


func _on_bindings_changed(_event: InputBindingsChanged) -> void:
	if not is_listening():
		_refresh()


func _on_input_detected(input: GUIDEInput) -> void:
	var row := _listening_row
	_listening_row = {}
	if input != null and not row.is_empty():
		EventBus.emit(InputRebindRequested.new(row.context, row.action, row.slot, input))
	_refresh.call_deferred()


func _on_restore_pressed(row: Dictionary) -> void:
	EventBus.emit(InputRebindRestoreRequested.new(row.context, row.action, row.slot))
	_refresh.call_deferred()


func _on_reset_all_pressed() -> void:
	EventBus.emit(InputRebindResetAllRequested.new())
	_refresh.call_deferred()
