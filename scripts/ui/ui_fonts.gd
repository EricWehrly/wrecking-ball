class_name UiFonts
extends RefCounted
## Fonts and sizes from the live theme, for code outside a Control tree (Label3D). Control-tree UI
## inherits them. Read live, never cached.

const SMALL := &"SmallLabel"
const HEADER := &"HeaderLabel"
const TITLE := &"TitleLabel"
const MONO := &"DevLabel"


static func body() -> Font:
	return UiActiveTheme.get_active().default_font


static func heading() -> Font:
	return UiActiveTheme.get_active().get_font(&"font", HEADER)


static func mono() -> Font:
	return UiActiveTheme.get_active().get_font(&"font", MONO)


static func body_size() -> int:
	return UiActiveTheme.get_active().default_font_size


static func size_of(variation: StringName) -> int:
	return UiActiveTheme.get_active().get_font_size(&"font_size", variation)
