class_name RaftFoul
extends RefCounted
## EventBus: The hero landed on the raft of `enemy`, who is still in the bout.

var enemy: RaftWalker


func _init(p_enemy: RaftWalker) -> void:
	enemy = p_enemy
