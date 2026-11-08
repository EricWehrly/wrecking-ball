class_name WaterSplash
extends VfxOneShot
## Something heavy hits the water: a ragged crown sheet, droplets, a foam patch and expanding
## ripples. `position` is on the water surface; `strength` 0..1 scales it.

const SCENE_PATH := "res://scenes/vfx/water_splash.tscn"
const CROWN_SECONDS := 0.85
## The water is a flat world plane, so spray falls back toward it along world down. This is the
## effect's own pull, not engine gravity.
const DROPLET_PULL := Vector3(0.0, -9.0, 0.0)

var _strength := 1.0
var _size := 1.0
var _seed := 0.0

@onready var _crown: MeshInstance3D = $Crown
@onready var _foam: MeshInstance3D = $Foam
@onready var _ripples: Array[MeshInstance3D] = [$RippleNear, $RippleFar]


static func spawn(parent: Node, position: Vector3, strength: float) -> Node3D:
	var splash: WaterSplash = (load(SCENE_PATH) as PackedScene).instantiate()
	splash._strength = clampf(strength, 0.0, 1.0)
	splash._size = lerpf(0.35, 1.0, splash._strength)
	splash._seed = randf() * 100.0
	splash.place(parent, position)
	splash._launch()
	return splash


func _launch() -> void:
	lifetime = 2.4
	for ripple in _ripples:
		ripple.material_override = VfxKit.ring_material()
	_crown.set_instance_shader_parameter("seed", _seed)
	_foam.set_instance_shader_parameter("seed", _seed)
	_foam.position.y = 0.03
	add_child(_droplets())
	add_child(_mist())
	_animate(0.0, 0.0)


func _droplets() -> GPUParticles3D:
	var process := VfxKit.process_material(24.0, 2.5 * _size, 6.5 * _size)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = 0.5 * _size
	process.emission_ring_inner_radius = 0.3 * _size
	process.emission_ring_height = 0.05
	process.radial_velocity_min = 0.6 * _size
	process.radial_velocity_max = 2.2 * _size
	process.gravity = DROPLET_PULL
	process.damping_min = 0.2
	process.damping_max = 0.8
	process.scale_min = 0.5
	process.scale_max = 1.0
	process.color_ramp = VfxKit.fade_ramp(Color(0.92, 0.97, 1.0, 0.9), Color(0.85, 0.93, 1.0, 0.0), 0.6)
	process.lifetime_randomness = 0.4
	var droplets := VfxKit.streak_emitter(int(lerpf(40.0, 140.0, _strength)), 1.3, process, 0.022 * _size, 0.1, false)
	droplets.name = "Droplets"
	return droplets


func _mist() -> GPUParticles3D:
	var process := VfxKit.process_material(60.0, 0.5 * _size, 1.8 * _size)
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = 0.4 * _size
	process.damping_min = 1.0
	process.damping_max = 2.0
	process.scale_min = 0.8 * _size
	process.scale_max = 1.6 * _size
	process.scale_curve = VfxKit.scale_curve([Vector2(0.0, 0.4), Vector2(1.0, 1.0)])
	process.color_ramp = VfxKit.fade_ramp(Color(0.95, 0.98, 1.0, 0.4), Color(0.95, 0.98, 1.0, 0.0))
	process.angle_min = -180.0
	process.angle_max = 180.0
	var mist := VfxKit.burst(int(lerpf(6.0, 16.0, _strength)), 1.2, process, ImpactFx.dust_quad())
	mist.name = "Mist"
	return mist


func _animate(_delta: float, _progress: float) -> void:
	var crown_t := clampf(age / CROWN_SECONDS, 0.0, 1.0)
	var rise := sin(PI * minf(crown_t * 1.15, 1.0))
	var height := maxf(0.02, 1.7 * _size * rise)
	_crown.visible = crown_t < 1.0
	_crown.scale = Vector3(lerpf(0.45, 1.15, sqrt(crown_t)) * _size, height, lerpf(0.45, 1.15, sqrt(crown_t)) * _size)
	_crown.position.y = height * 0.5
	_crown.set_instance_shader_parameter("fade", 1.0 - smoothstep(0.55, 1.0, crown_t))
	_crown.set_instance_shader_parameter("tear", 0.35 * crown_t)

	var foam_t := clampf(age / lifetime, 0.0, 1.0)
	_foam.scale = Vector3.ONE * lerpf(0.7, 1.7, sqrt(foam_t)) * _size
	_foam.set_instance_shader_parameter("fade", 1.0 - foam_t)

	for index in _ripples.size():
		var ripple := _ripples[index]
		var start := 0.08 + 0.3 * index
		var span := lifetime - start
		var ripple_t := clampf((age - start) / span, 0.0, 1.0)
		ripple.visible = age >= start and ripple_t < 1.0
		ripple.position.y = 0.02 + 0.005 * index
		ripple.scale = Vector3.ONE * lerpf(0.5, 4.2 - index, sqrt(ripple_t)) * _size
		ripple.set_instance_shader_parameter("ring_color", Color(0.9, 0.97, 1.0, 0.45))
		ripple.set_instance_shader_parameter("fade", (1.0 - ripple_t) * (1.0 - ripple_t))
		ripple.set_instance_shader_parameter("band", lerpf(0.14, 0.03, ripple_t))
		ripple.set_instance_shader_parameter("fill", 0.0)
		ripple.set_instance_shader_parameter("wobble", 0.004)

