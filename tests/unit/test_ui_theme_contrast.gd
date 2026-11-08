extends GutTest
## Guard (a): no theme text colour may land on a background it cannot be read against. Panels are
## judged over the worst backdrop (white), and every text colour is also judged against the world
## backdrops text can fall on without a panel: the project clear colour and every scene's sky.

const THEMES_DIR := "res://resources/themes"
const TEXT_ROLES: Array[StringName] = [&"text", &"text_dim", &"accent", &"warning", &"danger"]
const SURFACE_ROLES: Array[StringName] = [
	&"surface", &"surface_raised", &"surface_dev", &"control", &"control_hover", &"control_pressed",
	&"field", &"selection", &"control_disabled",
]
const SCENE_ROOTS: Array[String] = ["res://scenes", "res://main.tscn"]

## [type, stylebox item, font colour item, minimum ratio]
const STATE_PAIRS: Array = [
	[&"Button", &"normal", &"font_color", 4.5],
	[&"Button", &"hover", &"font_hover_color", 4.5],
	[&"Button", &"pressed", &"font_pressed_color", 4.5],
	[&"Button", &"hover_pressed", &"font_hover_pressed_color", 4.5],
	[&"Button", &"disabled", &"font_disabled_color", 3.0],
	[&"OptionButton", &"normal", &"font_color", 4.5],
	[&"OptionButton", &"hover", &"font_hover_color", 4.5],
	[&"OptionButton", &"pressed", &"font_pressed_color", 4.5],
	[&"LineEdit", &"normal", &"font_color", 4.5],
	[&"LineEdit", &"focus", &"font_color", 4.5],
	[&"LineEdit", &"normal", &"font_placeholder_color", 4.5],
	[&"TextEdit", &"normal", &"font_color", 4.5],
	[&"TextEdit", &"read_only", &"font_readonly_color", 4.5],
	[&"ItemList", &"panel", &"font_color", 4.5],
	[&"ItemList", &"selected", &"font_selected_color", 4.5],
	[&"ItemList", &"hovered", &"font_hovered_color", 4.5],
	[&"Tree", &"panel", &"font_color", 4.5],
	[&"Tree", &"selected", &"font_selected_color", 4.5],
	[&"TabContainer", &"tab_selected", &"font_selected_color", 4.5],
	[&"TabContainer", &"tab_unselected", &"font_unselected_color", 4.5],
	[&"TabContainer", &"tab_hovered", &"font_hovered_color", 4.5],
	[&"PopupMenu", &"panel", &"font_color", 4.5],
	[&"PopupMenu", &"hover", &"font_hover_color", 4.5],
	[&"ProgressBar", &"background", &"font_color", 4.5],
]


func test_the_project_uses_a_generated_theme() -> void:
	var path: String = ProjectSettings.get_setting("gui/theme/custom", "")
	assert_true(path.begins_with(THEMES_DIR), "gui/theme/custom must point into resources/themes (got '%s')" % path)
	assert_not_null(ThemeDB.get_project_theme(), "the project theme loads")


func test_the_old_light_sky_blue_fails_the_guard() -> void:
	var old_clear_colour := Color(0.529, 0.808, 0.922)
	assert_lt(UiContrast.ratio(Color.WHITE, old_clear_colour), UiContrast.MIN_TEXT_RATIO)


func test_every_text_colour_reads_on_every_panel_surface() -> void:
	for theme in _themes():
		for text_role in TEXT_ROLES:
			for surface_role in SURFACE_ROLES:
				_assert_ratio(theme, text_role, surface_role)


func test_every_text_colour_reads_on_the_project_clear_colour() -> void:
	var clear: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color.WHITE)
	for theme in _themes():
		_assert_text_over(theme, clear, "project clear colour")
		_assert_text_over(theme, theme.get_color(&"sky", &"Palette"), "palette sky")


func test_every_text_colour_reads_on_every_scene_sky() -> void:
	var skies := _scene_sky_colours()
	assert_gt(skies.size(), 0, "found the scenes' sky colours")
	for theme in _themes():
		for source: String in skies:
			_assert_text_over(theme, skies[source], source)


func test_every_control_state_reads() -> void:
	for theme in _themes():
		for pair: Array in STATE_PAIRS:
			var box := theme.get_stylebox(pair[1], pair[0]) as StyleBoxFlat
			if box == null:
				fail_test("%s/%s is not a StyleBoxFlat" % [pair[0], pair[1]])
				continue
			assert_true(theme.has_color(pair[2], pair[0]), "%s declares %s" % [pair[0], pair[2]])
			var ratio := UiContrast.ratio(theme.get_color(pair[2], pair[0]), box.bg_color)
			assert_gte(ratio, float(pair[3]), "%s %s on its %s box is %.2f" % [pair[0], pair[2], pair[1], ratio])


func test_every_label_variation_reads_on_panels_and_sky() -> void:
	var clear: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color", Color.WHITE)
	for theme in _themes():
		var panels: Array[StyleBoxFlat] = []
		for type_name in [&"Panel", &"PanelContainer", &"HudPanel", &"DevPanel", &"OverlayPanel"]:
			panels.append(theme.get_stylebox(&"panel", type_name) as StyleBoxFlat)
		var checked := 0
		for variation in theme.get_type_list():
			if theme.get_type_variation_base(variation) != &"Label":
				continue
			checked += 1
			var colour := theme.get_color(&"font_color", variation)
			for panel in panels:
				var ratio := UiContrast.ratio(colour, panel.bg_color)
				assert_gte(ratio, UiContrast.MIN_TEXT_RATIO, "%s on a %s panel is %.2f" % [variation, panel.bg_color, ratio])
			assert_gte(UiContrast.ratio(colour, clear), UiContrast.MIN_TEXT_RATIO, "%s on the clear colour" % variation)
		assert_gt(checked, 0, "the theme declares Label variations")


func _themes() -> Array[Theme]:
	var themes: Array[Theme] = []
	for file in DirAccess.get_files_at(THEMES_DIR):
		if file.ends_with(".tres"):
			themes.append(load("%s/%s" % [THEMES_DIR, file]))
	assert_gt(themes.size(), 0, "at least one generated theme")
	return themes


func _assert_ratio(theme: Theme, text_role: StringName, surface_role: StringName) -> void:
	var text := theme.get_color(text_role, &"Palette")
	var surface := theme.get_color(surface_role, &"Palette")
	var ratio := UiContrast.ratio(text, surface)
	assert_gte(ratio, UiContrast.MIN_TEXT_RATIO, "%s on %s is %.2f" % [text_role, surface_role, ratio])


func _assert_text_over(theme: Theme, backdrop: Color, source: String) -> void:
	for text_role in TEXT_ROLES:
		var ratio := UiContrast.ratio(theme.get_color(text_role, &"Palette"), backdrop)
		assert_gte(ratio, UiContrast.MIN_TEXT_RATIO, "%s over %s (%s) is %.2f" % [text_role, source, backdrop, ratio])


func _scene_sky_colours() -> Dictionary:
	var found := {}
	for path in _scene_paths():
		var packed := load(path) as PackedScene
		if packed == null:
			continue
		var root := packed.instantiate()
		for node in _all_nodes(root):
			var world_environment := node as WorldEnvironment
			if world_environment != null and world_environment.environment != null:
				_collect_environment(found, path, world_environment.environment)
		root.free()
	return found


func _collect_environment(found: Dictionary, path: String, environment: Environment) -> void:
	match environment.background_mode:
		Environment.BG_COLOR:
			found["%s background_color" % path] = environment.background_color
		Environment.BG_SKY:
			var material: ProceduralSkyMaterial = null
			if environment.sky != null:
				material = environment.sky.sky_material as ProceduralSkyMaterial
			if material != null:
				found["%s sky_top" % path] = material.sky_top_color
				found["%s sky_horizon" % path] = material.sky_horizon_color
				found["%s ground_bottom" % path] = material.ground_bottom_color
				found["%s ground_horizon" % path] = material.ground_horizon_color


func _scene_paths() -> Array[String]:
	var paths: Array[String] = []
	for root in SCENE_ROOTS:
		if root.ends_with(".tscn"):
			paths.append(root)
		else:
			_collect_scenes(root, paths)
	return paths


func _collect_scenes(directory: String, paths: Array[String]) -> void:
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(".tscn"):
			paths.append("%s/%s" % [directory, file])
	for sub in DirAccess.get_directories_at(directory):
		_collect_scenes("%s/%s" % [directory, sub], paths)


func _all_nodes(root: Node) -> Array[Node]:
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	return nodes
