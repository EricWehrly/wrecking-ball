shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

// Mesh UV.x tags the part: 0 cloth, 0.5 hair or hat, 1 skin.
// Instance COLOR is the tunic; INSTANCE_CUSTOM = (skin tone, phase, excitement, headwear tone).
uniform vec3 skin_light : source_color = vec3(0.86, 0.64, 0.48);
uniform vec3 skin_dark : source_color = vec3(0.36, 0.22, 0.14);
uniform vec3 hair_color : source_color = vec3(0.10, 0.07, 0.05);
uniform vec3 straw_color : source_color = vec3(0.80, 0.69, 0.42);
uniform vec3 linen_color : source_color = vec3(0.93, 0.91, 0.84);
uniform float bob_speed = 1.8;

varying vec3 v_cloth;
varying vec3 v_skin;
varying vec3 v_headwear;

void vertex() {
	float phase = INSTANCE_CUSTOM.g * 6.2831;
	float excitement = INSTANCE_CUSTOM.b;
	float bob = max(0.0, sin(TIME * (bob_speed + excitement * 4.0) + phase));
	VERTEX.y += bob * bob * (0.02 + excitement * 0.16);
	float sway = sin(TIME * (0.7 + excitement) + phase * 1.7) * (0.03 + 0.05 * excitement);
	VERTEX.x += sway * VERTEX.y;
	v_cloth = COLOR.rgb;
	v_skin = mix(skin_light, skin_dark, INSTANCE_CUSTOM.r);
	float headwear = INSTANCE_CUSTOM.a;
	v_headwear = headwear < 0.55 ? hair_color : (headwear < 0.8 ? straw_color : linen_color);
}

void fragment() {
	vec3 albedo = v_cloth;
	if (UV.x > 0.75) {
		albedo = v_skin;
	} else if (UV.x > 0.25) {
		albedo = v_headwear;
	}
	ALBEDO = albedo;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
}
