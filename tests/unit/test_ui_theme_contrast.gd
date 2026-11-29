extends GutTest
## Guard (a): no theme text colour may land on a background it cannot be read against. Panels are
## judged over the worst backdrop (white), and every text colour against the project clear colour.
## Scene skies are not checked: the arena sky is bright, so all UI text sits on a backed panel
## (guard (c), `test_ui_text_in_panels`).

const THEMES_DIR := "res://resources/themes"
const TEXT_ROLES: Array[StringName] = [&"text", &"text_dim", &"accent", &"warning", &"danger"]
const SURFACE_ROLES: Array[StringName] = [
	&"surface", &"surface_raised", &"surface_dev", &"control", &"control_hover", &"control_pressed",
	&"field", &"selection", &"control_disabled",
]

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
	assert_lt(WbUiContrast.ratio(Color.WHITE, old_clear_colour), WbUiContrast.MIN_TEXT_RATIO)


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


func test_every_control_state_reads() -> void:
	for theme in _themes():
		for pair: Array in STATE_PAIRS:
			var box := theme.get_stylebox(pair[1], pair[0]) as StyleBoxFlat
			if box == null:
				fail_test("%s/%s is not a StyleBoxFlat" % [pair[0], pair[1]])
				continue
			assert_true(theme.has_color(pair[2], pair[0]), "%s declares %s" % [pair[0], pair[2]])
			var ratio := WbUiContrast.ratio(theme.get_color(pair[2], pair[0]), box.bg_color)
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
				var ratio := WbUiContrast.ratio(colour, panel.bg_color)
				assert_gte(ratio, WbUiContrast.MIN_TEXT_RATIO, "%s on a %s panel is %.2f" % [variation, panel.bg_color, ratio])
			assert_gte(WbUiContrast.ratio(colour, clear), WbUiContrast.MIN_TEXT_RATIO, "%s on the clear colour" % variation)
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
	var ratio := WbUiContrast.ratio(text, surface)
	assert_gte(ratio, WbUiContrast.MIN_TEXT_RATIO, "%s on %s is %.2f" % [text_role, surface_role, ratio])


func _assert_text_over(theme: Theme, backdrop: Color, source: String) -> void:
	for text_role in TEXT_ROLES:
		var ratio := WbUiContrast.ratio(theme.get_color(text_role, &"Palette"), backdrop)
		assert_gte(ratio, WbUiContrast.MIN_TEXT_RATIO, "%s over %s (%s) is %.2f" % [text_role, source, backdrop, ratio])
