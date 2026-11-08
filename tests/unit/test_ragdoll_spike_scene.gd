extends GutTest
## The ragdoll dev scene loads, shows a readout, and its kill path hands standing capsules to the budget.

const SCENE := "res://scenes/ragdoll/ragdoll_spike.tscn"

var _scene: Node3D


func before_each() -> void:
	_scene = load(SCENE).instantiate()
	add_child_autofree(_scene)
	await get_tree().physics_frame


func after_each() -> void:
	EventBus.reset()
	Gravity.reset()


func test_the_scene_shows_a_readout() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var label: DevReadout = _scene.get_node("Hud/Readout")
	assert_string_contains(label.text, "ragdolls active")


func test_killing_alive_capsules_activates_ragdolls() -> void:
	_scene._spawn_alive(6)
	assert_eq(_scene._alive.size(), 6)
	_scene._kill_all()
	assert_eq(_scene._alive.size(), 0)
	assert_eq(_scene._budget.active_count(), 6)
	assert_eq(_scene._event_counts.activated, 6)


func test_changing_bone_count_rebuilds_with_that_many_limbs() -> void:
	_scene._bone_index = 1
	_scene._rebuild()
	_scene._spawn_alive(1)
	_scene._kill_all()
	assert_eq(_scene._budget.active_rigs()[0].body_count(), 6)


func test_tilting_changes_the_world_gravity_channel() -> void:
	_scene._toggle_tilt()
	assert_gt(absf(Gravity.channel_frame(&"world").down.z), 0.3)


func test_dropping_a_human_pairs_its_skeleton_with_a_ragdoll() -> void:
	_scene._drop_human()
	assert_eq(_scene._humans.size(), 1)
	assert_eq(_scene._humans[0].driver.linked_bone_count(), 20)
	_scene._clear_all()
	assert_eq(_scene._humans.size(), 0)
