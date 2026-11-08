shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://resources/environment/env_noise.gdshaderinc"

// Half-curtain mesh: local x in [0, width] from the pinned outer edge to the centre seam, y in [-height, 0] from hem to rod.
uniform float curtain_width = 10.3;
uniform float curtain_height = 21.0;
uniform float pleat_wavelength = 1.3;
uniform float base_pleat_depth = 0.22;
uniform float gathered_pleat_depth = 0.55;
uniform float gather_ratio = 0.82;
uniform float hem_lift = 2.5;
uniform float wave_amplitude = 0.35;
uniform float wave_speed = 0.9;
uniform vec3 cloth_color : source_color = vec3(0.42, 0.05, 0.08);
uniform vec3 trim_color : source_color = vec3(0.85, 0.62, 0.22);
uniform float water_level = -3.0;

instance uniform float open_amount = 0.0;
instance uniform float agitation = 0.0;

varying float v_fold;
varying vec2 v_cloth_uv;
varying float v_world_y;

void vertex() {
	float across = clamp(VERTEX.x / curtain_width, 0.0, 1.0);
	float drop = clamp(-VERTEX.y / curtain_height, 0.0, 1.0);
	float open_t = smoothstep(0.0, 1.0, open_amount);
	float gather = open_t * gather_ratio * (0.85 + 0.15 * drop);
	float k = 6.2831 / pleat_wavelength;
	float pleat_depth = mix(base_pleat_depth, gathered_pleat_depth, open_t);
	float pleat_phase = VERTEX.x * k;
	float pleat = sin(pleat_phase) * pleat_depth;

	float swing = wave_amplitude * (1.0 + agitation * 3.0) * drop;
	float wave_arg = TIME * wave_speed * (1.0 + agitation) + VERTEX.x * 0.35 - VERTEX.y * 0.18;
	float wave = sin(wave_arg) * swing;

	float x_new = VERTEX.x * (1.0 - gather);
	float y_new = VERTEX.y + open_t * hem_lift * drop * drop * across;
	float z_new = pleat + wave;

	float dz_dx = cos(pleat_phase) * k * pleat_depth / max(1.0 - gather, 0.05) + cos(wave_arg) * 0.35 * swing;
	float dz_dy = -cos(wave_arg) * 0.18 * swing;
	NORMAL = normalize(vec3(-dz_dx, -dz_dy, 1.0));
	VERTEX = vec3(x_new, y_new, z_new);
	v_fold = sin(pleat_phase);
	v_cloth_uv = vec2(across, drop);
	v_world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float drop = v_cloth_uv.y;
	float band_low = step(0.86, drop) * step(drop, 0.9) + step(0.93, drop) * step(drop, 0.945);
	float band_high = step(0.035, drop) * step(drop, 0.06);
	float seam_edge = step(0.97, v_cloth_uv.x);
	float meander = step(0.5, fract(v_cloth_uv.x * 26.0 + step(0.5, fract(drop * 60.0)) * 0.5)) * step(0.9, drop) * step(drop, 0.93);
	float trim = clamp(band_low + band_high + seam_edge + meander, 0.0, 1.0);
	vec3 albedo = mix(cloth_color, trim_color, trim);
	albedo *= 0.78 + 0.22 * v_fold;
	albedo *= 0.94 + 0.12 * env_value_noise(v_cloth_uv * vec2(90.0, 300.0));
	float wet = 1.0 - smoothstep(0.0, 1.2, v_world_y - water_level);
	albedo *= mix(1.0, 0.5, wet);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = albedo + cloth_color * rim * 0.6 * (1.0 - trim);
	ROUGHNESS = mix(0.85, 0.4, trim);
	METALLIC = trim * 0.7;
	SPECULAR = 0.35;
}
