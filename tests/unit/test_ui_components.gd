extends GutTest
## Tests for UI components: debug menu, HUD, pause menu, settings.

var debug_menu_scene: PackedScene
var hud_scene: PackedScene
var pause_menu_scene: PackedScene
var settings_panel_scene: PackedScene


func before_all() -> void:
	debug_menu_scene = load("res://scenes/ui/debug_menu.tscn")
	hud_scene = load("res://scenes/ui/hud.tscn")
	pause_menu_scene = load("res://scenes/ui/pause_menu.tscn")
	settings_panel_scene = load("res://scenes/ui/settings_panel.tscn")


## Debug Menu Tests
func test_debug_menu_loads() -> void:
	assert_not_null(debug_menu_scene, "Debug menu scene should exist")
	
	var menu := debug_menu_scene.instantiate()
	assert_not_null(menu, "Debug menu should instantiate")
	menu.free()


func test_debug_menu_starts_hidden() -> void:
	var menu := debug_menu_scene.instantiate()
	add_child_autofree(menu)
	
	await get_tree().process_frame
	
	assert_false(menu.visible, "Debug menu should start hidden")


func test_debug_menu_has_menu_items() -> void:
	var menu := debug_menu_scene.instantiate()
	add_child_autofree(menu)
	
	await get_tree().process_frame
	
	var items: Array[Dictionary] = [{"label": "Gain", "parameter": "gain", "value": 1.0, "min": 0.0, "max": 2.0, "step": 0.5}]
	menu.set_items(items)
	await get_tree().process_frame
	assert_eq(menu.items_container.get_child_count(), 1, "one row per item")


## HUD Tests
func test_hud_loads() -> void:
	assert_not_null(hud_scene, "HUD scene should exist")
	
	var hud := hud_scene.instantiate()
	assert_not_null(hud, "HUD should instantiate")
	hud.free()


func test_hud_has_labels() -> void:
	var hud := hud_scene.instantiate()
	add_child_autofree(hud)
	
	await get_tree().process_frame
	
	assert_not_null(hud.find_child("*FPS*", true, false), "HUD should have an FPS readout")


## Pause Menu Tests
func test_pause_menu_loads() -> void:
	assert_not_null(pause_menu_scene, "Pause menu scene should exist")
	
	var menu := pause_menu_scene.instantiate()
	assert_not_null(menu, "Pause menu should instantiate")
	menu.free()


func test_pause_menu_starts_hidden() -> void:
	var menu := pause_menu_scene.instantiate()
	add_child_autofree(menu)
	
	await get_tree().process_frame
	
	assert_false(menu.visible, "Pause menu should start hidden")


func test_pause_menu_has_buttons() -> void:
	var menu := pause_menu_scene.instantiate()
	add_child_autofree(menu)
	
	await get_tree().process_frame
	
	var button_count := 0
	for child in menu.find_children("*", "Button", true, false):
		button_count += 1
	
	assert_gt(button_count, 0, "Pause menu should have at least one button")


## Settings Panel Tests
func test_settings_panel_loads() -> void:
	assert_not_null(settings_panel_scene, "Settings panel scene should exist")
	
	var panel := settings_panel_scene.instantiate()
	assert_not_null(panel, "Settings panel should instantiate")
	panel.free()


func test_settings_panel_starts_hidden() -> void:
	var panel := settings_panel_scene.instantiate()
	add_child_autofree(panel)
	
	await get_tree().process_frame
	
	assert_false(panel.visible, "Settings panel should start hidden")


func test_settings_panel_has_tabs() -> void:
	var panel := settings_panel_scene.instantiate()
	add_child_autofree(panel)
	
	await get_tree().process_frame
	
	var tab_container := panel.find_child("*TabContainer*", true, false)
	if tab_container == null:
		# Try searching for TabContainer type
		for child in panel.find_children("*", "TabContainer", true, false):
			tab_container = child
			break
	
	assert_not_null(tab_container, "Settings panel should have a TabContainer")
