class_name ChainFreed
extends RefCounted
## EventBus: the chain `enemy` caught is free again; `yanked` when the hero tore it loose.

var enemy: RaftWalker
var yanked: bool


func _init(p_enemy: RaftWalker, p_yanked: bool) -> void:
	enemy = p_enemy
	yanked = p_yanked
