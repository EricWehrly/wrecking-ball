class_name FighterDodged
extends RefCounted
## EventBus: `walker` dodged along `direction`.

var walker: RaftWalker
var direction: Vector3


func _init(p_walker: RaftWalker, p_direction: Vector3) -> void:
	walker = p_walker
	direction = p_direction
