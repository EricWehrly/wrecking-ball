shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, shadows_disabled;

// Currents of the magnetic field running between attached guns, just under the ball's surface. `BallBolts` builds a mesh
// of ribbons once per change of the gun set; every vertex carries its ribbon's two end directions, and this shader bends
// the ribbon along the sphere, wobbles it, widens it toward the camera and animates it. Per frame cost is vertex math only.
//
// Vertex data: VERTEX = end A (unit direction), NORMAL = end B (unit direction), UV = (position along 0..1, side -1..1),
// COLOR = (seed 0..1, strand 0 main / 1 braid, 0, 1).

// Seams for gameplay. Instance uniforms, so every ball shares one material and `BallVisual` sets these per ball.
instance uniform float field_strength : hint_range(0.0, 1.0) = 1.0; // brightness and busyness
instance uniform float warning : hint_range(0.0, 1.0) = 0.0;        // 0 blue, 1 red
instance uniform float pulse : hint_range(0.0, 1.0) = 0.0;          // one-shot flash
instance uniform float shell_radius : hint_range(0.1, 4.0) = 0.5;   // the ball body's radius, set by `BallBolts`

// Look. Edit these to iterate.
uniform vec3 bolt_color : source_color = vec3(0.2, 0.65, 1.0);
uniform vec3 bolt_hot_color : source_color = vec3(0.8, 0.95, 1.0);
uniform vec3 warning_color : source_color = vec3(1.0, 0.1, 0.05);
uniform float bolt_gain : hint_range(0.0, 6.0) = 1.8;
uniform float bolt_width : hint_range(0.002, 0.08) = 0.012;     // metres
uniform float bolt_depth : hint_range(0.0, 0.2) = 0.04;         // metres below the surface
uniform float bolt_jitter : hint_range(0.0, 0.5) = 0.12;        // sideways wander as a fraction of the ribbon's length
uniform float bolt_jitter_speed : hint_range(0.0, 20.0) = 6.0;
uniform float travel_speed : hint_range(0.0, 8.0) = 1.4;        // travelling pulses per second
uniform float travel_density : hint_range(0.5, 12.0) = 3.0;     // pulses along a ribbon of unit length
uniform float travel_sharpness : hint_range(1.0, 16.0) = 5.0;
uniform float travel_gain : hint_range(0.0, 4.0) = 1.6;
uniform float base_glow : hint_range(0.0, 1.0) = 0.22;          // dim steady current between the pulses
uniform float flicker_rate : hint_range(0.0, 30.0) = 9.0;
uniform float flicker_depth : hint_range(0.0, 1.0) = 0.55;
uniform float braid_gain : hint_range(0.0, 1.0) = 0.6;

varying float along_ribbon;
varying float across_ribbon;
varying float seed_value;
varying float braid;
varying float ribbon_length;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

// A point on the ribbon's centre line in mesh space, under the surface.
vec3 centre_point(vec3 a, vec3 b, float t, float seed, float strand, float chord) {
	vec3 blend = mix(a, b, t);
	vec3 direction = normalize(blend + vec3(0.0001, 0.0002, 0.0));
	vec3 tangent = normalize(b - a + vec3(0.0001));
	vec3 sideways = normalize(cross(direction, tangent));
	float fade = sin(3.14159265 * t);
	float time = TIME * bolt_jitter_speed;
	float wander = sin(t * 9.0 + time + seed * 31.0) + 0.6 * sin(t * 17.0 - time * 1.3 + seed * 11.0);
	float amplitude = bolt_jitter * chord * fade * (strand > 0.5 ? 1.8 : 1.0) * mix(0.35, 1.0, field_strength);
	float depth = bolt_depth * (1.0 + 0.5 * sin(t * 5.0 + time * 0.5 + seed * 7.0));
	return direction * (shell_radius - depth) + sideways * wander * amplitude;
}

void vertex() {
	vec3 a = VERTEX;
	vec3 b = NORMAL;
	float seed = COLOR.r;
	float strand = COLOR.g;
	float t = UV.x;
	float chord = length(b - a) * shell_radius;

	vec3 here = centre_point(a, b, t, seed, strand, chord);
	vec3 ahead = centre_point(a, b, min(t + 0.03, 1.0), seed, strand, chord);
	vec3 behind = centre_point(a, b, max(t - 0.03, 0.0), seed, strand, chord);

	vec3 view_here = (MODELVIEW_MATRIX * vec4(here, 1.0)).xyz;
	vec3 view_tangent = (MODELVIEW_MATRIX * vec4(ahead - behind, 0.0)).xyz;
	vec3 side = cross(normalize(view_tangent + vec3(0.00001)), vec3(0.0, 0.0, 1.0));
	side = length(side) > 0.001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float width = bolt_width * (strand > 0.5 ? 0.6 : 1.0) * mix(0.6, 1.0, sin(3.14159265 * t));
	view_here += side * UV.y * width;

	POSITION = PROJECTION_MATRIX * vec4(view_here, 1.0);
	along_ribbon = t;
	across_ribbon = UV.y;
	seed_value = seed;
	braid = strand;
	ribbon_length = chord;
}

void fragment() {
	float edge = 1.0 - abs(across_ribbon);
	float profile = pow(clamp(edge, 0.0, 1.0), 1.5);

	float speed = travel_speed * (0.7 + hash(seed_value * 3.1 + braid));
	float phase = along_ribbon * ribbon_length * travel_density * 2.0 - TIME * speed + seed_value * 10.0;
	float packet = pow(max(sin(phase * 6.2831853), 0.0), travel_sharpness);

	float tick = floor(TIME * flicker_rate + seed_value * 40.0 + braid * 5.0);
	float flicker = 1.0 - flicker_depth * hash(tick);
	float busy = mix(0.4, 1.0, field_strength);

	float strand_gain = braid > 0.5 ? braid_gain : 1.0;
	float level = (base_glow + packet * travel_gain) * flicker * strand_gain * busy;
	vec3 tint = mix(bolt_color, warning_color, warning);
	vec3 hot = mix(bolt_hot_color, warning_color, warning * 0.7);

	vec3 light = mix(tint, hot, clamp(packet * 0.8, 0.0, 1.0)) * level * profile * bolt_gain;
	light += hot * pulse * profile * 2.0;
	float strength = mix(0.2, 1.0, field_strength);
	ALBEDO = light * strength;
	ALPHA = 1.0;
}
