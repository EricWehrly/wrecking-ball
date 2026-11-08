float env_hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float env_value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = env_hash12(i);
	float b = env_hash12(i + vec2(1.0, 0.0));
	float c = env_hash12(i + vec2(0.0, 1.0));
	float d = env_hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float env_fbm(vec2 p) {
	float sum = 0.5 * env_value_noise(p);
	sum += 0.25 * env_value_noise(p * 2.03 + 11.7);
	sum += 0.125 * env_value_noise(p * 4.11 + 3.1);
	return sum / 0.875;
}
