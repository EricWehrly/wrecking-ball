class_name WoundFigure
extends Control
## A small body drawn zone by zone, each tinted by its wound load: the theme's dim text when
## unhurt, through warning, to danger at full load. A lasting wound gets a danger outline.
## Zone order is `Wounds.Zone`: head, torso, chain arm (the figure's right), off arm, left leg,
## right leg. Colours come from the theme's `Palette` type.

const PALETTE := &"Palette"
const OUTLINE_LASTING := 0.15

var loads := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var lasting := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])


func _init() -> void:
	custom_minimum_size = Vector2(56.0, 104.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_wounds(p_loads: PackedFloat32Array, p_lasting: PackedFloat32Array) -> void:
	loads = p_loads
	lasting = p_lasting
	queue_redraw()


## Each zone's shape in a 56 x 104 box: the figure faces the viewer, so the chain arm is on the left.
static func zone_rects() -> Array[Rect2]:
	return [
		Rect2(20.0, 0.0, 16.0, 16.0),
		Rect2(16.0, 18.0, 24.0, 38.0),
		Rect2(4.0, 20.0, 10.0, 34.0),
		Rect2(42.0, 20.0, 10.0, 34.0),
		Rect2(30.0, 58.0, 10.0, 46.0),
		Rect2(16.0, 58.0, 10.0, 46.0),
	]


func zone_colour(load: float) -> Color:
	var calm := get_theme_color(&"text_dim", PALETTE)
	var warning := get_theme_color(&"warning", PALETTE)
	var danger := get_theme_color(&"danger", PALETTE)
	if load <= 0.5:
		return calm.lerp(warning, load * 2.0)
	return warning.lerp(danger, (load - 0.5) * 2.0)


func _draw() -> void:
	var rects := zone_rects()
	var scale_factor := minf(size.x / 56.0, size.y / 104.0)
	var offset := (size - Vector2(56.0, 104.0) * scale_factor) * 0.5
	for zone in rects.size():
		var rect := Rect2(offset + rects[zone].position * scale_factor, rects[zone].size * scale_factor)
		draw_rect(rect, zone_colour(loads[zone]))
		if lasting[zone] >= OUTLINE_LASTING:
			draw_rect(rect, get_theme_color(&"danger", PALETTE), false, 2.0)
