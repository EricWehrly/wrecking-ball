shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

// CylinderMesh side UVs span v 0..0.5 (top to bottom), so v is rescaled. Open cylinder sheet of a splash crown: ragged top edge that rises with the sheet, streaked walls.
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
instance uniform float tear = 0.0;
uniform vec4 water_color : source_color = vec4(0.86, 0.95, 1.0, 0.8);
uniform vec4 base_color : source_color = vec4(0.45, 0.65, 0.68, 0.55);

void fragment() {
	float u = UV.x * 6.2831853;
	float jag = 0.18 + 0.12 * sin(u * 7.0 + seed) + 0.08 * sin(u * 13.0 + seed * 2.3) + 0.05 * sin(u * 29.0 + seed * 0.7);
	jag += tear;
	float v = UV.y * 2.0;
	float top = smoothstep(jag, jag + 0.1, v);
	float base = 1.0 - smoothstep(0.8, 1.0, v);
	float streak = 0.7 + 0.3 * sin(u * 23.0 + seed + v * 3.0);
	ALBEDO = mix(water_color.rgb, base_color.rgb, smoothstep(0.4, 1.0, v));
	ALPHA = clamp(mix(water_color.a, base_color.a, v) * top * base * streak * fade, 0.0, 1.0);
}
