shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://resources/environment/env_noise.gdshaderinc"

// UV is metres in the face plane (u along the face, v up), so masonry coursing stays square on every mesh.
uniform vec3 travertine_light : source_color = vec3(0.86, 0.78, 0.63);
uniform vec3 travertine_dark : source_color = vec3(0.67, 0.57, 0.43);
uniform vec3 grime_color : source_color = vec3(0.33, 0.30, 0.25);
uniform vec3 moss_color : source_color = vec3(0.30, 0.40, 0.12);
uniform vec3 algae_color : source_color = vec3(0.12, 0.21, 0.12);
uniform float water_level = -3.0;
uniform float wet_band = 0.9;
uniform vec2 block_size = vec2(2.1, 0.74);
uniform float moss_coverage : hint_range(0.0, 1.0) = 0.5;
uniform float grime_strength : hint_range(0.0, 1.0) = 0.6;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float joint_mask(vec2 uv, out vec2 block_id) {
	float row = floor(uv.y / block_size.y);
	float x = uv.x / block_size.x + 0.5 * mod(row, 2.0);
	block_id = vec2(floor(x), row);
	vec2 f = vec2(fract(x), fract(uv.y / block_size.y));
	vec2 edge = min(f, 1.0 - f) * block_size;
	return 1.0 - smoothstep(0.012, 0.04, min(edge.x, edge.y));
}

void fragment() {
	vec2 block_id;
	float joint = joint_mask(UV, block_id);
	float block_tone = env_hash12(block_id + 17.0);
	float blotch = env_fbm(UV * 0.35 + block_id * 0.13);
	vec3 albedo = mix(travertine_dark, travertine_light, clamp(0.3 + 0.55 * block_tone + 0.5 * (blotch - 0.5), 0.0, 1.0));

	float pores = smoothstep(0.8, 0.92, env_value_noise(UV * vec2(9.0, 23.0) + block_id * 3.1));
	albedo *= 1.0 - 0.3 * pores;

	float streak_noise = env_fbm(vec2((v_world_pos.x + v_world_pos.z) * 0.5, v_world_pos.y * 0.045));
	float streaks = smoothstep(0.5, 0.85, streak_noise) * grime_strength;
	albedo = mix(albedo, grime_color, streaks * 0.55);
	albedo = mix(albedo, grime_color, joint * 0.32);

	float height_above_water = v_world_pos.y - water_level;
	float wet = 1.0 - smoothstep(0.0, wet_band * (0.5 + blotch), height_above_water);
	float submerged = 1.0 - smoothstep(-0.08, 0.04, height_above_water);
	albedo *= mix(1.0, 0.5, wet);
	albedo = mix(albedo, algae_color, clamp(wet * 0.45 + submerged * 0.55, 0.0, 1.0));

	float facing_up = v_world_normal.y;
	float moss_noise = env_fbm(v_world_pos.xz * 0.55 + v_world_pos.y * 0.3 + 3.0);
	float moss = smoothstep(0.55, 0.9, facing_up) * smoothstep(1.0 - moss_coverage, 1.0 - moss_coverage * 0.4, moss_noise);
	moss = max(moss, joint * wet * 0.85);
	albedo = mix(albedo, moss_color * (0.7 + 0.6 * blotch), clamp(moss, 0.0, 1.0));

	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = mix(0.9, 0.35, wet * (1.0 - moss));
	SPECULAR = 0.3;
}
