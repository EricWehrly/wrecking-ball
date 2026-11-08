shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

// Swing smear ribbon: vertex colour carries tint and the speed/length fade; UV.y spans the width.
uniform float edge_softness : hint_range(0.05, 1.0) = 0.8;
uniform float streaks = 0.25;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float body = 1.0 - smoothstep(1.0 - edge_softness, 1.0, across);
	float lines = 1.0 - streaks * (0.5 + 0.5 * sin(UV.y * 40.0));
	ALBEDO = COLOR.rgb;
	ALPHA = clamp(COLOR.a * body * lines, 0.0, 1.0);
}
