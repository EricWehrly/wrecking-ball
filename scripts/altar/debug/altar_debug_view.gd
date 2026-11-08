extends Control
## Plain-Control altar test bench. Talks to the model only through EventBus:
## it raises Altar*Requested intents and renders each AltarViewChanged. The
## presenter is built here as the composition root and never called again
## except to dispose it.
##
## Keys (raw, outside GUIDE): Alt+Up / Alt+Down re-rank the selected entry by 1,
## Shift+Alt by 10, Ctrl+Alt by 100. Delete removes it. Enter adds the selected
## pool entry. The "#" box feeds "Set #" and "Add at #".

const STEP_SMALL := 1
const STEP_MEDIUM := 10
const STEP_LARGE := 100

var _presenter: AltarPresenter
var _view: AltarViewModel
var _selected_slot: int = 0
var _selected_entry: StringName = &""

var _body_row: HBoxContainer
var _dimension_row: HBoxContainer
var _slot_list: ItemList
var _chain_title: Label
var _chain_list: ItemList
var _pool_list: ItemList
var _position_edit: LineEdit
var _rule_box: VBoxContainer
var _resolved_text: TextEdit
var _stats_label: Label
var _status_label: Label
var _save_edit: LineEdit


func _ready() -> void:
	EventBus.subscribe(AltarViewChanged, _on_view_changed)
	_presenter = AltarPresenter.new(GunCatalog.load_placeholder())
	_build_layout()
	EventBus.emit(AltarRefreshRequested.new())


func _exit_tree() -> void:
	EventBus.unsubscribe(AltarViewChanged, _on_view_changed)
	if _presenter != null:
		_presenter.dispose()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _position_edit.has_focus():
		return
	if key.alt_pressed and (key.keycode == KEY_UP or key.keycode == KEY_DOWN):
		var direction := 1 if key.keycode == KEY_UP else -1
		_request_promote(direction * _step_for_modifiers(key))
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_DELETE and _chain_list.has_focus():
		_on_remove_pressed()
		get_viewport().set_input_as_handled()
	elif (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and _pool_list.has_focus():
		_on_add_pressed()
		get_viewport().set_input_as_handled()


func _step_for_modifiers(key: InputEventKey) -> int:
	if key.ctrl_pressed:
		return STEP_LARGE
	if key.shift_pressed:
		return STEP_MEDIUM
	return STEP_SMALL


func _on_view_changed(event: AltarViewChanged) -> void:
	_view = event.view
	_selected_slot = clampi(_selected_slot, 0, maxi(_view.slots.size() - 1, 0))
	_render_header()
	_render_slots()
	_render_slot_detail()
	_render_rules_and_result()


func _render_header() -> void:
	_clear(_body_row)
	for body in _view.bodies:
		var button := Button.new()
		button.text = body.name
		button.toggle_mode = true
		button.button_pressed = body.selected
		button.pressed.connect(_on_body_pressed.bind(body.id))
		_body_row.add_child(button)
	_clear(_dimension_row)
	for dimension in _view.dimensions:
		var check := CheckBox.new()
		check.text = String(dimension.id)
		check.button_pressed = dimension.active
		check.pressed.connect(_on_dimension_pressed.bind(dimension.id))
		_dimension_row.add_child(check)
	_status_label.text = "%s   (stock: %d components)" % [_view.status, _view.stock_count]
	_save_edit.text = _view.save_text


func _render_slots() -> void:
	_slot_list.clear()
	for slot in _view.slots:
		var resolved: StringName = slot.resolved
		_slot_list.add_item("%s [%s]  ->  %s" % [slot.key, slot.type, resolved if resolved != &"" else "empty"])
	if _view.slots.size() > 0:
		_slot_list.select(_selected_slot)


func _render_slot_detail() -> void:
	_chain_list.clear()
	_pool_list.clear()
	if _view.slots.is_empty():
		return
	var slot: Dictionary = _view.slots[_selected_slot]
	_chain_title.text = "Priority chain: %s (%s)" % [slot.key, slot.type]
	for entry in slot.chain:
		var index := _chain_list.add_item("#%d  %s  [%s]" % [entry.rank, entry.name, entry.state])
		_chain_list.set_item_metadata(index, entry.id)
		if entry.id == _selected_entry:
			_chain_list.select(index)
	for candidate in slot.pool:
		var index := _pool_list.add_item(candidate.name)
		_pool_list.set_item_metadata(index, candidate.id)


func _render_rules_and_result() -> void:
	_clear(_rule_box)
	for rule in _view.rules:
		var check := CheckBox.new()
		check.text = rule.text
		check.button_pressed = rule.enabled
		check.pressed.connect(_on_rule_pressed.bind(rule.key))
		_rule_box.add_child(check)
	_resolved_text.text = _view.resolved_text
	_stats_label.text = "Stats: %s" % _view.stats_text


func _on_body_pressed(body_id: StringName) -> void:
	_selected_slot = 0
	_selected_entry = &""
	EventBus.emit(AltarBodySelectRequested.new(body_id))


func _on_dimension_pressed(dimension_id: StringName) -> void:
	EventBus.emit(AltarDimensionToggleRequested.new(dimension_id))


func _on_rule_pressed(rule_key: StringName) -> void:
	EventBus.emit(AltarRuleToggleRequested.new(rule_key))


func _on_slot_selected(index: int) -> void:
	_selected_slot = index
	_selected_entry = &""
	_render_slot_detail()


func _on_chain_selected(index: int) -> void:
	_selected_entry = _chain_list.get_item_metadata(index)


func _on_promote_pressed(amount: int) -> void:
	_request_promote(amount)


func _on_set_position_pressed() -> void:
	if _selected_entry != &"" and _position_edit.text.is_valid_int():
		EventBus.emit(AltarRerankRequested.new(_selected_slot, _selected_entry, AltarRerankRequested.Op.SET_POSITION, _position_edit.text.to_int()))


func _on_remove_pressed() -> void:
	if _selected_entry != &"":
		EventBus.emit(AltarRerankRequested.new(_selected_slot, _selected_entry, AltarRerankRequested.Op.REMOVE))
		_selected_entry = &""


func _on_add_pressed() -> void:
	_add_selected_pool_entry(0)


func _on_add_at_pressed() -> void:
	if _position_edit.text.is_valid_int():
		_add_selected_pool_entry(_position_edit.text.to_int())


func _on_pool_activated(index: int) -> void:
	_pool_list.select(index)
	_add_selected_pool_entry(0)


func _on_add_empty_pressed() -> void:
	_selected_entry = ComponentPreferences.EMPTY
	EventBus.emit(AltarRerankRequested.new(_selected_slot, ComponentPreferences.EMPTY, AltarRerankRequested.Op.INSERT, 0))


func _on_unlock_pressed(unlock: bool) -> void:
	EventBus.emit(AltarUnlockAllRequested.new(unlock))


func _on_save_pressed() -> void:
	EventBus.emit(AltarSaveRequested.new())


func _on_load_pressed() -> void:
	EventBus.emit(AltarLoadRequested.new())


func _request_promote(amount: int) -> void:
	if _selected_entry != &"":
		EventBus.emit(AltarRerankRequested.new(_selected_slot, _selected_entry, AltarRerankRequested.Op.PROMOTE, amount))


func _add_selected_pool_entry(position: int) -> void:
	var picked := _pool_list.get_selected_items()
	if picked.is_empty():
		return
	var component_id: StringName = _pool_list.get_item_metadata(picked[0])
	_selected_entry = component_id
	EventBus.emit(AltarRerankRequested.new(_selected_slot, component_id, AltarRerankRequested.Op.INSERT, position))


func _build_layout() -> void:
	var column := VBoxContainer.new()
	$Center/Panel.add_child(column)
	column.add_child(_build_toolbar())
	_dimension_row = HBoxContainer.new()
	column.add_child(_dimension_row)
	var panes := HBoxContainer.new()
	panes.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(panes)
	panes.add_child(_build_slot_pane())
	panes.add_child(_build_chain_pane())
	panes.add_child(_build_result_pane())
	_status_label = Label.new()
	column.add_child(_status_label)
	_save_edit = LineEdit.new()
	_save_edit.editable = false
	_save_edit.placeholder_text = "save password appears here after Save"
	column.add_child(_save_edit)


func _build_toolbar() -> Control:
	var row := HBoxContainer.new()
	row.add_child(_make_label("Gun body:"))
	_body_row = HBoxContainer.new()
	row.add_child(_body_row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	row.add_child(_make_button("Save", _on_save_pressed))
	row.add_child(_make_button("Load", _on_load_pressed))
	row.add_child(_make_button("Unlock all", _on_unlock_pressed.bind(true)))
	row.add_child(_make_button("Lock to starter", _on_unlock_pressed.bind(false)))
	return row


func _build_slot_pane() -> Control:
	var pane := VBoxContainer.new()
	pane.custom_minimum_size = Vector2(280, 0)
	pane.add_child(_make_label("Slots (resolved pick)"))
	_slot_list = ItemList.new()
	_slot_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slot_list.item_selected.connect(_on_slot_selected)
	pane.add_child(_slot_list)
	return pane


func _build_chain_pane() -> Control:
	var pane := VBoxContainer.new()
	pane.custom_minimum_size = Vector2(420, 0)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chain_title = _make_label("Priority chain")
	pane.add_child(_chain_title)
	_chain_list = ItemList.new()
	_chain_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chain_list.item_selected.connect(_on_chain_selected)
	pane.add_child(_chain_list)
	pane.add_child(_build_rank_buttons(1, "Raise"))
	pane.add_child(_build_rank_buttons(-1, "Lower"))
	pane.add_child(_build_position_row())
	pane.add_child(_make_label("Unlocked parts not in the chain (double-click or Enter adds):"))
	_pool_list = ItemList.new()
	_pool_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pool_list.item_activated.connect(_on_pool_activated)
	pane.add_child(_pool_list)
	return pane


func _build_rank_buttons(direction: int, verb: String) -> Control:
	var row := HBoxContainer.new()
	row.add_child(_make_label("%s (Alt+%s):" % [verb, "Up" if direction > 0 else "Down"]))
	for step in [STEP_SMALL, STEP_MEDIUM, STEP_LARGE]:
		row.add_child(_make_button("%s%d" % ["+" if direction > 0 else "-", step], _on_promote_pressed.bind(direction * step)))
	return row


func _build_position_row() -> Control:
	var row := HBoxContainer.new()
	row.add_child(_make_label("#"))
	_position_edit = LineEdit.new()
	_position_edit.custom_minimum_size = Vector2(60, 0)
	_position_edit.text = "1"
	row.add_child(_position_edit)
	row.add_child(_make_button("Set #", _on_set_position_pressed))
	row.add_child(_make_button("Add at #", _on_add_at_pressed))
	row.add_child(_make_button("Add to end", _on_add_pressed))
	row.add_child(_make_button("Add 'leave empty'", _on_add_empty_pressed))
	row.add_child(_make_button("Remove", _on_remove_pressed))
	return row


func _build_result_pane() -> Control:
	var pane := VBoxContainer.new()
	pane.custom_minimum_size = Vector2(420, 0)
	pane.add_child(_make_label("Conditional rules"))
	_rule_box = VBoxContainer.new()
	pane.add_child(_rule_box)
	pane.add_child(_make_label("Resolved configuration, with reasons"))
	_resolved_text = TextEdit.new()
	_resolved_text.editable = false
	_resolved_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pane.add_child(_resolved_text)
	_stats_label = _make_label("")
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pane.add_child(_stats_label)
	return pane


func _make_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _make_button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(handler)
	return button


func _clear(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
