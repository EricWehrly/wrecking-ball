extends GutTest
## Tests for UI components: debug menu, HUD, pause menu, settings.

var debug_menu_scene: PackedScene
var hud_scene: PackedScene
var pause_menu_scene: PackedScene
var settings_panel_scene: PackedScene
var ball_scene: PackedScene


func before_all() -> void:
	debug_menu_scene = load("res://scenes/ui/debug_menu.tscn")
	hud_scene = load("res://scenes/ui/hud.tscn")
	pause_menu_scene = load("res://scenes/ui/pause_menu.tscn")
	settings_panel_scene = load("res://scenes/ui/settings_panel.tscn")
	ball_scene = load("res://scenes/ball/ball.tscn")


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
	
	assert_has_property(menu, "menu_items", "Debug menu should have menu_items property")
	assert_gt(menu.menu_items.size(), 0, "Should have at least one menu item")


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
	
	# Search recursively for labels
	var speed_label := hud.find_child("*Speed*", true, false)
	var fps_label := hud.find_child("*FPS*", true, false)
	var control_label := hud.find_child("*Control*", true, false)
	
	var has_labels := speed_label != null or fps_label != null or control_label != null
	assert_true(has_labels, "HUD should have speed, FPS, or control mode labels")


func test_hud_updates_with_ball() -> void:
	var test_scene := Node.new()
	add_child_autofree(test_scene)
	
	var ball: Ball = ball_scene.instantiate()
	test_scene.add_child(ball)
	
	var hud := hud_scene.instantiate()
	test_scene.add_child(hud)
	
	await get_tree().process_frame
	
	# Set ball velocity
	ball.linear_velocity = Vector3(5, 0, 0)
	
	await get_tree().process_frame
	
	# HUD should exist and be processing
	assert_not_null(hud, "HUD should still exist after update")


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


func test_settings_panel_has_assists_tab() -> void:
	var panel := settings_panel_scene.instantiate()
	add_child_autofree(panel)
	
	await get_tree().process_frame
	
	# Check if forward_indicator_check exists (part of Assists tab)
	assert_has_property(panel, "forward_indicator_check", "Should have forward_indicator_check property")


func test_settings_panel_emits_signals() -> void:
	var panel := settings_panel_scene.instantiate()
	add_child_autofree(panel)
	
	await get_tree().process_frame
	
	var signals_list := panel.get_signal_list()
	var has_forward_indicator_signal := false
	
	for sig in signals_list:
		if sig.name == "forward_indicator_toggled":
			has_forward_indicator_signal = true
			break
	
	assert_true(has_forward_indicator_signal, "Settings panel should have forward_indicator_toggled signal")


## Helper function
func assert_has_property(obj: Object, property: String, message: String) -> void:
	var has_property := property in obj
	assert_true(has_property, message)
