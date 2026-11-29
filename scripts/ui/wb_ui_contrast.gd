class_name WbUiContrast
extends RefCounted
## WCAG 2.x contrast math. `ratio()` of a translucent colour is taken after compositing it over
## `backdrop`, so a panel is judged against the worst thing that can sit behind it.

const MIN_TEXT_RATIO := 4.5
const MIN_LARGE_OR_DISABLED_RATIO := 3.0
const WORST_BACKDROP := Color.WHITE


static func luminance(color: Color) -> float:
	return 0.2126 * _linear(color.r) + 0.7152 * _linear(color.g) + 0.0722 * _linear(color.b)


static func over(foreground: Color, backdrop: Color) -> Color:
	var alpha := foreground.a
	return Color(
		foreground.r * alpha + backdrop.r * (1.0 - alpha),
		foreground.g * alpha + backdrop.g * (1.0 - alpha),
		foreground.b * alpha + backdrop.b * (1.0 - alpha),
		1.0)


static func ratio(foreground: Color, background: Color, backdrop: Color = WORST_BACKDROP) -> float:
	var flat_background := over(background, backdrop)
	var flat_foreground := over(foreground, flat_background)
	var lighter := maxf(luminance(flat_foreground), luminance(flat_background))
	var darker := minf(luminance(flat_foreground), luminance(flat_background))
	return (lighter + 0.05) / (darker + 0.05)


static func _linear(channel: float) -> float:
	if channel <= 0.04045:
		return channel / 12.92
	return pow((channel + 0.055) / 1.055, 2.4)
