class_name VfxKit
extends RefCounted
## Shared builders for the vfx scenes: textures, materials and particle emitters. Effects never use
## engine gravity; any pull a particle feels is set explicitly by the effect.

const RING_SHADER := preload("res://shaders/vfx_ring.gdshader")

static var _soft_disc: Texture2D
static var _star: Texture2D
static var _ring_material: ShaderMaterial


static func soft_disc_texture() -> Texture2D:
	if _soft_disc == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.45, Color(1, 1, 1, 0.55))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(0.5, 0.0)
		texture.width = 64
		texture.height = 64
		_soft_disc = texture
	return _soft_disc


static func star_texture() -> Texture2D:
	if _star == null:
		var size := 64
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / float(size) * 2.0 - Vector2.ONE
				var core := clampf(1.0 - p.length() * 2.2, 0.0, 1.0)
				var rays := maxf(_ray(p.x, p.y), _ray(p.y, p.x)) * 0.9
				var diagonal := maxf(_ray((p.x + p.y) * 0.7071, (p.x - p.y) * 0.7071),
						_ray((p.x - p.y) * 0.7071, (p.x + p.y) * 0.7071)) * 0.35
				var value := clampf(core * core + rays + diagonal, 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, value))
		_star = ImageTexture.create_from_image(image)
	return _star


static func _ray(along: float, across: float) -> float:
	var length_falloff := clampf(1.0 - absf(along), 0.0, 1.0)
	var width_falloff := clampf(1.0 - absf(across) * 18.0, 0.0, 1.0)
	return length_falloff * length_falloff * width_falloff


static func ring_material() -> ShaderMaterial:
	if _ring_material == null:
		_ring_material = ShaderMaterial.new()
		_ring_material.shader = RING_SHADER
	return _ring_material


## A basis whose +Y is `normal`, for meshes and emitters authored around local up.
static func basis_from_normal(normal: Vector3) -> Basis:
	var up := normal.normalized() if normal.length_squared() > 1e-8 else Vector3.UP
	var helper := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT
	var x_axis := helper.cross(up).normalized()
	var z_axis := x_axis.cross(up).normalized()
	return Basis(x_axis, up, z_axis)


static func random_in_cone(axis: Vector3, half_angle: float) -> Vector3:
	var frame := basis_from_normal(axis)
	var cos_theta := lerpf(cos(half_angle), 1.0, randf())
	var sin_theta := sqrt(maxf(0.0, 1.0 - cos_theta * cos_theta))
	var phi := randf() * TAU
	return (frame.x * cos(phi) * sin_theta + frame.y * cos_theta + frame.z * sin(phi) * sin_theta).normalized()


static func billboard_material(texture: Texture2D, additive: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.disable_receive_shadows = true
	return material


static func fade_ramp(start: Color, end: Color, hold: float = 0.0) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.set_color(0, start)
	gradient.set_color(1, end)
	if hold > 0.0:
		gradient.add_point(hold, start)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	texture.use_hdr = true
	return texture


static func scale_curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


## A burst emitter with no gravity, local +Y as its aim; position and aim come from the node's
## transform.
static func burst(amount: int, lifetime: float, process: ParticleProcessMaterial, mesh: Mesh) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.amount = maxi(1, amount)
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.local_coords = false
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-12, -12, -12), Vector3(24, 24, 24))
	particles.emitting = true
	return particles


static func process_material(spread_degrees: float, speed_min: float, speed_max: float) -> ParticleProcessMaterial:
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = spread_degrees
	process.initial_velocity_min = speed_min
	process.initial_velocity_max = speed_max
	process.gravity = Vector3.ZERO
	return process


## Streak sparks: velocity-stretched ribbon trails, hot white fading to orange.
static func spark_emitter(amount: int, spread_degrees: float, speed_min: float, speed_max: float,
		lifetime: float, width: float) -> GPUParticles3D:
	var process := process_material(spread_degrees, speed_min, speed_max)
	process.damping_min = 6.0
	process.damping_max = 14.0
	process.color_ramp = fade_ramp(Color(2.6, 1.3, 0.45, 1.0), Color(1.4, 0.25, 0.03, 0.0), 0.25)
	process.lifetime_randomness = 0.6
	return streak_emitter(amount, lifetime, process, width, 0.07, true)


## Ribbon-trail particles: each particle draws as a thin cross-shaped streak along its recent path.
static func streak_emitter(amount: int, lifetime: float, process: ParticleProcessMaterial, width: float,
		trail_seconds: float, additive: bool) -> GPUParticles3D:
	var ribbon := RibbonTrailMesh.new()
	ribbon.shape = RibbonTrailMesh.SHAPE_CROSS
	ribbon.size = width
	ribbon.sections = 4
	ribbon.section_segments = 1
	var taper := Curve.new()
	taper.add_point(Vector2(0.0, 0.0))
	taper.add_point(Vector2(1.0, 1.0))
	ribbon.curve = taper

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.vertex_color_use_as_albedo = true
	material.use_particle_trails = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	ribbon.material = material

	var particles := burst(amount, lifetime, process, ribbon)
	particles.trail_enabled = true
	particles.trail_lifetime = trail_seconds
	return particles


static func quad_mesh(size: float, material: Material) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


## A flat disc on the local XZ plane drawn with the ring shader; set its instance uniforms per use.
static func ring_instance(name: String) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	var instance := MeshInstance3D.new()
	instance.name = name
	instance.mesh = plane
	instance.material_override = ring_material()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance
