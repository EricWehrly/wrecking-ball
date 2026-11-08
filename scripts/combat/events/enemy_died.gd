class_name EnemyDied
extends RefCounted
## `enemy` just died at `position`. The node is freed at the end of the frame; read what you need from the event.

var enemy: Enemy
var def: EnemyDef
var position: Vector3


func _init(p_enemy: Enemy, p_def: EnemyDef, p_position: Vector3) -> void:
	enemy = p_enemy
	def = p_def
	position = p_position
