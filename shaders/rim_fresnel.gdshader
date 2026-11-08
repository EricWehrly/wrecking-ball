shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;

uniform vec4 rim_color : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float intensity : hint_range(0.0, 4.0) = 0.0;
uniform float rim_power : hint_range(0.5, 8.0) = 2.5;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	ALBEDO = rim_color.rgb * fresnel * intensity;
}
