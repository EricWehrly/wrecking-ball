class_name WaterWaves
extends Node
## The arena's waves: one function for both what the water looks like and what it does to rafts.
## A gentle ambient swell (a few long sine waves) plus wave fronts: a band of raised water that
## starts at a point on the wall and runs across the arena along a direction, fading as it goes
## (the wave machine sends these). Heights are metres above the still water line.
##
## `current` is the live instance: rafts float on `height_at` and are pushed by `slope_at`. It feeds
## the water material the same numbers each tick (`wave_time`, swell and front uniforms), so the
## shader's displacement matches the physics.

const GROUP := &"water_waves"
const MAX_FRONTS := 4
## Swell: (direction x, direction z, wavelength m, amplitude m) per wave, and its speed (m/s).
const SWELL: Array[Vector4] = [Vector4(0.8, 0.6, 14.0, 0.07), Vector4(-0.5, 0.86, 9.0, 0.05), Vector4(0.2, -0.98, 6.0, 0.03)]
const SWELL_SPEED := 2.2
## A front's default height (m), half-width of its band (m), speed (m/s), and how long it lasts (s).
const FRONT_HEIGHT := 1.2
const FRONT_WIDTH := 3.5
const FRONT_SPEED := 8.0
const FRONT_LIFE := 14.0
## How fast a front dies down (s): slow enough to cross the arena and still matter in the middle.
const FRONT_FADE_SECONDS := 14.0

## The live waves (a Node, not typed as this class: a script holding a static of its own type
## leaks at exit, see `.github/lessons-learned.md`).
static var current: Node

@export var water_material: ShaderMaterial

var time := 0.0
## origin x, origin z, direction x, direction z / start time, height, width, speed.
var _fronts_a: Array[Vector4] = []
var _fronts_b: Array[Vector4] = []


static func height_at_point(point: Vector3) -> float:
	return float(current.call(&"height_at", point)) if current != null else 0.0


## Where the fronts are carrying water at `point` (their direction times their height there):
## floating things go along with a passing wave, not just up and down.
static func carry_at_point(point: Vector3) -> Vector2:
	return current.call(&"carry_at", point) if current != null else Vector2.ZERO


static func slope_at_point(point: Vector3) -> Vector2:
	return current.call(&"slope_at", point) if current != null else Vector2.ZERO


func _enter_tree() -> void:
	add_to_group(GROUP)
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _physics_process(delta: float) -> void:
	advance(delta)


## One tick (public so tests can step it): time moves on, spent fronts drop, the shader is told.
func advance(delta: float) -> void:
	time += delta
	for index in range(_fronts_b.size() - 1, -1, -1):
		if time - _fronts_b[index].x > FRONT_LIFE:
			_fronts_a.remove_at(index)
			_fronts_b.remove_at(index)
	_feed_material()


## Sends a wave front from `origin` along `direction` (horizontal). Oldest drops past `MAX_FRONTS`.
func add_front(origin: Vector3, direction: Vector3, height: float = FRONT_HEIGHT, width: float = FRONT_WIDTH, speed: float = FRONT_SPEED) -> void:
	var flat := Vector2(direction.x, direction.z).normalized()
	if _fronts_a.size() >= MAX_FRONTS:
		_fronts_a.remove_at(0)
		_fronts_b.remove_at(0)
	_fronts_a.append(Vector4(origin.x, origin.z, flat.x, flat.y))
	_fronts_b.append(Vector4(time, height, width, speed))
	_feed_material()


func front_count() -> int:
	return _fronts_a.size()


func height_at(point: Vector3) -> float:
	var at := Vector2(point.x, point.z)
	var height := 0.0
	for wave in SWELL:
		var k := TAU / wave.z
		height += wave.w * sin(k * (Vector2(wave.x, wave.y).dot(at) - SWELL_SPEED * time))
	for index in _fronts_a.size():
		height += _front_height(index, at)
	return height


func carry_at(point: Vector3) -> Vector2:
	var at := Vector2(point.x, point.z)
	var carry := Vector2.ZERO
	for index in _fronts_a.size():
		carry += Vector2(_fronts_a[index].z, _fronts_a[index].w) * _front_height(index, at)
	return carry


## The water's slope at `point` (rise per metre along x and z): rafts slide down it.
func slope_at(point: Vector3) -> Vector2:
	var step := 0.25
	var dx := height_at(point + Vector3(step, 0.0, 0.0)) - height_at(point - Vector3(step, 0.0, 0.0))
	var dz := height_at(point + Vector3(0.0, 0.0, step)) - height_at(point - Vector3(0.0, 0.0, step))
	return Vector2(dx, dz) / (2.0 * step)


func _front_height(index: int, at: Vector2) -> float:
	var a := _fronts_a[index]
	var b := _fronts_b[index]
	var age := time - b.x
	if age < 0.0:
		return 0.0
	var along := (at - Vector2(a.x, a.y)).dot(Vector2(a.z, a.w))
	if along < -b.z:
		return 0.0
	var offset := (along - b.w * age) / b.z
	return b.y * exp(-offset * offset) * exp(-age / FRONT_FADE_SECONDS)


func _feed_material() -> void:
	if water_material == null:
		return
	water_material.set_shader_parameter(&"wave_time", time)
	water_material.set_shader_parameter(&"swell", PackedVector4Array(SWELL))
	water_material.set_shader_parameter(&"swell_speed", SWELL_SPEED)
	var fronts_a := PackedVector4Array()
	var fronts_b := PackedVector4Array()
	for index in MAX_FRONTS:
		fronts_a.append(_fronts_a[index] if index < _fronts_a.size() else Vector4.ZERO)
		fronts_b.append(_fronts_b[index] if index < _fronts_b.size() else Vector4(0.0, 0.0, 1.0, 0.0))
	water_material.set_shader_parameter(&"fronts_a", fronts_a)
	water_material.set_shader_parameter(&"fronts_b", fronts_b)
	water_material.set_shader_parameter(&"front_fade", FRONT_FADE_SECONDS)
