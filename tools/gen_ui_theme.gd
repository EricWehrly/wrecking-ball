extends SceneTree
## Builds the project Theme from `tools/ui_palettes.gd`. Never hand-edit the output.
##
##   etk godot --headless --path . --script tools/gen_ui_theme.gd
##
## Declared here, read from the theme everywhere else: colours (`Palette` type), sizes (default 16,
## `SmallLabel` 14, `HeaderLabel` 22, `TitleLabel` 32), spacing (`Spacing` type), the universal text
## outline (on `Control`, so it reaches every Label and hand-drawn control), and the panel
## variations (`HudPanel`, `DevPanel`, `OverlayPanel`, `ScrimPanel`) the base scenes select.
## Game-agnostic on purpose: a later promotion to edub-toolkit is a move.

const Palettes := preload("res://tools/ui_palettes.gd")

const OUTPUT_FORMAT := "res://resources/themes/bog_%s.tres"
const BODY_FONT_PATH := "res://resources/fonts/orbitron/Orbitron-Regular.ttf"
const HEADING_FONT_PATH := "res://resources/fonts/audiowide/Audiowide-Regular.ttf"
const MONO_FONT_NAMES: PackedStringArray = ["Consolas", "Cascadia Mono", "Menlo", "monospace"]

const SIZE_SMALL := 14
const SIZE_BODY := 16
const SIZE_HEADER := 22
const SIZE_TITLE := 32
const OUTLINE_SIZE := 2

const SPACE_XS := 4
const SPACE_SM := 8
const SPACE_MD := 12
const SPACE_LG := 20

const CORNER_RADIUS := 6
const BORDER_WIDTH := 1
const KNOB_SIZE := 18


func _initialize() -> void:
	for id: String in Palettes.PALETTES:
		var path := OUTPUT_FORMAT % id
		var error := ResourceSaver.save(_build(Palettes.PALETTES[id]), path)
		if error != OK:
			push_error("gen_ui_theme: saving %s failed (error %d)" % [path, error])
			quit(1)
			return
		print("saved ", path)
	quit(0)


func _build(palette: Dictionary) -> Theme:
	var theme := Theme.new()
	theme.default_font = load(BODY_FONT_PATH)
	theme.default_font_size = SIZE_BODY
	_declare_roles(theme, palette)
	_declare_spacing(theme)
	_declare_text(theme, palette)
	_declare_panels(theme, palette)
	_declare_controls(theme, palette)
	_declare_fields(theme, palette)
	return theme


func _declare_roles(theme: Theme, palette: Dictionary) -> void:
	for role: String in palette:
		theme.set_color(StringName(role), &"Palette", palette[role])


func _declare_spacing(theme: Theme) -> void:
	theme.set_constant(&"xs", &"Spacing", SPACE_XS)
	theme.set_constant(&"sm", &"Spacing", SPACE_SM)
	theme.set_constant(&"md", &"Spacing", SPACE_MD)
	theme.set_constant(&"lg", &"Spacing", SPACE_LG)
	for type_name in [&"BoxContainer", &"VBoxContainer", &"HBoxContainer", &"FlowContainer", &"HFlowContainer", &"VFlowContainer"]:
		theme.set_constant(&"separation", type_name, SPACE_SM)
	theme.set_constant(&"h_separation", &"GridContainer", SPACE_SM)
	theme.set_constant(&"v_separation", &"GridContainer", SPACE_SM)
	for side in ["left", "top", "right", "bottom"]:
		theme.set_constant(StringName("margin_" + side), &"MarginContainer", SPACE_MD)


func _declare_text(theme: Theme, palette: Dictionary) -> void:
	var text: Color = palette["text"]
	theme.set_color(&"font_outline_color", &"Control", palette["outline"])
	theme.set_constant(&"outline_size", &"Control", OUTLINE_SIZE)

	var mono := SystemFont.new()
	mono.font_names = MONO_FONT_NAMES
	var heading: Font = load(HEADING_FONT_PATH)

	for type_name in [&"Label", &"Button", &"CheckBox", &"CheckButton", &"OptionButton", &"LinkButton", &"MenuButton"]:
		theme.set_font_size(&"font_size", type_name, SIZE_BODY)
	theme.set_color(&"font_color", &"Label", text)
	theme.set_color(&"font_shadow_color", &"Label", Color(0, 0, 0, 0))

	_variation(theme, &"SmallLabel", &"Label", null, SIZE_SMALL, palette["text_dim"])
	_variation(theme, &"HeaderLabel", &"Label", heading, SIZE_HEADER, text)
	_variation(theme, &"TitleLabel", &"Label", heading, SIZE_TITLE, text)
	_variation(theme, &"DimLabel", &"Label", null, SIZE_BODY, palette["text_dim"])
	_variation(theme, &"AccentLabel", &"Label", null, SIZE_BODY, palette["accent"])
	_variation(theme, &"WarningLabel", &"Label", null, SIZE_BODY, palette["warning"])
	_variation(theme, &"DangerLabel", &"Label", null, SIZE_BODY, palette["danger"])
	_variation(theme, &"DevLabel", &"Label", mono, SIZE_SMALL, text)
	_variation(theme, &"HudLabel", &"Label", null, SIZE_BODY, text)
	_variation(theme, &"HudHeaderLabel", &"Label", heading, SIZE_HEADER, text)
	_variation(theme, &"RichDevText", &"RichTextLabel", mono, SIZE_SMALL, text)
	theme.set_font_size(&"normal_font_size", &"RichDevText", SIZE_SMALL)
	theme.set_font_size(&"mono_font_size", &"RichDevText", SIZE_SMALL)
	theme.set_color(&"default_color", &"RichTextLabel", text)
	theme.set_font_size(&"normal_font_size", &"RichTextLabel", SIZE_BODY)


func _variation(theme: Theme, variation: StringName, base: StringName, font: Font, size: int, color: Color) -> void:
	theme.set_type_variation(variation, base)
	if font != null:
		theme.set_font(&"font", variation, font)
	theme.set_font_size(&"font_size", variation, size)
	theme.set_color(&"font_color", variation, color)


func _declare_panels(theme: Theme, palette: Dictionary) -> void:
	var surface := _box(palette["surface"], palette["border"], BORDER_WIDTH, SPACE_MD)
	theme.set_stylebox(&"panel", &"Panel", surface)
	theme.set_stylebox(&"panel", &"PanelContainer", surface)
	theme.set_stylebox(&"panel", &"PopupPanel", _box(palette["surface_raised"], palette["border"], BORDER_WIDTH, SPACE_SM))

	_panel_variation(theme, &"HudPanel", _box(palette["surface"], Color(0, 0, 0, 0), 0, SPACE_SM))
	_panel_variation(theme, &"DevPanel", _box(palette["surface_dev"], palette["border"], BORDER_WIDTH, SPACE_SM))
	_panel_variation(theme, &"OverlayPanel", _box(palette["surface_raised"], palette["border"], BORDER_WIDTH * 2, SPACE_LG))
	var scrim := StyleBoxFlat.new()
	scrim.bg_color = palette["scrim"]
	theme.set_type_variation(&"ScrimPanel", &"Panel")
	theme.set_stylebox(&"panel", &"ScrimPanel", scrim)

	theme.set_stylebox(&"panel", &"TooltipPanel", _box(palette["surface_raised"], palette["border"], BORDER_WIDTH, SPACE_SM))
	theme.set_color(&"font_color", &"TooltipLabel", palette["text"])
	theme.set_font_size(&"font_size", &"TooltipLabel", SIZE_SMALL)

	var separator := StyleBoxLine.new()
	separator.color = palette["border"]
	separator.thickness = 1
	theme.set_stylebox(&"separator", &"HSeparator", separator)
	var vertical := separator.duplicate() as StyleBoxLine
	vertical.vertical = true
	theme.set_stylebox(&"separator", &"VSeparator", vertical)
	theme.set_constant(&"separation", &"HSeparator", SPACE_SM)
	theme.set_constant(&"separation", &"VSeparator", SPACE_SM)


func _panel_variation(theme: Theme, variation: StringName, panel: StyleBox) -> void:
	theme.set_type_variation(variation, &"PanelContainer")
	theme.set_stylebox(&"panel", variation, panel)


func _declare_controls(theme: Theme, palette: Dictionary) -> void:
	var text: Color = palette["text"]
	var border: Color = palette["border"]
	var accent: Color = palette["accent"]
	var edge := _button_box(palette["control"], border)
	var hover := _button_box(palette["control_hover"], accent)
	var pressed := _button_box(palette["control_pressed"], accent)
	var disabled := _button_box(palette["control_disabled"], border)
	var focus := _button_box(Color(0, 0, 0, 0), accent)
	for type_name in [&"Button", &"OptionButton", &"MenuButton"]:
		theme.set_stylebox(&"normal", type_name, edge)
		theme.set_stylebox(&"hover", type_name, hover)
		theme.set_stylebox(&"pressed", type_name, pressed)
		theme.set_stylebox(&"hover_pressed", type_name, pressed)
		theme.set_stylebox(&"disabled", type_name, disabled)
		theme.set_stylebox(&"focus", type_name, focus)
		_button_colors(theme, type_name, palette)

	var clear := StyleBoxEmpty.new()
	clear.set_content_margin_all(SPACE_XS)
	for type_name in [&"CheckBox", &"CheckButton"]:
		for state in [&"normal", &"pressed", &"disabled", &"hover_pressed"]:
			theme.set_stylebox(state, type_name, clear)
		theme.set_stylebox(&"hover", type_name, clear)
		theme.set_stylebox(&"focus", type_name, focus)
		_button_colors(theme, type_name, palette)

	var popup := _box(palette["surface_raised"], border, BORDER_WIDTH, SPACE_XS)
	theme.set_stylebox(&"panel", &"PopupMenu", popup)
	theme.set_stylebox(&"hover", &"PopupMenu", _box(palette["selection"], Color(0, 0, 0, 0), 0, SPACE_XS))
	theme.set_stylebox(&"separator", &"PopupMenu", theme.get_stylebox(&"separator", &"HSeparator"))
	for item in [&"font_color", &"font_hover_color", &"font_accelerator_color"]:
		theme.set_color(item, &"PopupMenu", text)
	theme.set_color(&"font_disabled_color", &"PopupMenu", palette["text_dim"])
	theme.set_font_size(&"font_size", &"PopupMenu", SIZE_BODY)

	_declare_tabs(theme, palette)
	_declare_ranges(theme, palette)


func _button_colors(theme: Theme, type_name: StringName, palette: Dictionary) -> void:
	var text: Color = palette["text"]
	for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		theme.set_color(item, type_name, text)
	theme.set_color(&"font_disabled_color", type_name, palette["text_dim"])


func _declare_tabs(theme: Theme, palette: Dictionary) -> void:
	var text: Color = palette["text"]
	var selected := _box(palette["control_pressed"], palette["accent"], BORDER_WIDTH, SPACE_SM)
	var plain := _box(palette["control"], palette["border"], BORDER_WIDTH, SPACE_SM)
	var hovered := _box(palette["control_hover"], palette["border"], BORDER_WIDTH, SPACE_SM)
	for type_name in [&"TabContainer", &"TabBar"]:
		theme.set_stylebox(&"tab_selected", type_name, selected)
		theme.set_stylebox(&"tab_unselected", type_name, plain)
		theme.set_stylebox(&"tab_hovered", type_name, hovered)
		theme.set_stylebox(&"tab_disabled", type_name, _box(palette["control_disabled"], palette["border"], BORDER_WIDTH, SPACE_SM))
		theme.set_stylebox(&"tab_focus", type_name, _box(Color(0, 0, 0, 0), palette["accent"], BORDER_WIDTH, SPACE_SM))
		theme.set_color(&"font_selected_color", type_name, text)
		theme.set_color(&"font_unselected_color", type_name, palette["text_dim"])
		theme.set_color(&"font_hovered_color", type_name, text)
		theme.set_color(&"font_disabled_color", type_name, palette["text_dim"])
		theme.set_font_size(&"font_size", type_name, SIZE_BODY)
	theme.set_stylebox(&"panel", &"TabContainer", _box(palette["surface"], palette["border"], BORDER_WIDTH, SPACE_MD))


func _declare_ranges(theme: Theme, palette: Dictionary) -> void:
	var track := _box(palette["field"], palette["border"], BORDER_WIDTH, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	theme.set_stylebox(&"slider", &"HSlider", track)
	theme.set_stylebox(&"grabber_area", &"HSlider", _box(palette["fill"], palette["fill"], 0, 0))
	theme.set_stylebox(&"grabber_area_highlight", &"HSlider", _box(palette["accent"], palette["accent"], 0, 0))
	var knob := _knob(palette["text"], palette["border"])
	var knob_hot := _knob(palette["text"], palette["accent"])
	theme.set_icon(&"grabber", &"HSlider", knob)
	theme.set_icon(&"grabber_highlight", &"HSlider", knob_hot)
	theme.set_icon(&"grabber_disabled", &"HSlider", _knob(palette["text_dim"], palette["border"]))
	for type_name in [&"VScrollBar", &"HScrollBar"]:
		theme.set_stylebox(&"scroll", type_name, _box(palette["field"], palette["border"], 0, 0))
		theme.set_stylebox(&"grabber", type_name, _box(palette["control_hover"], palette["border"], BORDER_WIDTH, 0))
		theme.set_stylebox(&"grabber_highlight", type_name, _box(palette["control_pressed"], palette["accent"], BORDER_WIDTH, 0))
		theme.set_stylebox(&"grabber_pressed", type_name, _box(palette["fill"], palette["accent"], BORDER_WIDTH, 0))

	var bar_background := _box(palette["field"], palette["border"], BORDER_WIDTH, SPACE_XS)
	var bar_fill := _box(palette["fill"], Color(0, 0, 0, 0), 0, SPACE_XS)
	theme.set_stylebox(&"background", &"ProgressBar", bar_background)
	theme.set_stylebox(&"fill", &"ProgressBar", bar_fill)
	theme.set_color(&"font_color", &"ProgressBar", palette["text"])
	theme.set_font_size(&"font_size", &"ProgressBar", SIZE_SMALL)
	theme.set_constant(&"outline_size", &"ProgressBar", OUTLINE_SIZE)


func _declare_fields(theme: Theme, palette: Dictionary) -> void:
	var text: Color = palette["text"]
	var field := _box(palette["field"], palette["border"], BORDER_WIDTH, SPACE_SM)
	var focused := _box(palette["field"], palette["accent"], BORDER_WIDTH, SPACE_SM)
	for type_name in [&"LineEdit", &"TextEdit", &"CodeEdit"]:
		theme.set_stylebox(&"normal", type_name, field)
		theme.set_stylebox(&"focus", type_name, focused)
		theme.set_stylebox(&"read_only", type_name, field)
		theme.set_color(&"font_color", type_name, text)
		theme.set_color(&"font_selected_color", type_name, text)
		theme.set_color(&"font_placeholder_color", type_name, palette["text_dim"])
		theme.set_color(&"font_uneditable_color", type_name, text)
		theme.set_color(&"caret_color", type_name, palette["accent"])
		theme.set_color(&"selection_color", type_name, palette["selection"])
		theme.set_font_size(&"font_size", type_name, SIZE_BODY)
	theme.set_color(&"font_readonly_color", &"TextEdit", text)

	var selection := _box(palette["selection"], Color(0, 0, 0, 0), 0, SPACE_XS)
	for type_name in [&"ItemList", &"Tree"]:
		theme.set_stylebox(&"panel", type_name, field)
		theme.set_stylebox(&"selected", type_name, selection)
		theme.set_stylebox(&"selected_focus", type_name, selection)
		theme.set_stylebox(&"cursor", type_name, _box(Color(0, 0, 0, 0), palette["accent"], BORDER_WIDTH, SPACE_XS))
		theme.set_stylebox(&"cursor_unfocused", type_name, _box(Color(0, 0, 0, 0), palette["border"], BORDER_WIDTH, SPACE_XS))
		theme.set_color(&"font_color", type_name, text)
		theme.set_color(&"font_selected_color", type_name, text)
		theme.set_font_size(&"font_size", type_name, SIZE_BODY)
	theme.set_stylebox(&"hovered", &"ItemList", _box(palette["control_hover"], Color(0, 0, 0, 0), 0, SPACE_XS))
	theme.set_stylebox(&"hovered_selected", &"ItemList", selection)
	theme.set_color(&"font_hovered_color", &"ItemList", text)
	theme.set_color(&"font_hovered_selected_color", &"ItemList", text)
	theme.set_constant(&"v_separation", &"ItemList", SPACE_XS)


func _box(background: Color, border: Color, border_width: int, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(CORNER_RADIUS)
	box.set_content_margin_all(margin)
	return box


func _button_box(background: Color, border: Color) -> StyleBoxFlat:
	var box := _box(background, border, BORDER_WIDTH, SPACE_SM)
	box.content_margin_left = SPACE_MD + SPACE_XS
	box.content_margin_right = SPACE_MD + SPACE_XS
	return box


func _knob(fill: Color, ring: Color) -> ImageTexture:
	var image := Image.create(KNOB_SIZE, KNOB_SIZE, false, Image.FORMAT_RGBA8)
	var center := (KNOB_SIZE - 1) * 0.5
	var radius := KNOB_SIZE * 0.5
	for y in KNOB_SIZE:
		for x in KNOB_SIZE:
			var distance := Vector2(x - center, y - center).length()
			var color := fill if distance <= radius - 3.0 else ring
			color.a *= clampf(radius - distance, 0.0, 1.0)
			image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)
