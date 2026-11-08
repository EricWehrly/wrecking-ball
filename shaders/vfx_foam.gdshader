shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

// Patchy foam disc lying on the water: value noise holes that open up as `fade` drops.
instance uniform float fade = 1.0;
instance uniform float seed = 0.0;
uniform vec4 foam_color : source_color = vec4(0.93, 0.97, 1.0, 0.85);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), w.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), w.x), w.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 q = p * 4.0 + vec2(seed, seed * 1.7);
	float n = noise(q) * 0.6 + noise(q * 2.3) * 0.4;
	float threshold = mix(0.75, 0.3, fade);
	float patches = smoothstep(threshold, threshold + 0.15, n);
	float edge = 1.0 - smoothstep(0.55, 1.0, r + (n - 0.5) * 0.3);
	ALBEDO = foam_color.rgb;
	ALPHA = clamp(foam_color.a * patches * edge * fade, 0.0, 1.0);
}
