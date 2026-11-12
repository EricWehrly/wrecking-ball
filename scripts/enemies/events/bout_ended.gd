class_name BoutEnded
extends RefCounted
## EventBus: The bout is over: `won` when every enemy is out, lost when the hero touched the water.

var won: bool


func _init(p_won: bool) -> void:
	won = p_won
