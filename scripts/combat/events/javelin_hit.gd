class_name JavelinHit
extends RefCounted
## EventBus: `thrower`'s javelin struck `target` (a RaftFrame or a RaftWalker) at `point`.

var thrower: RaftWalker
var target: Node3D
var point: Vector3


func _init(p_thrower: RaftWalker, p_target: Node3D, p_point: Vector3) -> void:
	thrower = p_thrower
	target = p_target
	point = p_point
