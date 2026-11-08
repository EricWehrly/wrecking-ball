class_name GunBrokeAway
extends RefCounted
## `gun`'s bond to `ball` reached zero and it was thrown off (a `GunDetached` follows from the rig).

var gun: Gun
var ball: RigidBody3D
var socket_index: int


func _init(p_gun: Gun, p_ball: RigidBody3D, p_socket_index: int) -> void:
	gun = p_gun
	ball = p_ball
	socket_index = p_socket_index
