extends GutTest
## The debug keys: no two share a key, none shares one with a GUIDE binding or a reserved key, and
## every scene they open exists.

func before_all() -> void:
	BogInputContexts.register_builders()
	InputContexts.ensure_all()


func test_no_two_debug_keys_share_a_key() -> void:
	var seen := {}
	var all := DebugKeys.entries()
	for id: StringName in all:
		var keycode: Key = all[id].key
		assert_false(seen.has(keycode), "%s and %s both use %s" % [id, seen.get(keycode), DebugKeys.key_label(keycode)])
		seen[keycode] = id


func test_no_debug_key_sits_on_a_reserved_key() -> void:
	var reserved := DebugKeys.reserved()
	var all := DebugKeys.entries()
	for id: StringName in all:
		for owner_id: StringName in reserved:
			assert_ne(all[id].key, reserved[owner_id], "%s collides with %s" % [id, owner_id])


func test_no_debug_key_collides_with_a_guide_binding() -> void:
	var bound := _guide_keys()
	assert_gt(bound.size(), 5, "found the GUIDE key bindings")
	var all := DebugKeys.entries()
	for id: StringName in all:
		var keycode: Key = all[id].key
		assert_false(bound.has(keycode), "%s (%s) is also bound by GUIDE action %s" % [id, DebugKeys.key_label(keycode), bound.get(keycode)])


func test_every_scene_a_key_opens_loads() -> void:
	var all := DebugKeys.entries()
	for id: StringName in all:
		var scene: String = all[id].scene
		if scene != "":
			assert_true(ResourceLoader.exists(scene), "%s opens %s" % [id, scene])


func test_the_help_text_lists_every_key() -> void:
	var help := DebugKeys.help_text()
	var all := DebugKeys.entries()
	for id: StringName in all:
		assert_string_contains(help, DebugKeys.key_label(all[id].key))
		assert_string_contains(help, all[id].text)


func test_matches_ignores_releases_and_echoes() -> void:
	var press := InputEventKey.new()
	press.keycode = KEY_5
	press.pressed = true
	assert_true(DebugKeys.matches(press, KEY_5))
	press.echo = true
	assert_false(DebugKeys.matches(press, KEY_5))
	press.echo = false
	press.pressed = false
	assert_false(DebugKeys.matches(press, KEY_5))


## Keycode -> "context/action" for every key any registered GUIDE context binds.
func _guide_keys() -> Dictionary:
	var bound := {}
	for context_id in InputContexts.ids():
		var context := InputContexts.context_for(context_id)
		for mapping: GUIDEActionMapping in context.mappings:
			for input_mapping: GUIDEInputMapping in mapping.input_mappings:
				var key_input := input_mapping.input as GUIDEInputKey
				if key_input != null:
					bound[key_input.key] = "%s/%s" % [context_id, mapping.action.name]
	return bound
