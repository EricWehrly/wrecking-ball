extends GutTest
## The default scene: a generated track on a field, the ball with starter guns on the rig, toggleable waves,
## and the debug-key overlays that open over it.

const MAIN_SCENE := "res://main.tscn"

var _hub: Node3D


func before_each() -> void:
	Gravity.reset()
	InterfaceStack.reset()
	GameManager.is_paused = false
	GameplayInputScheme.enable()
	_hub = load(MAIN_SCENE).instantiate()
	add_child_autofree(_hub)
	await wait_physics_frames(3)


func after_each() -> void:
	_hub.overlays.close()
	InterfaceStack.reset()
	GameManager.is_paused = false
	Gravity.reset()


func test_the_ball_starts_on_the_track_with_the_starter_guns() -> void:
	assert_eq(_hub.gun_rig.attached_count(), _hub.STARTER_GUNS)
	assert_not_null(_hub.assembly)
	assert_eq(_hub.track_holder.get_child_count(), 1)
	assert_gt(_hub.track_holder.position.y, 0.0, "the track is lifted clear of the field")
	var spawn: Vector3 = _hub.assembly.spawn_transform(0).origin + _hub.track_holder.position
	assert_lt(_hub.ball.global_position.distance_to(spawn), 3.0, "the ball sits at the track start")
	assert_gt(_hub.ball.global_position.y, 1.0, "the ball is up on the track, not on the field")


func test_the_hub_is_one_camera_one_hud_and_a_status_readout() -> void:
	assert_eq(_hub.find_children("*", "Camera3D", true, false).size(), 1)
	assert_not_null(_hub.hud)
	assert_string_contains(_hub.status_readout.text, "guns %d" % _hub.STARTER_GUNS)
	assert_string_contains(_hub.status_text(), "waves off")


func test_waves_toggle_on_and_off_with_the_waves_key() -> void:
	assert_false(_hub.waves_enabled())
	assert_true(_hub.press_debug_key(DebugKeys.WAVES_KEY))
	assert_true(_hub.waves_enabled())
	assert_ne(_hub.spawner.phase, WaveSpawner.Phase.IDLE)
	assert_true(_hub.press_debug_key(DebugKeys.WAVES_KEY))
	assert_false(_hub.waves_enabled())
	assert_eq(_hub.spawner.alive_count(), 0)


func test_the_gun_keys_add_and_remove_ten() -> void:
	var before: int = _hub.gun_rig.attached_count()
	_hub.press_debug_key(DebugKeys.ADD_GUNS_KEY)
	assert_eq(_hub.gun_rig.attached_count(), before + DebugKeys.GUN_STEP)
	_hub.press_debug_key(DebugKeys.REMOVE_GUNS_KEY)
	assert_eq(_hub.gun_rig.attached_count(), before)


func test_hold_fire_key_toggles_the_combat_controller() -> void:
	assert_true(_hub.combat.enabled)
	_hub.press_debug_key(DebugKeys.HOLD_FIRE_KEY)
	assert_false(_hub.combat.enabled)


func test_the_new_track_key_rebuilds_and_respawns_the_ball() -> void:
	var seed_before: int = _hub.track_seed
	_hub.ball.global_position = Vector3(300, 50, 300)
	_hub.press_debug_key(DebugKeys.NEW_TRACK_KEY)
	await get_tree().process_frame
	assert_eq(_hub.track_holder.get_child_count(), 1)
	assert_lt(_hub.ball.global_position.distance_to(_hub.assembly.spawn_transform(0).origin + _hub.track_holder.position), 3.0)
	assert_ne(_hub.track_seed, seed_before, "a new seed (1 in 99999 chance of a repeat)")


func test_the_dimension_debug_key_opens_and_closes_the_overlay() -> void:
	assert_true(_hub.press_debug_key(DebugKeys.DIMENSION_DEBUG_KEY))
	assert_true(_hub.overlays.is_open())
	assert_eq(_hub.overlays.open_id(), &"dimension_debug")
	assert_eq(_hub.overlays.instance().get_parent(), _hub)
	assert_true(_hub.press_debug_key(DebugKeys.DIMENSION_DEBUG_KEY))
	assert_false(_hub.overlays.is_open())


func test_the_altar_key_opens_a_control_overlay_and_escape_closes_it() -> void:
	_hub.press_debug_key(DebugKeys.ALTAR_DEBUG_KEY)
	assert_eq(_hub.overlays.open_id(), &"altar_debug")
	assert_eq(_hub.overlays.instance().get_parent(), _hub.get_node("OverlayLayer"))
	assert_true(InterfaceStack.is_any_open(), "Esc reaches the overlay through the interface stack")
	assert_true(InterfaceStack.close_top())
	assert_false(_hub.overlays.is_open())
	assert_false(InterfaceStack.is_any_open())


func test_rolling_input_is_off_while_an_overlay_is_open_and_back_after() -> void:
	assert_true(GameplayInputScheme.is_enabled())
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	assert_false(GameplayInputScheme.is_enabled())
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	assert_true(GameplayInputScheme.is_enabled())


func test_another_overlay_key_replaces_the_open_overlay() -> void:
	_hub.press_debug_key(DebugKeys.DIMENSION_DEBUG_KEY)
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	assert_eq(_hub.overlays.open_id(), &"help")
	assert_true(GameplayInputScheme.is_enabled() == false)


func test_actions_and_scene_keys_are_ignored_while_an_overlay_is_open() -> void:
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	assert_false(_hub.press_debug_key(DebugKeys.WAVES_KEY))
	assert_false(_hub.waves_enabled())
	assert_false(_hub.press_debug_key(DebugKeys.FIRST_FIGHT_KEY), "a world key does not leave the hub under an overlay")


func test_keys_are_ignored_while_paused() -> void:
	GameManager.is_paused = true
	assert_false(_hub.press_debug_key(DebugKeys.HELP_KEY))
	assert_false(_hub.overlays.is_open())


func test_the_help_overlay_shows_the_registry_table() -> void:
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	await get_tree().process_frame
	var text: Label = _hub.overlays.instance().get_node("%Text")
	assert_eq(text.text, DebugKeys.help_text())


func test_an_unbound_key_is_not_a_hub_key() -> void:
	assert_false(_hub.press_debug_key(KEY_P))


func test_every_world_scene_has_a_way_back() -> void:
	var all := DebugKeys.entries()
	for id: StringName in all:
		if all[id].kind != DebugKeys.Kind.WORLD:
			continue
		var scene := (load(all[id].scene) as PackedScene).instantiate()
		assert_eq(scene.find_children("*", "HubReturn", true, false).size(), 1, "%s has a HubReturn" % id)
		scene.free()


func test_the_return_key_is_recognised_by_the_return_node() -> void:
	var release := InputEventKey.new()
	release.keycode = DebugKeys.RETURN_TO_HUB_KEY
	release.pressed = false
	assert_false(DebugKeys.matches(release, DebugKeys.RETURN_TO_HUB_KEY))


func test_gameplay_start_captures_the_mouse() -> void:
	await wait_process_frames(2)
	assert_true(_hub.mouse.wants_capture())
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_CAPTURED)


func test_an_open_overlay_releases_the_mouse_and_closing_recaptures() -> void:
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	await wait_process_frames(2)
	assert_false(_hub.mouse.wants_capture())
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_VISIBLE)
	_hub.press_debug_key(DebugKeys.HELP_KEY)
	await wait_process_frames(2)
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_CAPTURED)


func test_pause_and_the_tuning_menu_release_the_mouse() -> void:
	GameManager.is_paused = true
	await wait_process_frames(2)
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_VISIBLE)
	GameManager.is_paused = false
	await wait_process_frames(2)
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_CAPTURED)
	_hub.debug_menu.show()
	await wait_process_frames(2)
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_VISIBLE)


func test_window_focus_in_reapplies_the_decision() -> void:
	_hub.mouse.requested_mode = Input.MOUSE_MODE_VISIBLE
	_hub.mouse.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_eq(_hub.mouse.requested_mode, Input.MOUSE_MODE_CAPTURED)
