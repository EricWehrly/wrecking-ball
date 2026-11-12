class_name EnemyOut
extends RefCounted
## EventBus: `enemy` touched the water: out of the bout.

var enemy: RaftWalker


func _init(p_enemy: RaftWalker) -> void:
	enemy = p_enemy
