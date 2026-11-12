class_name BallEvaded
extends RefCounted
## EventBus: `walker` saw the wrecking ball coming and dodged it.

var walker: RaftWalker


func _init(p_walker: RaftWalker) -> void:
	walker = p_walker
