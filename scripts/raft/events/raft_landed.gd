class_name RaftLanded
extends RefCounted
## EventBus: `walker` came down on `raft` after being airborne; `boarded` when it isn't the raft it left.

var walker: RaftWalker
var raft: RaftFrame
var boarded: bool


func _init(p_walker: RaftWalker, p_raft: RaftFrame, p_boarded: bool) -> void:
	walker = p_walker
	raft = p_raft
	boarded = p_boarded
