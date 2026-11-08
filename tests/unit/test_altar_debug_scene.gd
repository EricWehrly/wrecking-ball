extends GutTest


func after_each() -> void:
	EventBus.reset()


func test_scene_builds_and_renders_the_first_snapshot() -> void:
	var scene: Control = load("res://scenes/dev/altar_debug.tscn").instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	var lists := scene.find_children("*", "ItemList", true, false)
	assert_eq(lists.size(), 3)
	assert_eq((lists[0] as ItemList).item_count, 6, "rifle has six slots")


func test_scene_stops_listening_when_freed() -> void:
	var scene: Control = load("res://scenes/dev/altar_debug.tscn").instantiate()
	add_child(scene)
	await get_tree().process_frame
	scene.free()
	assert_eq(EventBus.subscriber_count(AltarRerankRequested), 0)
	assert_eq(EventBus.subscriber_count(AltarViewChanged), 0)
