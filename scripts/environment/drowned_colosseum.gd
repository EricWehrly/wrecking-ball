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
## Build the water first and the walls, greenery and crowd one per frame after it, so the first
## frames of a scene aren't held up by the whole colosseum.
@export var staged_build: bool = false

@onready var _sun: DirectionalLight3D = $Sun
@onready var _gate: CurtainGate = $CurtainGate

var _generated: Node3D
var _built := false


func _ready() -> void:
	_gate.position = Vector3(0.0, WATER_Y, ColosseumLayout.gate_front_z())
	_apply_sun()
	if staged_build:
		build_staged()
	else:
		build()


func gate() -> CurtainGate:
	return _gate


## True once every part is built (immediately after `build`, later after `build_staged`).
func is_built() -> bool:
	return _built


func build() -> void:
	_start_build()
	_build_water_and_ruins()
	_build_walls()
	_build_greenery()
	_build_crowd()
	_built = true


## The water and ruins now, then the walls, greenery and crowd on following frames.
func build_staged() -> void:
	_start_build()
	_build_water_and_ruins()
	await get_tree().process_frame
	_build_walls()
	await get_tree().process_frame
	_build_greenery()
	await get_tree().process_frame
	_build_crowd()
	_built = true


func _start_build() -> void:
	_built = false
	if _generated != null:
		_generated.queue_free()
	_generated = Node3D.new()
	_generated.name = "Generated"
	add_child(_generated)


func _seeded(offset: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = generation_seed + offset
	return rng


func _build_walls() -> void:
	ColosseumArchitecture.build(_generated, _seeded(0))


func _build_water_and_ruins() -> void:
	ColosseumRuins.build(_generated, _seeded(1))


func _build_greenery() -> void:
	ColosseumGreenery.build(_generated, _seeded(2))


func _build_crowd() -> void:
	ColosseumCrowd.build(_generated, _seeded(3))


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
