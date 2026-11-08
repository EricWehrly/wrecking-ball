shader_type spatial;
render_mode blend_mix, cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

#include "res://resources/environment/env_noise.gdshaderinc"

// Strip mesh: local x in [-0.5, 0.5] across, z in [0, 1] from mast to inner rope; basis Y stays unit length.
// INSTANCE_CUSTOM = (sag metres, phase, length metres, unused). Instance COLOR is the cloth dye.
uniform float wave_amplitude = 0.18;
uniform float wave_speed = 1.1;
uniform float translucency : hint_range(0.0, 1.0) = 0.6;

void vertex() {
	float along = VERTEX.z;
	float sag = INSTANCE_CUSTOM.r;
	float phase = INSTANCE_CUSTOM.g * 6.2831;
	float strip_length = max(INSTANCE_CUSTOM.b, 1.0);
	float belly = 4.0 * along * (1.0 - along);
	float wave_arg = TIME * wave_speed + along * 9.0 + phase;
	VERTEX.y += -sag * belly + sin(wave_arg) * wave_amplitude * belly + VERTEX.x * sin(wave_arg * 0.7) * 0.25 * belly;
	float slope = (-sag * 4.0 * (1.0 - 2.0 * along) + cos(wave_arg) * 9.0 * wave_amplitude * belly) / strip_length;
	NORMAL = normalize(vec3(0.0, 1.0, -slope));
}

void fragment() {
	float weave = env_value_noise(UV * vec2(40.0, 160.0)) * 0.08;
	float hem = step(0.42, abs(UV.x - 0.5));
	vec3 albedo = COLOR.rgb * (0.95 - weave);
	albedo = mix(albedo, albedo * 0.6, hem);
	ALBEDO = albedo;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = albedo * translucency;
}
