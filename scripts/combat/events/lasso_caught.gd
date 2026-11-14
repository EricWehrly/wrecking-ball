class_name LassoCaught
extends RefCounted
## EventBus: `thrower`'s lasso caught `target`; a rope now joins them (`LassoRope`).

var thrower: RaftWalker
var target: RaftWalker


func _init(p_thrower: RaftWalker, p_target: RaftWalker) -> void:
	thrower = p_thrower
	target = p_target
