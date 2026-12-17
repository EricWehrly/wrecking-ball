shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://resources/environment/env_noise.gdshaderinc"

uniform sampler2D ripple_normal_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ripple_normal_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

uniform vec3 shallow_color : source_color = vec3(0.24, 0.52, 0.44);
uniform vec3 deep_color : source_color = vec3(0.05, 0.22, 0.21);
uniform vec3 edge_band_color : source_color = vec3(0.07, 0.14, 0.09);
uniform vec3 foam_color : source_color = vec3(0.9, 0.92, 0.86);
uniform float murk_depth = 2.4;
uniform float clarity_depth = 1.6;
uniform float min_alpha : hint_range(0.0, 1.0) = 0.45;
uniform float foam_width = 0.35;
uniform float edge_band_width = 1.4;
uniform float ripple_scale_a = 0.045;
uniform float ripple_scale_b = 0.11;
uniform vec2 ripple_drift_a = vec2(0.010, 0.006);
uniform vec2 ripple_drift_b = vec2(-0.007, 0.012);
uniform float ripple_strength = 0.55;
uniform vec3 sun_direction = vec3(0.4, 0.8, 0.4);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.82);
uniform float glint_strength = 5.0;
uniform float glint_tilt = 3.5;
uniform float glint_sharpness = 260.0;

// Waves: the same function as WaterWaves (scripts/environment/water_waves.gd), fed each physics
// tick, so the water you see is the water the rafts float on.
uniform float wave_time = 0.0;
uniform vec4 swell[3];
uniform float swell_speed = 2.2;
uniform vec4 fronts_a[4];
uniform vec4 fronts_b[4];
uniform float front_fade = 14.0;

varying vec3 v_world_pos;
varying float v_wave_height;

float wave_height(vec2 at) {
	float height = 0.0;
	for (int i = 0; i < 3; i++) {
		vec4 wave = swell[i];
		if (wave.z <= 0.0) {
			continue;
		}
		float k = 6.2831853 / wave.z;
		height += wave.w * sin(k * (dot(wave.xy, at) - swell_speed * wave_time));
	}
	for (int i = 0; i < 4; i++) {
		vec4 a = fronts_a[i];
		vec4 b = fronts_b[i];
		float age = wave_time - b.x;
		if (b.y <= 0.0 || age < 0.0) {
			continue;
		}
		float along = dot(at - a.xy, a.zw);
		if (along < -b.z) {
			continue;
		}
		float offset = (along - b.w * age) / b.z;
		height += b.y * exp(-offset * offset) * exp(-age / front_fade);
	}
	return height;
}

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = wave_height(world.xz);
	float step = 0.25;
	float dx = wave_height(world.xz + vec2(step, 0.0)) - wave_height(world.xz - vec2(step, 0.0));
	float dz = wave_height(world.xz + vec2(0.0, step)) - wave_height(world.xz - vec2(0.0, step));
	VERTEX.y += height;
	NORMAL = normalize(vec3(-dx / (2.0 * step), 1.0, -dz / (2.0 * step)));
	v_wave_height = height;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = v_world_pos.xz * ripple_scale_a + TIME * ripple_drift_a;
	vec2 uv_b = v_world_pos.xz * ripple_scale_b + TIME * ripple_drift_b;
	vec3 normal_a = texture(ripple_normal_a, uv_a).rgb * 2.0 - 1.0;
	vec3 normal_b = texture(ripple_normal_b, uv_b).rgb * 2.0 - 1.0;
	vec2 slope = normal_a.xy + normal_b.xy;
	NORMAL_MAP = normalize(vec3(slope, 2.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = ripple_strength;

	float scene_depth_raw = texture(depth_texture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 scene_ndc = vec3(SCREEN_UV, scene_depth_raw) * 2.0 - 1.0;
#else
	vec3 scene_ndc = vec3(SCREEN_UV * 2.0 - 1.0, scene_depth_raw);
#endif
	vec4 scene_view = INV_PROJECTION_MATRIX * vec4(scene_ndc, 1.0);
	scene_view.xyz /= scene_view.w;
	vec3 scene_world = (INV_VIEW_MATRIX * vec4(scene_view.xyz, 1.0)).xyz;
	float vertical_depth = max(v_world_pos.y - scene_world.y, 0.0);
	float ray_depth = max(length(scene_view.xyz) - length(VERTEX), 0.0);

	float murk = 1.0 - exp(-vertical_depth / murk_depth);
	vec3 water = mix(shallow_color, deep_color, murk);

	float breakup = env_fbm(v_world_pos.xz * 1.7 + TIME * vec2(0.15, -0.1));
	float edge_band = (1.0 - smoothstep(foam_width, edge_band_width, vertical_depth)) * 0.7;
	water = mix(water, edge_band_color, edge_band * (0.6 + 0.4 * breakup));
	float foam_line = 1.0 - smoothstep(0.0, foam_width * (0.55 + breakup), vertical_depth);
	float foam = smoothstep(0.35, 0.75, foam_line + (breakup - 0.5) * 0.5);

	// Exaggerated normal only for the sparkle lobe, so glints appear even when the view faces away from the sun.
	vec3 glint_normal = normalize(vec3(slope.x * glint_tilt, 1.0, slope.y * glint_tilt));
	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float glint = pow(max(dot(reflect(-view_dir, glint_normal), normalize(sun_direction)), 0.0), glint_sharpness);
	glint *= smoothstep(0.55, 0.85, env_value_noise(v_world_pos.xz * 3.0 + TIME * 0.6));

	// A raised front reads by its darker body and a broken streak of white along its very top.
	water = mix(water, deep_color, smoothstep(0.2, 1.0, v_wave_height) * 0.55);
	float crest_foam = smoothstep(0.6, 1.0, v_wave_height) * smoothstep(0.25, 0.6, breakup);
	foam = max(foam, crest_foam);
	ALBEDO = mix(water, foam_color, foam);
	ROUGHNESS = mix(0.06, 0.6, foam);
	SPECULAR = 0.5;
	EMISSION = sun_color * glint * glint_strength * (1.0 - foam);
	ALPHA = clamp(max(min_alpha, 1.0 - exp(-ray_depth / clarity_depth)) + foam, 0.0, 1.0);
}
