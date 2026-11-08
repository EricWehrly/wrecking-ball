extends GutTest

const SCENE := preload("res://scenes/dev/dimension_debug.tscn")

var debug_scene: Node3D


func before_each() -> void:
	debug_scene = SCENE.instantiate()
	add_child_autofree(debug_scene)


func after_each() -> void:
	EventBus.reset()


func test_scene_boots_with_a_base_only_run() -> void:
	assert_eq(debug_scene.state.stack, [&"base"] as Array[StringName])
	assert_string_contains(debug_scene.build_readout(), "STACK (top first)")


func test_boss_key_unlocks_and_readout_lists_it() -> void:
	debug_scene.press_key(KEY_Q)
	assert_eq(debug_scene.state.active_id, &"america_high_school")
	assert_string_contains(debug_scene.build_readout(), "america_high_school")
	assert_string_contains(debug_scene.build_readout(), "UNLOCKED")


func test_switch_keys_move_along_the_stack() -> void:
	debug_scene.press_key(KEY_Q)
	debug_scene.press_key(KEY_1)
	assert_eq(debug_scene.state.active_id, &"base")
	debug_scene.press_key(KEY_3)
	assert_eq(debug_scene.state.active_id, &"america_high_school")


func test_fast_forward_erodes_and_shows_a_bar() -> void:
	debug_scene.press_key(KEY_Q)
	debug_scene.press_key(KEY_0)
	debug_scene.press_key(KEY_BACKSLASH)
	assert_gt(debug_scene.state.erosion_of(&"america_high_school"), 0.0)
	assert_string_contains(debug_scene.build_readout(), "AT RISK")


func test_new_run_resets_state() -> void:
	debug_scene.press_key(KEY_Q)
	debug_scene.press_key(KEY_N)
	assert_eq(debug_scene.state.stack.size(), 1)
