class_name ImpactFx
extends VfxOneShot
## A heavy blunt hit: spark burst, dust puff, a short shockwave ring and a flash, all aimed along
## the hit normal. `strength` 0..1 scales size and counts.

const SCENE_PATH := "res://scenes/vfx/impact_fx.tscn"
const RING_SECONDS := 0.32
const FLASH_SECONDS := 0.14

static var _dust_quad: QuadMesh
static var _flash_quad: QuadMesh

var _strength := 1.0
var _size := 1.0

@onready var _ring: MeshInstance3D = $Ring
@onready var _flash: MeshInstance3D = $Flash
@onready var _light: OmniLight3D = $Light


static func spawn(parent: Node, position: Vector3, normal: Vector3, strength: float) -> Node3D:
	var impact: ImpactFx = (load(SCENE_PATH) as PackedScene).instantiate()
	impact._strength = clampf(strength, 0.0, 1.0)
	impact._size = lerpf(0.35, 1.0, impact._strength)
	impact.place(parent, position, VfxKit.basis_from_normal(normal))
	impact._launch()
	return impact


func _launch() -> void:
	lifetime = 1.9
	var sparks := VfxKit.spark_emitter(int(lerpf(16.0, 70.0, _strength)), 70.0, 5.0 * _size, 17.0 * _size, 0.5, 0.035)
	sparks.name = "Sparks"
	add_child(sparks)
	add_child(_dust())
	_ring.material_override = VfxKit.ring_material()
	_ring.position = Vector3.UP * 0.05
	_flash.mesh = flash_quad()
	_light.omni_range = 5.0 * _size
	_animate(0.0, 0.0)


func _dust() -> GPUParticles3D:
	var process := VfxKit.process_material(80.0, 0.6 * _size, 2.6 * _size)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.3 * _size
	process.damping_min = 1.5
	process.damping_max = 2.5
	process.scale_min = 0.9 * _size
	process.scale_max = 1.8 * _size
	process.scale_curve = VfxKit.scale_curve([Vector2(0.0, 0.35), Vector2(0.4, 0.8), Vector2(1.0, 1.0)])
	process.color_ramp = VfxKit.fade_ramp(Color(0.66, 0.58, 0.46, 0.75), Color(0.74, 0.68, 0.57, 0.0), 0.2)
	process.angle_min = -180.0
	process.angle_max = 180.0
	process.angular_velocity_min = -30.0
	process.angular_velocity_max = 30.0
	process.lifetime_randomness = 0.35
	var dust := VfxKit.burst(int(lerpf(8.0, 26.0, _strength)), 1.8, process, dust_quad())
	dust.name = "Dust"
	return dust


func _animate(_delta: float, _progress: float) -> void:
	var ring_t := clampf(age / RING_SECONDS, 0.0, 1.0)
	var ring_ease := 1.0 - pow(1.0 - ring_t, 3.0)
	_ring.visible = ring_t < 1.0
	_ring.scale = Vector3.ONE * lerpf(0.25, 2.6, ring_ease) * _size
	_ring.set_instance_shader_parameter("ring_color", Color(1.0, 0.93, 0.78, 0.85))
	_ring.set_instance_shader_parameter("fade", 1.0 - ring_t)
	_ring.set_instance_shader_parameter("band", lerpf(0.5, 0.12, ring_ease))
	_ring.set_instance_shader_parameter("fill", 0.35 * (1.0 - ring_t))
	_ring.set_instance_shader_parameter("wobble", 0.03)

	var flash_t := clampf(age / FLASH_SECONDS, 0.0, 1.0)
	_flash.visible = flash_t < 1.0
	_flash.scale = Vector3.ONE * lerpf(0.8, 1.5, flash_t) * _size
	_flash.transparency = flash_t
	_light.light_energy = 6.0 * _size * (1.0 - flash_t) * (1.0 - flash_t)
	_light.visible = flash_t < 1.0


static func dust_quad() -> QuadMesh:
	if _dust_quad == null:
		_dust_quad = VfxKit.quad_mesh(1.0, VfxKit.billboard_material(VfxKit.soft_disc_texture(), false))
	return _dust_quad


static func flash_quad() -> QuadMesh:
	if _flash_quad == null:
		var material := VfxKit.billboard_material(VfxKit.soft_disc_texture(), true)
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.vertex_color_use_as_albedo = false
		material.albedo_color = Color(4.0, 3.4, 2.4)
		_flash_quad = VfxKit.quad_mesh(1.6, material)
	return _flash_quad
