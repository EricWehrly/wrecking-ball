class_name BallHitFighter
extends RefCounted
## EventBus: The wrecking ball hit `enemy`; `blocked` by a shield; `flourish` when the hero was in the air from her own raft.

var enemy: RaftWalker
var velocity_change: Vector3
var blocked: bool
var flourish: bool


func _init(p_enemy: RaftWalker, p_velocity_change: Vector3, p_blocked: bool, p_flourish: bool) -> void:
	enemy = p_enemy
	velocity_change = p_velocity_change
	blocked = p_blocked
	flourish = p_flourish
