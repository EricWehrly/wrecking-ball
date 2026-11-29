class_name WorldLabel
extends Label3D
## Label3D that takes its font, size, colour and outline from the theme instead of per-node values.
## `color_role` names a `Palette` role (`UiColors.role`). Label3D font sizes are texture pixels, so
## the theme size is scaled up by `FONT_SCALE`.

const FONT_SCALE := 8
const OUTLINE_SCALE := 4

@export var color_role: StringName = &"text"


func _ready() -> void:
	font = UiFonts.body()
	font_size = UiActiveTheme.get_active().default_font_size * FONT_SCALE
	outline_size = OUTLINE_SCALE * FONT_SCALE / 2
	apply_roles()


func apply_roles() -> void:
	modulate = UiColors.role(color_role)
	outline_modulate = UiColors.outline()
