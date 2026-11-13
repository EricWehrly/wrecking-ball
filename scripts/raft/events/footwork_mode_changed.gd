class_name FootworkModeChanged
extends RefCounted
## EventBus: the hero switched footwork: `jogging` true = the stick rolls the ball, false = walks across it.

var jogging: bool


func _init(p_jogging: bool) -> void:
	jogging = p_jogging
