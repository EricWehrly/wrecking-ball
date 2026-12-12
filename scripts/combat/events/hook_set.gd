class_name HookSet
extends RefCounted
## EventBus: `holder` set his pole-hook in `raft` (`PoleHook`).

var holder: RaftWalker
var raft: RaftFrame


func _init(p_holder: RaftWalker, p_raft: RaftFrame) -> void:
	holder = p_holder
	raft = p_raft
