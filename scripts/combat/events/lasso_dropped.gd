class_name LassoDropped
extends RefCounted
## EventBus: `thrower` let go of the rope on `target` (struck, unfooted, or it ran out).

var thrower: RaftWalker
var target: RaftWalker


func _init(p_thrower: RaftWalker, p_target: RaftWalker) -> void:
	thrower = p_thrower
	target = p_target
