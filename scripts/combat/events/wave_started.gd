class_name WaveStarted
extends RefCounted

var number: int
var enemy_count: int


func _init(p_number: int, p_enemy_count: int) -> void:
	number = p_number
	enemy_count = p_enemy_count
