class_name GunDetached
extends RefCounted
## `gun` left `ball`'s arrangement (knocked off, pulled off in the build menu, or lost).

var gun: Gun
var ball: RigidBody3D
var socket_index: int


func _init(p_gun: Gun, p_ball: RigidBody3D, p_socket_index: int) -> void:
	gun = p_gun
	ball = p_ball
	socket_index = p_socket_index
