shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://resources/environment/env_noise.gdshaderinc"

// Card is local x in [-0.5, 0.5], y in [0, 1] from stem to tip; UV matches. Instance COLOR tints it.
uniform int shape : hint_range(0, 2) = 0; // 0 leaf, 1 grass tuft, 2 blossom
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway_strength = 0.08;
uniform float sway_speed = 1.4;
uniform float translucency : hint_range(0.0, 1.0) = 0.45;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.6;

varying float v_shade;

void vertex() {
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = TIME * sway_speed + world_origin.x * 0.31 + world_origin.z * 0.23 + world_origin.y * 0.17;
	float weight = UV.y;
	VERTEX.x += sin(phase) * sway_strength * weight;
	VERTEX.z += cos(phase * 0.83) * sway_strength * weight;
	v_shade = 0.75 + 0.5 * env_hash12(world_origin.xz * 7.0 + world_origin.y);
}

float leaf_mask(vec2 uv) {
	float along = uv.y;
	float half_width = 0.46 * pow(sin(3.14159 * pow(along, 0.75)), 0.8);
	return step(abs(uv.x - 0.5), half_width) * step(0.02, along);
}

float tuft_mask(vec2 uv) {
	float blades = 7.0;
	float cell = floor(uv.x * blades);
	float height = 0.45 + 0.55 * env_hash12(vec2(cell, 3.0));
	float lean = (env_hash12(vec2(cell, 9.0)) - 0.5) * 0.6 * uv.y;
	float local_x = fract(uv.x * blades + lean) - 0.5;
	float width = 0.42 * (1.0 - uv.y / height);
	return step(abs(local_x), width) * step(uv.y, height);
}

float blossom_mask(vec2 uv) {
	vec2 p = (uv - 0.5) * 2.0;
	float angle = atan(p.y, p.x);
	float petals = 0.72 + 0.28 * cos(5.0 * angle);
	return step(length(p), petals);
}

void fragment() {
	float mask;
	vec3 albedo = COLOR.rgb * tint * v_shade;
	if (shape == 0) {
		mask = leaf_mask(UV);
		float midrib = 1.0 - smoothstep(0.0, 0.035, abs(UV.x - 0.5));
		albedo *= mix(0.65, 1.05, UV.y) * (1.0 - 0.25 * midrib);
	} else if (shape == 1) {
		mask = tuft_mask(UV);
		albedo *= mix(0.45, 1.1, UV.y);
	} else {
		mask = blossom_mask(UV);
		float centre = 1.0 - smoothstep(0.08, 0.22, length(UV - 0.5));
		albedo = mix(albedo, vec3(0.95, 0.8, 0.25), centre * 0.8);
	}
	ALBEDO = albedo;
	ALPHA = mask;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = roughness_value;
	SPECULAR = 0.35;
	BACKLIGHT = albedo * translucency;
}
