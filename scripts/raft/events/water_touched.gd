class_name WaterTouched
extends RefCounted
## EventBus: `walker` went into the water (once per entry). What it costs is a room/score rule.

var walker: RaftWalker
var position: Vector3


func _init(p_walker: RaftWalker, p_position: Vector3) -> void:
	walker = p_walker
	position = p_position
