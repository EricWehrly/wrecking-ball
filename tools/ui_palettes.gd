extends RefCounted
## The one place UI colours are declared. `tools/gen_ui_theme.gd` turns each palette into
## `resources/themes/<id>.tres`; nothing else in the repo holds a UI colour literal.
##
## To add a look: add an entry here, run the generator, point `gui/theme/custom` at the new file.
## `tests/unit/test_ui_theme_contrast.gd` fails the build if a palette's text can land on a light
## background. `sky` is the world backdrop the HUD text must also survive without a panel behind it.

const DEFAULT_ID := "dark"

const PALETTES := {
	"dark": {
		"text": Color(0.94, 0.96, 0.98),
		"text_dim": Color(0.72, 0.77, 0.84),
		"accent": Color(0.4, 0.86, 1.0),
		"warning": Color(1.0, 0.78, 0.3),
		"danger": Color(1.0, 0.6, 0.56),
		"outline": Color(0.0, 0.0, 0.0, 0.85),
		"border": Color(0.32, 0.38, 0.5, 0.95),
		"surface": Color(0.045, 0.055, 0.08, 0.9),
		"surface_raised": Color(0.07, 0.085, 0.12, 0.96),
		"surface_dev": Color(0.02, 0.025, 0.04, 0.92),
		"control": Color(0.1, 0.12, 0.17, 0.96),
		"control_hover": Color(0.15, 0.19, 0.27, 0.98),
		"control_pressed": Color(0.09, 0.24, 0.32, 1.0),
		"control_disabled": Color(0.07, 0.08, 0.11, 0.9),
		"selection": Color(0.09, 0.24, 0.32, 1.0),
		"field": Color(0.03, 0.04, 0.06, 0.96),
		"fill": Color(0.4, 0.86, 1.0),
		"scrim": Color(0.0, 0.0, 0.0, 0.55),
		"sky": Color(0.06, 0.08, 0.12),
	},
}
