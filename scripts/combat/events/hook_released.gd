class_name HookReleased
extends RefCounted
## EventBus: `holder`'s pole-hook came out of `raft`.

var holder: RaftWalker
var raft: RaftFrame


func _init(p_holder: RaftWalker, p_raft: RaftFrame) -> void:
	holder = p_holder
	raft = p_raft
