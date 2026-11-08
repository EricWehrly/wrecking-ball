class_name UiActiveTheme
extends RefCounted
## The one place code outside a Control tree asks "which theme is live". A runtime palette swap
## changes this function and nothing else.

static func get_active() -> Theme:
	return ThemeDB.get_project_theme()
