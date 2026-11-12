class_name StrikeDeflected
extends RefCounted
## EventBus: `target` turned aside `attacker`'s strike with `defence` (`StrikeGuard.Defence`: the whirl or a parry).

var attacker: RaftWalker
var target: RaftWalker
var defence: int


func _init(p_attacker: RaftWalker, p_target: RaftWalker, p_defence: int) -> void:
	attacker = p_attacker
	target = p_target
	defence = p_defence
