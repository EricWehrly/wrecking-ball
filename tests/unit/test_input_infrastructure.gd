extends GutTest
## The game-agnostic input pieces (`scripts/input/`): action factory, codec, context registry.

const SCRIPTS_ROOT := "res://scripts"
const FACTORY_PATH := "res://scripts/input/input_action_factory.gd"


func test_factory_actions_never_block_lower_priority_actions() -> void:
	var action := InputActionFactory.make("probe", GUIDEAction.GUIDEActionValueType.BOOL, false)
	assert_false(action.block_lower_priority_actions)
	assert_eq(action.name, &"probe")


func test_dev_actions_are_not_player_remappable() -> void:
	var dev := InputActionFactory.make("dev_probe", GUIDEAction.GUIDEActionValueType.BOOL, true)
	var player := InputActionFactory.make("probe", GUIDEAction.GUIDEActionValueType.BOOL, false)
	assert_true(InputActionFactory.is_dev_action(dev))
	assert_false(dev.is_remappable)
	assert_false(InputActionFactory.is_dev_action(player))
	assert_true(player.is_remappable)


func test_every_gameplay_action_goes_through_the_factory() -> void:
	for mapping in GameplayInputScheme.setup().mappings:
		assert_false(mapping.action.block_lower_priority_actions, "%s" % mapping.action.name)
		assert_true(mapping.action.has_meta(InputActionFactory.DEV_ONLY_META), "%s has the factory's metadata" % mapping.action.name)


func test_no_script_constructs_a_guide_action_directly() -> void:
	var offenders: Array[String] = []
	for path in _gd_files(SCRIPTS_ROOT):
		if path == FACTORY_PATH:
			continue
		if FileAccess.get_file_as_string(path).contains("GUIDEAction.new()"):
			offenders.append(path)
	assert_eq(offenders, [], "build actions with InputActionFactory.make")


func test_no_script_declares_a_signal_in_new_input_and_camera_code() -> void:
	var offenders: Array[String] = []
	for folder in ["res://scripts/input", "res://scripts/camera", "res://scripts/events"]:
		for path in _gd_files(folder):
			for line in FileAccess.get_file_as_string(path).split("\n"):
				if line.begins_with("signal "):
					offenders.append(path)
	assert_eq(offenders, [], "raise an EventBus event instead")


func test_no_script_reaches_into_the_toolkit_submodule_path() -> void:
	var offenders: Array[String] = []
	for path in _gd_files(SCRIPTS_ROOT):
		if FileAccess.get_file_as_string(path).contains("res://lib/"):
			offenders.append(path)
	assert_eq(offenders, [], "use res://addons/edub_toolkit/...")


func test_codec_round_trips_every_kind_a_rebind_can_produce() -> void:
	var key := GUIDEInputKey.new()
	key.key = KEY_E
	key.shift = true
	var button := GUIDEInputJoyButton.new()
	button.button = JOY_BUTTON_X
	var axis := GUIDEInputJoyAxis1D.new()
	axis.axis = JOY_AXIS_TRIGGER_RIGHT
	var direction := GUIDEInputJoyDirection.new()
	direction.axis = JOY_AXIS_RIGHT_X
	direction.direction = GUIDEInputJoyDirection.Direction.NEGATIVE
	for input: GUIDEInput in [key, button, axis, direction]:
		var through_json: Variant = JSON.parse_string(JSON.stringify(InputBindingCodec.encode(input)))
		var decoded := InputBindingCodec.decode(through_json)
		assert_not_null(decoded, str(input))
		assert_true(decoded.is_same_as(input), "%s survives a JSON round trip" % input)


func test_codec_refuses_malformed_input() -> void:
	assert_ne(InputBindingCodec.validate({"type": "key", "key": 0}), "")
	assert_ne(InputBindingCodec.validate({"type": "teleport"}), "")
	assert_ne(InputBindingCodec.validate("E"), "")
	assert_null(InputBindingCodec.decode({"type": "joy_button", "button": 9999}))


func test_slot_remappability() -> void:
	assert_true(InputContexts.is_slot_remappable(BogInputContexts.GAMEPLAY, &"jump", 0))
	assert_false(InputContexts.is_slot_remappable(BogInputContexts.GAMEPLAY, &"jump", 7), "no such slot")
	assert_false(InputContexts.is_slot_remappable(BogInputContexts.GAMEPLAY, &"look_mouse", 0), "mouse look is not rebindable")
	assert_false(InputContexts.is_slot_remappable(&"nowhere", &"jump", 0))
	assert_true(InputContexts.default_input(BogInputContexts.GAMEPLAY, &"jump", 0) is GUIDEInputKey)


func test_game_keys_do_not_collide_within_a_context() -> void:
	for id in InputContexts.ids():
		var seen := {}
		for mapping in InputContexts.context_for(id).mappings:
			for input_mapping in mapping.input_mappings:
				var input := input_mapping.input
				if not input is GUIDEInputKey:
					continue
				var key := input as GUIDEInputKey
				var signature := "%d/%s%s%s" % [key.key, key.shift, key.control, key.alt]
				if id == BogInputContexts.MENU and mapping.action.name in [&"menu_toggle", &"menu_close"]:
					continue
				assert_false(seen.has(signature), "%s: %s is bound twice (%s and %s)" % [id, key, seen.get(signature), mapping.action.name])
				seen[signature] = mapping.action.name


func _gd_files(folder: String) -> Array[String]:
	var found: Array[String] = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return found
	for entry in dir.get_files():
		if entry.ends_with(".gd"):
			found.append(folder.path_join(entry))
	for sub in dir.get_directories():
		found.append_array(_gd_files(folder.path_join(sub)))
	return found
