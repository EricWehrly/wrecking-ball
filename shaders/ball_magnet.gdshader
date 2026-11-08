shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back, shadows_disabled;

// The ball's membrane: a nearly see-through bubble of gel. Faint fill, a soft fresnel rim and a slow shimmer; the field
// itself (bolts between the guns) is drawn by `ball_bolts.gdshader`. The surface breathes on its own and can be squashed
// and wobbled from script (a jump or landing). Additive and depth-write-free, so it never sorts against the guns on it.
// The pattern is keyed to directions from the ball's centre in mesh space (radius 0.5), so it rolls with the ball and
// ignores the mesh scale that follows the gun load. No textures, no screen reads, no loops.

// Seams for gameplay. Instance uniforms, so every ball shares one material and `BallVisual` sets these per ball.
instance uniform float field_strength : hint_range(0.0, 1.0) = 1.0; // glow intensity
instance uniform float warning : hint_range(0.0, 1.0) = 0.0;        // 0 blue, 1 red
instance uniform float pulse : hint_range(0.0, 1.0) = 0.0;          // one-shot flash
instance uniform float squash : hint_range(-1.0, 1.0) = 0.0;        // + flattens along squash_axis and bulges sideways
instance uniform vec3 squash_axis = vec3(0.0, 1.0, 0.0);            // world space
instance uniform float wobble_amount : hint_range(0.0, 1.0) = 0.0;  // extra surface ripple, 0 is just the idle breathing

// Look. Edit these to iterate.
uniform vec3 glow_color : source_color = vec3(0.15, 0.6, 1.0);
uniform vec3 warning_color : source_color = vec3(1.0, 0.1, 0.05);
uniform float opacity : hint_range(0.0, 1.0) = 0.06;       // fill of the whole bubble
uniform float rim_power : hint_range(0.5, 8.0) = 3.0;
uniform float rim_gain : hint_range(0.0, 4.0) = 1.1;
uniform float shimmer_gain : hint_range(0.0, 1.0) = 0.08;
uniform float shimmer_scale : hint_range(1.0, 12.0) = 5.0;
uniform float idle_amount : hint_range(0.0, 0.1) = 0.018;  // breathing, as a fraction of the radius
uniform float idle_speed : hint_range(0.0, 4.0) = 1.1;
uniform float squash_scale : hint_range(0.0, 1.0) = 0.35;  // how far squash = 1 flattens
uniform float ripple_scale : hint_range(0.0, 0.2) = 0.06;
uniform float ripple_speed : hint_range(0.0, 30.0) = 14.0;

varying vec3 local_position;

void vertex() {
	vec3 direction = normalize(VERTEX);
	vec3 axis = normalize((inverse(MODEL_MATRIX) * vec4(normalize(squash_axis), 0.0)).xyz);
	vec3 along = axis * dot(VERTEX, axis);
	vec3 across = VERTEX - along;
	vec3 shaped = along * (1.0 - squash * squash_scale) + across * (1.0 + squash * squash_scale * 0.5);

	float t = TIME * idle_speed;
	float breathe = sin(direction.x * 3.0 + t) * sin(direction.y * 2.6 - t * 0.8) * sin(direction.z * 3.4 + t * 1.3);
	float ripple = sin(dot(direction, vec3(5.0, 7.0, 3.0)) + TIME * ripple_speed) * wobble_amount * ripple_scale;
	VERTEX = shaped + direction * (breathe * idle_amount + ripple) * 0.5;
	local_position = direction;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - facing, rim_power);
	vec3 q = local_position * shimmer_scale;
	float shimmer = 0.5 + 0.5 * sin(q.x * 3.1 + TIME * 0.7) * sin(q.y * 2.7 - TIME * 0.5) * sin(q.z * 3.3 + TIME * 0.9);

	float strength = mix(0.2, 1.0, field_strength);
	vec3 tint = mix(glow_color, warning_color, warning);
	vec3 light = tint * (rim * rim_gain + shimmer * shimmer_gain + opacity * 0.4) * strength;
	light += tint * pulse * (0.4 + rim * 2.0);

	ALBEDO = light;
	ALPHA = clamp(opacity + rim * 0.45 + pulse * 0.5, 0.0, 1.0);
}
