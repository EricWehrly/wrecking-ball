class_name NetTangled
extends RefCounted
## EventBus: A thrown net caught `target` for `seconds`.

var target: RaftWalker
var seconds: float


func _init(p_target: RaftWalker, p_seconds: float) -> void:
	target = p_target
	seconds = p_seconds
