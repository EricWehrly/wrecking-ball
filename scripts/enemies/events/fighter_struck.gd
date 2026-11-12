class_name FighterStruck
extends RefCounted
## EventBus: An enemy's strike landed on `target` (the shove it was given).

var attacker: RaftWalker
var target: RaftWalker
var velocity_change: Vector3


func _init(p_attacker: RaftWalker, p_target: RaftWalker, p_velocity_change: Vector3) -> void:
	attacker = p_attacker
	target = p_target
	velocity_change = p_velocity_change
