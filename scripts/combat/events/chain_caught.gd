class_name ChainCaught
extends RefCounted
## EventBus: `enemy` caught the hero's chain in his blade (`ChainCatch`).

var enemy: RaftWalker


func _init(p_enemy: RaftWalker) -> void:
	enemy = p_enemy
