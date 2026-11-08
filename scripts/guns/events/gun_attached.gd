class_name GunAttached
extends RefCounted
## `gun` finished its hold and is now part of `ball`'s arrangement (`socket_index` is -1 for an interior gun).

var gun: Gun
var ball: RigidBody3D
var socket_index: int


func _init(p_gun: Gun, p_ball: RigidBody3D, p_socket_index: int) -> void:
	gun = p_gun
	ball = p_ball
	socket_index = p_socket_index
