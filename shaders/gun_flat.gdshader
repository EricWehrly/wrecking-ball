shader_type spatial;
render_mode diffuse_toon, specular_disabled;

// One material for every gun model: the palette comes from the model's vertex colours, so a gun is a single draw with no
// textures. `wear` is per gun (an instance uniform), so a whole ball of guns still shares this one material.

instance uniform float wear : hint_range(0.0, 1.0) = 0.0;
uniform vec3 wear_color : source_color = vec3(0.9, 0.12, 0.08);
uniform float wear_mix : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	ALBEDO = mix(COLOR.rgb, wear_color, wear * wear_mix);
	ROUGHNESS = 1.0;
}
