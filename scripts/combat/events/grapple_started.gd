class_name GrappleStarted
extends RefCounted
## EventBus: `boxer` grabbed `held` (`GrappleHold`).

var boxer: RaftWalker
var held: RaftWalker


func _init(p_boxer: RaftWalker, p_held: RaftWalker) -> void:
	boxer = p_boxer
	held = p_held
