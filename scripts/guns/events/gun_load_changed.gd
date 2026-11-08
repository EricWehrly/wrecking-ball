class_name GunLoadChanged
extends RefCounted
## The guns on `ball` changed its size and mass; `gun_load` is the new result, already applied to the ball.

var ball: RigidBody3D
var gun_load: GunLoad


func _init(p_ball: RigidBody3D, p_gun_load: GunLoad) -> void:
	ball = p_ball
	gun_load = p_gun_load
