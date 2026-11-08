@tool
class_name DrownedColosseum
extends Node3D
## Drowned Roman colosseum around the raft. Builds itself at _ready from a fixed seed; carries its
## own WorldEnvironment and sun, so the instancing scene adds no lighting.
## Contract: water surface at WATER_Y, no geometry above water within CLEAR_RADIUS of the origin,
## inner wall ellipse ARENA_A x ARENA_B, curtain gate on the -Z side ($CurtainGate). No collision.

const WATER_Y: float = ColosseumLayout.WATER_Y
const CLEAR_RADIUS: float = ColosseumLayout.CLEAR_RADIUS
const WATER_MATERIAL: ShaderMaterial = preload("res://resources/environment/water_material.tres")

@export var generation_seed: int = 7341
@export_range(5.0, 89.0) var sun_elevation_degrees: float = 57.0
@export_range(-180.0, 180.0) var sun_azimuth_degrees: float = 38.0
@export var rebuild_in_editor: bool = false: set = _set_rebuild_in_editor

@onready var _sun: DirectionalLight3D = $Sun
@onready var _gate: CurtainGate = $CurtainGate

var _generated: Node3D


func _ready() -> void:
	_gate.position = Vector3(0.0, WATER_Y, ColosseumLayout.gate_front_z())
	_apply_sun()
	build()


func gate() -> CurtainGate:
	return _gate


func build() -> void:
	if _generated != null:
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = generation_seed
	ColosseumArchitecture.build(_generated, rng)
	rng.seed = generation_seed + 1
	ColosseumRuins.build(_generated, rng)
	rng.seed = generation_seed + 2
	ColosseumGreenery.build(_generated, rng)
	rng.seed = generation_seed + 3
	ColosseumCrowd.build(_generated, rng)


## Unit vector toward the sun.
func sun_direction() -> Vector3:
	var elevation: float = deg_to_rad(sun_elevation_degrees)
	var azimuth: float = deg_to_rad(sun_azimuth_degrees)
	return Vector3(sin(azimuth) * cos(elevation), sin(elevation), cos(azimuth) * cos(elevation))


func _apply_sun() -> void:
	var toward_sun: Vector3 = sun_direction()
	_sun.basis = Basis.looking_at(-toward_sun, Vector3.UP if absf(toward_sun.y) < 0.99 else Vector3.FORWARD)
	WATER_MATERIAL.set_shader_parameter(&"sun_direction", toward_sun)
	WATER_MATERIAL.set_shader_parameter(&"sun_color", _sun.light_color)


func _set_rebuild_in_editor(value: bool) -> void:
	if value and is_inside_tree():
		_apply_sun()
		build()
