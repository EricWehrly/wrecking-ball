class_name UiColors
extends RefCounted
## Named colours from the live theme's `Palette` type, for code that is not in a Control tree
## (Label3D, materials, hand-drawn nodes). Control-tree UI never needs this: it inherits the theme.
## Declared by `tools/ui_palettes.gd`; read live, never cached, so a theme swap reaches every caller.

const TYPE := &"Palette"


static func role(role_name: StringName) -> Color:
	return UiActiveTheme.get_active().get_color(role_name, TYPE)


static func text() -> Color:
	return role(&"text")


static func text_dim() -> Color:
	return role(&"text_dim")


static func accent() -> Color:
	return role(&"accent")


static func warning() -> Color:
	return role(&"warning")


static func danger() -> Color:
	return role(&"danger")


static func outline() -> Color:
	return role(&"outline")


static func border() -> Color:
	return role(&"border")


static func surface() -> Color:
	return role(&"surface")


static func scrim() -> Color:
	return role(&"scrim")


static func sky() -> Color:
	return role(&"sky")
