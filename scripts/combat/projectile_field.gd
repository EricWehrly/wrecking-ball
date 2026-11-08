class_name ProjectileField
extends RefCounted
## Every in-flight projectile of one ball's fight, kept as parallel arrays: no node, no body, no physics query. A
## projectile follows a fixed ballistic arc to a destination chosen when it was launched and lands after its flight
## time. Whoever launched it decides what a landing means.

enum Side { PLAYER, ENEMY }

const MIN_FLIGHT_SECONDS := 0.02

var max_count: int = 1024

var _origin := PackedVector3Array()
var _velocity := PackedVector3Array()
var _gravity := PackedVector3Array()
var _age := PackedFloat32Array()
var _flight := PackedFloat32Array()
var _damage := PackedFloat32Array()
var _side := PackedInt32Array()
var _target: Array[Object] = []
var _source_gun: Array[Object] = []


class Landing extends RefCounted:
	var position := Vector3.ZERO
	var source_position := Vector3.ZERO
	var damage := 0.0
	var side := 0
	var target: Object
	var source_gun: Object


func count() -> int:
	return _age.size()


## Returns false when the field is full and the projectile was dropped.
func launch(
	origin: Vector3, destination: Vector3, flight_time: float, gravity: Vector3,
	damage: float, side: int, target: Object, source_gun: Object = null,
) -> bool:
	if _age.size() >= max_count:
		return false
	var time := maxf(flight_time, MIN_FLIGHT_SECONDS)
	_origin.append(origin)
	_velocity.append((destination - origin - 0.5 * gravity * time * time) / time)
	_gravity.append(gravity)
	_age.append(0.0)
	_flight.append(time)
	_damage.append(damage)
	_side.append(side)
	_target.append(target)
	_source_gun.append(source_gun)
	return true


## Ages every projectile and returns the ones that landed this step.
func advance(delta: float) -> Array[Landing]:
	var landed: Array[Landing] = []
	var index := _age.size() - 1
	while index >= 0:
		_age[index] += delta
		if _age[index] >= _flight[index]:
			landed.append(_landing_of(index))
			_remove(index)
		index -= 1
	return landed


func position_of(index: int) -> Vector3:
	var time := minf(_age[index], _flight[index])
	return _origin[index] + _velocity[index] * time + 0.5 * _gravity[index] * time * time


func heading_of(index: int) -> Vector3:
	var time := minf(_age[index], _flight[index])
	return _velocity[index] + _gravity[index] * time


func side_of(index: int) -> int:
	return _side[index]


func clear() -> void:
	_origin.clear()
	_velocity.clear()
	_gravity.clear()
	_age.clear()
	_flight.clear()
	_damage.clear()
	_side.clear()
	_target.clear()
	_source_gun.clear()


func _landing_of(index: int) -> Landing:
	var landing := Landing.new()
	landing.position = position_of(index)
	landing.source_position = _origin[index]
	landing.damage = _damage[index]
	landing.side = _side[index]
	landing.target = _target[index] if is_instance_valid(_target[index]) else null
	landing.source_gun = _source_gun[index] if is_instance_valid(_source_gun[index]) else null
	return landing


func _remove(index: int) -> void:
	var last := _age.size() - 1
	if index != last:
		_origin[index] = _origin[last]
		_velocity[index] = _velocity[last]
		_gravity[index] = _gravity[last]
		_age[index] = _age[last]
		_flight[index] = _flight[last]
		_damage[index] = _damage[last]
		_side[index] = _side[last]
		_target[index] = _target[last]
		_source_gun[index] = _source_gun[last]
	_origin.resize(last)
	_velocity.resize(last)
	_gravity.resize(last)
	_age.resize(last)
	_flight.resize(last)
	_damage.resize(last)
	_side.resize(last)
	_target.resize(last)
	_source_gun.resize(last)
