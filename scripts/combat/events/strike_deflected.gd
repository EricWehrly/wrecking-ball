class_name StrikeDeflected
extends RefCounted
## EventBus: `target` turned aside `attacker`'s strike at `point` with `defence` (`StrikeGuard.Defence`: the whirl or a parry).

var attacker: RaftWalker
var target: RaftWalker
var defence: int
var point: Vector3


func _init(p_attacker: RaftWalker, p_target: RaftWalker, p_defence: int, p_point: Vector3) -> void:
	attacker = p_attacker
	target = p_target
	defence = p_defence
	point = p_point
