class_name BallStruck
extends RefCounted
## An enemy attack reached `ball` from `from_position`. The ball's `CombatController` turns it into weakened bonds.

var ball: RigidBody3D
var from_position: Vector3
var damage: float


func _init(p_ball: RigidBody3D, p_from_position: Vector3, p_damage: float) -> void:
	ball = p_ball
	from_position = p_from_position
	damage = p_damage
