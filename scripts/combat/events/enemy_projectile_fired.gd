class_name EnemyProjectileFired
extends RefCounted
## An enemy lobbed a shot at `ball`. It flies from `origin` to `destination` in `flight_time` under `gravity`; the ball's
## `CombatController` owns the flight and decides on landing whether it connected.

var ball: RigidBody3D
var origin: Vector3
var destination: Vector3
var flight_time: float
var gravity: Vector3
var damage: float


func _init(
	p_ball: RigidBody3D, p_origin: Vector3, p_destination: Vector3, p_flight_time: float,
	p_gravity: Vector3, p_damage: float,
) -> void:
	ball = p_ball
	origin = p_origin
	destination = p_destination
	flight_time = p_flight_time
	gravity = p_gravity
	damage = p_damage
