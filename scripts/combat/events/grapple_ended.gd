class_name GrappleEnded
extends RefCounted
## EventBus: `boxer`'s hold on `held` ended; `thrown` when it ended in the throw (else it was broken).

var boxer: RaftWalker
var held: RaftWalker
var thrown: bool


func _init(p_boxer: RaftWalker, p_held: RaftWalker, p_thrown: bool) -> void:
	boxer = p_boxer
	held = p_held
	thrown = p_thrown
