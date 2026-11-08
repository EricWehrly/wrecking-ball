shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

// Expanding ring on a 2x2 plane: shockwaves (thick, with a hot inner fill) and water ripples (thin).
instance uniform vec4 ring_color : source_color = vec4(1.0);
instance uniform float fade = 1.0;
instance uniform float band = 0.15;
instance uniform float fill = 0.0;
instance uniform float wobble = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float angle = atan(p.y, p.x);
	float r = length(p) * (1.0 + wobble * (0.5 * sin(angle * 9.0) + 0.3 * sin(angle * 17.0 + 1.3)));
	float centre = 1.0 - band * 0.5;
	float d = abs(r - centre) / max(band * 0.5, 0.001);
	float ring = 1.0 - smoothstep(0.35, 1.0, d);
	float inner = fill * smoothstep(0.0, centre, r) * step(r, centre);
	float alpha = max(ring, inner) * step(r, 1.0);
	ALBEDO = ring_color.rgb;
	ALPHA = clamp(ring_color.a * fade * alpha, 0.0, 1.0);
}
